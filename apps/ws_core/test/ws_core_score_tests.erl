-module(ws_core_score_tests).

-include_lib("eunit/include/eunit.hrl").

score_with_minimal_bonus_test() ->
    ?assertEqual(50, ws_core_score:final_score(30, true, 0)).

hint_penalty_is_applied_test() ->
    ?assertEqual(45, ws_core_score:final_score(30, true, 1)).

score_never_goes_below_zero_test() ->
    ?assertEqual(0, ws_core_score:final_score(0, false, 1)).
