-module(ws_games_server_tests).

-include_lib("eunit/include/eunit.hrl").

game_registry_test() ->
    {ok, Pid} = ws_games_server:start_link(),
    Words = [<<"cat">>, <<"cot">>, <<"cog">>, <<"dog">>],
    {ok, Game} = ws_games_server:create(<<"session-1">>, en, <<"cat">>, <<"dog">>, Words),
    GameId = maps:get(id, Game),
    {ok, Updated} = ws_games_server:move(<<"session-1">>, GameId, <<"cot">>),
    ?assertEqual(<<"cot">>, maps:get(current_word, Updated)),
    ?assertEqual({error, forbidden}, ws_games_server:get(<<"session-2">>, GameId)),
    {ok, Abandoned} = ws_games_server:abandon(<<"session-1">>, GameId),
    ?assertEqual(abandoned, maps:get(status, Abandoned)),
    gen_server:stop(Pid),
    ok.
