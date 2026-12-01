# Base de données

La migration initiale est [001_initial.up.sql](../migrations/001_initial.up.sql). Elle peut être annulée avec [001_initial.down.sql](../migrations/001_initial.down.sql).

Principes appliqués :

- les jetons de session sont stockés uniquement sous forme de hash (`bytea`) ;
- les UUID sont générés par PostgreSQL ;
- les coups sont uniques par `(game_id, move_number)` ;
- les requêtes idempotentes sont uniques par `(session_id, idempotency_key)` ;
- les coups sont supprimés avec leur partie ;
- la session n’est pas supprimée automatiquement avec une partie ;
- les index ciblent expiration, activité, statut et accès aux coups.

La migration ne contient aucune donnée lexicale source : les dictionnaires seront importés dans une phase dédiée après validation des licences et du rapport de qualité.

## Adaptateur Erlang

Le module [ws_db_pg.erl](../apps/ws_db/src/ws_db_pg.erl) utilise `epgsql` et lit la configuration depuis :

- `WS_DB_HOST` (défaut `localhost`) ;
- `WS_DB_PORT` (défaut `5432`) ;
- `WS_DB_NAME` (défaut `word_shift`) ;
- `WS_DB_USER` (défaut `word_shift`) ;
- `WS_DB_PASSWORD` (obligatoire en dehors du développement local).

Les opérations multi-écritures doivent utiliser `ws_db:transaction/2`, qui valide ou annule explicitement la transaction.

Le repository [ws_db_sessions.erl](../apps/ws_db/src/ws_db_sessions.erl) fournit les opérations SQL de création, recherche, renouvellement et nettoyage des sessions. Le serveur mémoire reste utilisé tant que la couche de connexion PostgreSQL n’est pas intégrée au démarrage OTP.
