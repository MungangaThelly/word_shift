-module(ws_dictionary).

-export_type([entry/0]).

-type entry() :: #{word := unicode:unicode_binary(), language := french | english, proper_noun := boolean()}.

-callback contains(unicode:unicode_binary(), french | english) -> boolean().
-callback words(french | english, 3..8) -> [unicode:unicode_binary()].
