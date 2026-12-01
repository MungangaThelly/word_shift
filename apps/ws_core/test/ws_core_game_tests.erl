-module(ws_core_game_tests).

-include_lib("eunit/include/eunit.hrl").

valid_move_test() ->
    ?assertEqual({ok, <<"cot"/utf8>>}, ws_core_game:validate_move(<<"cat"/utf8>>, <<"cot"/utf8>>, [<<"cot"/utf8>>], [])).

accent_is_significant_test() ->
    ?assertEqual(1, ws_core_game:hamming_distance(<<"E"/utf8>>, <<"É"/utf8>>)).

rejects_multiple_letter_changes_test() ->
    ?assertEqual({error, not_one_letter}, ws_core_game:validate_move(<<"cat"/utf8>>, <<"dog"/utf8>>, [<<"dog"/utf8>>], [])).

rejects_reused_word_test() ->
    ?assertEqual({error, word_reused}, ws_core_game:validate_move(<<"cat"/utf8>>, <<"cot"/utf8>>, [<<"cot"/utf8>>], [<<"cot"/utf8>>])).

shortest_path_test() ->
    Words = [<<"cat"/utf8>>, <<"cot"/utf8>>, <<"cog"/utf8>>, <<"dog"/utf8>>],
    ?assertEqual({ok, 3}, ws_core_game:shortest_path(<<"cat"/utf8>>, <<"dog"/utf8>>, Words)).

no_path_test() ->
    ?assertEqual({error, no_path}, ws_core_game:shortest_path(<<"cat"/utf8>>, <<"sun"/utf8>>, [<<"cat"/utf8>>, <<"sun"/utf8>>])).
