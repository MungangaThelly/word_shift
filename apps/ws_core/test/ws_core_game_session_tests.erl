-module(ws_core_game_session_tests).

-include_lib("eunit/include/eunit.hrl").

-define(WORDS, [<<"cat">>, <<"cot">>, <<"cog">>, <<"dog">>]).

game_can_be_completed_test() ->
    {ok, Initial} = ws_core_game_session:new(<<"cat">>, <<"dog">>, ?WORDS),
    {ok, Step1} = ws_core_game_session:move(Initial, <<"cot">>),
    {ok, Step2} = ws_core_game_session:move(Step1, <<"cog">>),
    {ok, Final} = ws_core_game_session:move(Step2, <<"dog">>),
    ?assertEqual(completed, maps:get(status, Final)),
    ?assertEqual(50, maps:get(score, Final)).

reused_word_is_rejected_test() ->
    {ok, Initial} = ws_core_game_session:new(<<"cat">>, <<"dog">>, ?WORDS),
    {ok, Step1} = ws_core_game_session:move(Initial, <<"cot">>),
    ?assertEqual({error, word_reused}, ws_core_game_session:move(Step1, <<"cat">>)).

hint_penalizes_score_test() ->
    {ok, Initial} = ws_core_game_session:new(<<"cat">>, <<"dog">>, ?WORDS),
    {ok, <<"cot">>, WithHint} = ws_core_game_session:hint(Initial),
    ?assertEqual(1, maps:get(hint_count, WithHint)),
    ?assertEqual(0, maps:get(score, WithHint)).
