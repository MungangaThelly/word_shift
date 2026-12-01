-module(ws_core_game).

-export([validate_move/4, hamming_distance/2, shortest_path/3]).

-type word() :: unicode:unicode_binary().
-type reason() :: invalid_length | not_one_letter | invalid_word | word_reused.

-spec validate_move(word(), word(), [word()], [word()]) -> {ok, word()} | {error, reason()}.
validate_move(Current, Candidate, AllowedWords, UsedWords) ->
    case {same_length(Current, Candidate), hamming_distance(Current, Candidate)} of
        {false, _} -> {error, invalid_length};
        {true, 1} ->
            case lists:member(Candidate, UsedWords) of
                true -> {error, word_reused};
                false ->
                    case lists:member(Candidate, AllowedWords) of
                        true -> {ok, Candidate};
                        false -> {error, invalid_word}
                    end
            end;
        {true, _} -> {error, not_one_letter}
    end.

-spec hamming_distance(word(), word()) -> non_neg_integer().
hamming_distance(Left, Right) ->
    LeftChars = unicode:characters_to_list(Left),
    RightChars = unicode:characters_to_list(Right),
    case length(LeftChars) =:= length(RightChars) of
        false -> max(length(LeftChars), length(RightChars));
        true -> lists:sum([case A =:= B of true -> 0; false -> 1 end || {A, B} <- lists:zip(LeftChars, RightChars)])
    end.

-spec shortest_path(word(), word(), [word()]) -> {ok, non_neg_integer()} | {error, no_path}.
shortest_path(Start, Target, _Words) when Start =:= Target ->
    {ok, 0};
shortest_path(Start, Target, Words) ->
    WordSet = lists:usort([Start, Target | Words]),
    bfs([{Start, 0}], [Start], Target, WordSet).

bfs([], _Visited, _Target, _Words) ->
    {error, no_path};
bfs([{Current, Distance} | Queue], Visited, Target, Words) ->
    Neighbours = [Word || Word <- Words,
                           not lists:member(Word, Visited),
                           hamming_distance(Current, Word) =:= 1],
    case lists:member(Target, Neighbours) of
        true -> {ok, Distance + 1};
        false -> bfs(Queue ++ [{Word, Distance + 1} || Word <- Neighbours], Visited ++ Neighbours, Target, Words)
    end.

same_length(Left, Right) ->
    length(unicode:characters_to_list(Left)) =:= length(unicode:characters_to_list(Right)).
