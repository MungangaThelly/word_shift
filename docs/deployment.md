# Déploiement et sauvegarde

Cette procédure couvre une installation PostgreSQL locale ou Docker de Word
Shift. Les commandes PowerShell sont prévues pour Windows.

## Variables de connexion

Avant toute opération, définir les paramètres correspondant à l’instance
PostgreSQL utilisée :

```powershell
$env:PGHOST = "localhost"
$env:PGPORT = "5432"
$env:PGDATABASE = "word_shift"
$env:PGUSER = "postgres"
$env:PGPASSWORD = Read-Host "PostgreSQL password"
```

Éviter de conserver `PGPASSWORD` dans un profil PowerShell ou dans le dépôt.
Pour un environnement de production, utiliser le mécanisme de secrets de la
plateforme d’hébergement.

## Initialisation ou mise à niveau

Appliquer les migrations dans l’ordre, depuis la racine du dépôt :

```powershell
psql -f .\migrations\001_initial.up.sql
psql -f .\migrations\002_game_words.up.sql
```

La migration `002` doit être appliquée après `001`. Ne pas exécuter une
migration `*.down.sql` sur une base contenant des données sans sauvegarde et
validation préalable.

## Sauvegarde recommandée

Créer un dossier de sauvegarde explicitement identifié, puis produire une
archive PostgreSQL au format custom :

```powershell
$backupDir = "C:\dev\word_shift\backups"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupFile = Join-Path $backupDir "word_shift-$stamp.dump"

pg_dump --format=custom --file=$backupFile
if ($LASTEXITCODE -ne 0) { throw "pg_dump a échoué" }

pg_restore --list $backupFile | Select-Object -First 10
Get-FileHash $backupFile -Algorithm SHA256
```

Copier ensuite le fichier `.dump` vers un stockage séparé de la machine et
tester régulièrement sa restauration. Une sauvegarde qui n’a jamais été
restaurée n’est pas encore une sauvegarde validée.

## Restauration complète

La restauration suivante remplace le contenu de la base ciblée. Vérifier
soigneusement `PGDATABASE` avant de l’exécuter et arrêter l’API pendant
l’opération :

```powershell
pg_restore --clean --if-exists --no-owner --dbname=$env:PGDATABASE $backupFile
if ($LASTEXITCODE -ne 0) { throw "pg_restore a échoué" }
```

Pour restaurer dans une base de vérification, créer d’abord une base vide puis
utiliser son nom dans `PGDATABASE` :

```powershell
createdb word_shift_restore_check
$env:PGDATABASE = "word_shift_restore_check"
pg_restore --clean --if-exists --no-owner --dbname=$env:PGDATABASE $backupFile
```

Après validation, remettre `PGDATABASE` sur la base de production, redémarrer
le backend et vérifier :

```powershell
Invoke-RestMethod http://localhost:8080/healthz
Invoke-RestMethod http://localhost:8080/readyz
```

## Démarrage de l’application

Le backend doit utiliser PostgreSQL explicitement lorsque la persistance est
attendue :

```powershell
$env:WS_DB_MODE = "postgres"
$env:WS_DB_HOST = $env:PGHOST
$env:WS_DB_PORT = $env:PGPORT
$env:WS_DB_NAME = $env:PGDATABASE
$env:WS_DB_USER = $env:PGUSER
$env:WS_DB_PASSWORD = $env:PGPASSWORD
$env:WS_CORS_ORIGIN = "http://localhost:3000"

rebar3 shell --apps ws_http
```

Pour une origine frontend déployée, remplacer `WS_CORS_ORIGIN` par l’origine
HTTPS exacte, sans étoile ni liste d’origines.

Le frontend se construit depuis [apps/ws_web/](../apps/ws_web/) avec :

```powershell
cd .\apps\ws_web
npm ci
npm run build
npm run start
```

## Docker PostgreSQL

Le fichier [compose.yml](../compose.yml) fournit uniquement PostgreSQL. Avant
de le démarrer :

```powershell
$env:WORD_SHIFT_DB_PASSWORD = Read-Host "PostgreSQL password"
docker compose up -d postgres
docker compose ps
```

Le backend Erlang reste à démarrer séparément, avec les variables `WS_DB_*`.

## Déploiement Render

Le fichier [render.yaml](../render.yaml) décrit deux services Docker et une
base PostgreSQL managée : `word-shift-api`, `word-shift-web` et
`word-shift-db`. Il peut être utilisé comme Blueprint depuis le tableau de
bord Render.

Avant la première mise en production :

1. connecter le dépôt GitHub à Render et sélectionner le Blueprint ;
2. vérifier les noms et la région des ressources ;
3. créer la base et récupérer ses informations de connexion internes ;
4. appliquer les migrations `001` puis `002` sur la base Render ;
5. vérifier `/healthz` et `/readyz` sur l’URL publique de l’API ;
6. vérifier que `WS_CORS_ORIGIN` correspond exactement à l’URL publique du
   frontend.

Le Blueprint ne contient aucun secret. Les mots de passe doivent rester dans
les variables secrètes Render. Les noms `word-shift-api.onrender.com` et
`word-shift-web.onrender.com` servent de valeurs initiales et doivent être
remplacés si Render attribue une autre URL ou si un domaine personnalisé est
utilisé.

Pour Render, `WS_DB_URL` est alimentée par la propriété PostgreSQL interne
`connectionString`. L’API la décompose elle-même en hôte, port, utilisateur,
mot de passe et base ; il ne faut donc pas créer manuellement des variables
`WS_DB_HOST` ou `WS_DB_PORT` dans le Blueprint.
