-module(ws_dictionary_test).
-behaviour(ws_dictionary).

-export([contains/2, words/2]).

-define(WORDS, [
    #{word => <<"cat">>, language => english, proper_noun => false},
    #{word => <<"cot">>, language => english, proper_noun => false},
    #{word => <<"cog">>, language => english, proper_noun => false},
    #{word => <<"dog">>, language => english, proper_noun => false},
    #{word => <<"chat"/utf8>>, language => french, proper_noun => false},
    #{word => <<"chut"/utf8>>, language => french, proper_noun => false},
    #{word => <<"chou"/utf8>>, language => french, proper_noun => false}
]).

-spec contains(unicode:unicode_binary(), french | english) -> boolean().
contains(Word, Language) ->
    lists:any(fun(Entry) -> maps:get(word, Entry) =:= Word andalso maps:get(language, Entry) =:= Language end, ?WORDS).

-spec words(french | english, 3..8) -> [unicode:unicode_binary()].
words(Language, Length) ->
    [Word || #{word := Word, language := EntryLanguage} <- ?WORDS,
             EntryLanguage =:= Language,
             length(unicode:characters_to_list(Word)) =:= Length].
