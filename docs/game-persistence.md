# Persistance des parties

La migration `002_game_words` ajoute `games.allowed_words` en JSONB. Cette
colonne conserve le dictionnaire autorise propre a chaque partie et permet de
reconstruire une partie personnalisee apres un redemarrage du serveur.

Appliquer la migration apres `001_initial` :

```powershell
psql -U postgres -h localhost -p 5432 -d word_shift `
  -f C:\dev\word_shift\migrations\002_game_words.up.sql
```

Le retour arriere est disponible dans
`migrations/002_game_words.down.sql`. La prochaine etape est d'ajouter le
repository Erlang des parties et des coups, puis de l'activer avec le meme
mode `WS_DB_MODE=postgres` que les sessions.
