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
$env:PGPASSWORD = "mot-de-passe-local"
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
$env:WORD_SHIFT_DB_PASSWORD = "mot-de-passe-local"
docker compose up -d postgres
docker compose ps
```

Le backend Erlang reste à démarrer séparément, avec les variables `WS_DB_*`.
