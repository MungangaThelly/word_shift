# Word Shift

Jeu éducatif de transformation de mots : chaque coup remplace exactement une lettre afin d’atteindre un mot cible.

## État

Phase 0 et début des phases 1–4 : dépôt Erlang/OTP initialisé, moteur de validation, état d’une partie, dictionnaire de test contrôlé, routeur API v1 et sessions anonymes en mémoire.

L’adaptateur HTTP Cowboy écoute sur le port `8080` lorsqu’il est démarré avec l’application `ws_http`.

## Prérequis

- Erlang/OTP
- Rebar3

## Vérification

```powershell
rebar3 eunit
```

Les règles actuellement couvertes sont la longueur, la distance de transformation, les accents Unicode, la réutilisation des mots, le parcours minimal et le score.

## PostgreSQL local

La procédure complète de déploiement, sauvegarde et restauration est disponible
dans [docs/deployment.md](docs/deployment.md).

Copier `.env.example` vers `.env`, définir `WORD_SHIFT_DB_PASSWORD`, puis démarrer PostgreSQL avec `docker compose up -d postgres`. Les migrations SQL se trouvent dans `migrations/`.
