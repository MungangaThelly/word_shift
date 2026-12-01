# Word Shift — Spécification technique v1

**Statut :** conception validée, implémentation en cours  
**Version :** 1.0

## Objectif

Word Shift est un jeu de transformation de mots. Le joueur atteint un mot cible en remplaçant exactement une lettre par coup.

## Règles validées

- Langues initiales : français et anglais.
- Mots de 3 à 8 lettres ; facile 3–4, intermédiaire 5–6, difficile 7–8.
- Les accents sont significatifs (`E` et `É` sont distincts).
- Un mot ne peut pas être réutilisé dans une partie.
- Les noms propres sont exclus du mode classique.
- Modes initiaux : libre et défi, en solo.
- Chaque niveau possède un parcours valide et une longueur minimale calculée.

## Score

- Coup valide : +10.
- Parcours minimal atteint : +20.
- Indice : −5.
- Mot invalide : 0.
- Score final borné à 0.

Le serveur est l’autorité du score ; le frontend ne le calcule pas.

## Architecture

Monolithe modulaire : Next.js/React, Erlang/OTP et PostgreSQL.

Modules prévus : `ws_core`, `ws_dictionary`, `ws_api`, `ws_sessions`.

## API v1

- `POST /api/v1/sessions`
- `GET /api/v1/languages`
- `POST /api/v1/games`
- `GET /api/v1/games/{game_id}`
- `POST /api/v1/games/{game_id}/moves`
- `POST /api/v1/games/{game_id}/hints`
- `POST /api/v1/games/{game_id}/abandon`

Les coups et indices sont idempotents via une clé par session. Une clé réutilisée avec un contenu différent est rejetée.

## Sessions et conservation

- Session anonyme : 7 jours, renouvelée par activité valide.
- Session expirée : suppression proposée après 30 jours.
- Partie et coups anonymes : 90 jours après la dernière activité.
- Résultats idempotents : 30 jours.
- Les jetons sont stockés sous forme de hash.

Ces durées doivent être revues avant la production.

## Données principales

`users`, `sessions`, `games`, `game_moves`, `player_progress`, `languages`, `idempotency_requests`, ainsi que `lexical_entries`, `lexical_senses` et `lexical_sources`.

Les identifiants sont des UUID. Les opérations de jeu sont atomiques. Les contraintes d’unicité couvrent notamment `(game_id, move_number)` et `(session_id, idempotency_key)`.

## Dictionnaires et qualité

DELA et Kaikki/Wiktionnaire sont des candidats ; licences et versions doivent être vérifiées avant usage public. Chaque import produit un rapport des entrées lues, retenues, exclues, dupliquées et en erreur.

Les tests couvrent longueur, Unicode, accents, formes fléchies, noms propres, mots composés, doublons, transformations et minimalité des parcours.

## Décisions restant ouvertes

Licences définitives, formats d’import, politique de confidentialité, authentification future, contrats d’erreur JSON, déploiement, sauvegardes et supervision.
