# Import lexical

Le module `ws_dictionary_import` fournit le premier pipeline de contrôle des
entrées lexicales. Il ne télécharge aucune source et ne décide pas de licence :
il reçoit des entrées déjà extraites dans un format Erlang canonique.

## Format d'entrée

Chaque entrée doit être une map contenant :

```erlang
#{word => <<"chat"/utf8>>,
  language => french,
  proper_noun => false}
```

`proper_noun` est facultatif et vaut `false` par défaut. Les langues acceptées
sont `french` et `english`.

## Exécution

```erlang
{ok, Entries, Report} = ws_dictionary_import:run(RawEntries).
```

Le pipeline effectue les opérations suivantes, dans cet ordre :

1. conversion en Unicode NFC ;
2. conversion en minuscules ;
3. validation de la langue et des métadonnées ;
4. filtrage des mots de 3 à 8 caractères ;
5. exclusion des noms propres ;
6. dédoublonnage par langue et mot.

Le rapport contient les compteurs `read`, `accepted`, `excluded`,
`duplicates` et `errors`. Une entrée exclue respecte le format mais ne respecte
pas une règle du jeu ; une erreur est malformée ou possède des métadonnées
invalides.

## Critère avant import réel

Une source externe pourra être branchée uniquement après avoir documenté sa
version, son format et sa licence. Le rapport qualité devra être conservé avec
ces informations avant toute insertion dans PostgreSQL.
