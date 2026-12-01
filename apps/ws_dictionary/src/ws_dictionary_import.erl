-module(ws_dictionary_import).

-export([run/1, run/2]).

-type report() :: #{read := non_neg_integer(), accepted := non_neg_integer(),
                    excluded := non_neg_integer(), duplicates := non_neg_integer(),
                    errors := non_neg_integer()}.

-spec run([map()]) -> {ok, [ws_dictionary:entry()], report()}.
run(Entries) ->
    run(Entries, #{}).

-spec run([map()], map()) -> {ok, [ws_dictionary:entry()], report()}.
run(Entries, _Options) when is_list(Entries) ->
    Initial = {[], #{}, report(Entries)},
    {Accepted, _Seen, Report} = lists:foldl(fun import_entry/2, Initial, Entries),
    {ok, lists:reverse(Accepted), Report}.

import_entry(RawEntry, {Accepted, Seen, Report}) when is_map(RawEntry) ->
    case canonical_entry(RawEntry) of
        {ok, Entry} ->
            Key = {maps:get(language, Entry), maps:get(word, Entry)},
            case maps:is_key(Key, Seen) of
                true ->
                    {Accepted, Seen, increment(duplicates, Report)};
                false ->
                    {[Entry | Accepted], Seen#{Key => true}, increment(accepted, Report)}
            end;
        {excluded, _Reason} ->
            {Accepted, Seen, increment(excluded, Report)};
        {error, _Reason} ->
            {Accepted, Seen, increment(errors, Report)}
    end;
import_entry(_RawEntry, {Accepted, Seen, Report}) ->
    {Accepted, Seen, increment(errors, Report)}.

canonical_entry(#{word := RawWord, language := Language} = RawEntry) ->
    case normalize_word(RawWord) of
        {ok, Word} ->
            ProperNoun = maps:get(proper_noun, RawEntry, false),
            validate_entry(Word, Language, ProperNoun);
        error ->
            {error, invalid_word}
    end;
canonical_entry(_RawEntry) ->
    {error, missing_fields}.

validate_entry(Word, Language, ProperNoun)
  when Language =:= french; Language =:= english,
       is_boolean(ProperNoun) ->
    Length = length(unicode:characters_to_list(Word)),
    case {Length >= 3 andalso Length =< 8, ProperNoun} of
        {false, _} -> {excluded, invalid_length};
        {true, true} -> {excluded, proper_noun};
        {true, false} -> {ok, #{word => Word, language => Language, proper_noun => false}}
    end;
validate_entry(_Word, _Language, _ProperNoun) ->
    {error, invalid_language_or_metadata}.

normalize_word(Word) when is_binary(Word); is_list(Word) ->
    try
        Characters = unicode:characters_to_list(Word),
        Normalized = unicode:characters_to_nfc_binary(string:lowercase(Characters)),
        case Normalized of
            <<>> -> error;
            _ -> {ok, Normalized}
        end
    catch
        _:_ -> error
    end;
normalize_word(_Word) ->
    error.

report(Entries) ->
    #{read => length(Entries), accepted => 0, excluded => 0,
      duplicates => 0, errors => 0}.

increment(Key, Report) ->
    Report#{Key := maps:get(Key, Report) + 1}.
