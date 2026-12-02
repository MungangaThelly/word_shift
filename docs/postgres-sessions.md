# Sessions PostgreSQL

Le serveur de sessions fonctionne par défaut en mémoire, ce qui garde les
tests rapides et le développement local indépendant de PostgreSQL.

Pour activer la persistance, définir le mode et les paramètres de connexion
dans le processus Erlang :

```powershell
$env:WS_DB_MODE = "postgres"
$env:WS_DB_HOST = "localhost"
$env:WS_DB_PORT = "5432"
$env:WS_DB_NAME = "word_shift"
$env:WS_DB_USER = "postgres"
$env:WS_DB_PASSWORD = Read-Host "PostgreSQL password"

cd C:\dev\word_shift
rebar3 shell --apps ws_http
```

La migration [001_initial.up.sql](../migrations/001_initial.up.sql) doit avoir
été appliquée auparavant. Les jetons ne sont jamais écrits en clair : seul le
hash SHA-256 est envoyé à PostgreSQL.

Pour revenir au mode mémoire :

```powershell
Remove-Item Env:WS_DB_MODE -ErrorAction SilentlyContinue
```

Si PostgreSQL est explicitement activé mais inaccessible, l’application refuse
de démarrer plutôt que de perdre silencieusement la persistance attendue.

Pour un frontend déployé ailleurs que sur `localhost:3000`, définir aussi
`WS_CORS_ORIGIN` avec une origine précise, par exemple
`https://word-shift.example.com`. L’API limite les corps HTTP à 64 KiB et ajoute
des en-têtes de protection sur ses réponses.
