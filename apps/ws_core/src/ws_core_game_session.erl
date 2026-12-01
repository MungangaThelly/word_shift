-module(ws_core_game_session).

-export([new/3, move/2, hint/1]).

-spec new(binary(), binary(), [binary()]) -> {ok, map()} | {error, no_path | invalid_length}.
new(Start, Target, AllowedWords) ->
    case ws_core_game:shortest_path(Start, Target, AllowedWords) of
        {error, no_path} -> {error, no_path};
        {ok, MinimalLength} ->
            {ok, #{start_word => Start,
                   target_word => Target,
                   current_word => Start,
                   allowed_words => lists:usort(AllowedWords ++ [Start, Target]),
                   used_words => [Start],
                   move_count => 0,
                   score => 0,
                   minimal_length => MinimalLength,
                   hint_count => 0,
                   status => active}}
    end.

-spec move(map(), binary()) -> {ok, map()} | {error, term()}.
move(#{status := completed}, _Candidate) ->
    {error, game_completed};
move(#{status := abandoned}, _Candidate) ->
    {error, game_abandoned};
move(State, Candidate) ->
    case ws_core_game:validate_move(maps:get(current_word, State), Candidate,
                                    maps:get(allowed_words, State), maps:get(used_words, State)) of
        {error, Reason} -> {error, Reason};
        {ok, Candidate} ->
            MoveCount = maps:get(move_count, State) + 1,
            ReachedTarget = Candidate =:= maps:get(target_word, State),
            MoveScore = ws_core_score:move_points(true),
            NewScore = maps:get(score, State) + MoveScore,
            FinalScore = case ReachedTarget of
                true -> ws_core_score:final_score(NewScore, MoveCount =:= maps:get(minimal_length, State), maps:get(hint_count, State));
                false -> NewScore
            end,
            {ok, State#{current_word => Candidate,
                        used_words => maps:get(used_words, State) ++ [Candidate],
                        move_count => MoveCount,
                        score => FinalScore,
                        status => case ReachedTarget of true -> completed; false -> active end}}
    end.

-spec hint(map()) -> {ok, binary(), map()} | {error, no_hint | game_completed | game_abandoned}.
hint(#{status := completed}) -> {error, game_completed};
hint(#{status := abandoned}) -> {error, game_abandoned};
hint(State) ->
    Current = maps:get(current_word, State),
    Target = maps:get(target_word, State),
    Words = maps:get(allowed_words, State),
    Used = maps:get(used_words, State),
    Candidates = [Word || Word <- Words,
                          not lists:member(Word, Used),
                          ws_core_game:hamming_distance(Current, Word) =:= 1,
                          ws_core_game:shortest_path(Word, Target, Words) =/= {error, no_path}],
    case Candidates of
        [Next | _] ->
            HintCount = maps:get(hint_count, State) + 1,
            {ok, Next, State#{hint_count => HintCount,
                              score => max(0, maps:get(score, State) + ws_core_score:hint_penalty())}};
        [] -> {error, no_hint}
    end.
