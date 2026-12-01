-module(ws_api_service_tests).

-include_lib("eunit/include/eunit.hrl").

session_creation_response_test() ->
    {ok, SessionPid} = ws_sessions_server:start_link(),
    Response = ws_api_service:handle(post, <<"/api/v1/sessions">>, #{}, #{}),
    ?assertEqual(201, maps:get(status, Response)),
    ?assert(maps:is_key(token, maps:get(body, Response))),
    gen_server:stop(SessionPid),
    ok.

languages_response_test() ->
    Response = ws_api_service:handle(get, <<"/api/v1/languages">>, #{}, #{}),
    ?assertEqual(200, maps:get(status, Response)),
    ?assertEqual(2, length(maps:get(languages, maps:get(body, Response)))).

protected_game_creation_test() ->
    Response = ws_api_service:handle(post, <<"/api/v1/games">>, #{}, #{}),
    ?assertEqual(401, maps:get(status, Response)).

idempotent_move_is_replayed_test() ->
    {ok, SessionPid} = ws_sessions_server:start_link(),
    {ok, GamesPid} = ws_games_server:start_link(),
    ws_api_idempotency:reset(),
    SessionResponse = ws_api_service:handle(post, <<"/api/v1/sessions">>, #{}, #{}),
    Session = maps:get(body, SessionResponse),
    Headers = #{<<"x-session-token">> => maps:get(token, Session)},
    GameResponse = ws_api_service:handle(post, <<"/api/v1/games">>, Headers, #{language => en,
        start_word => <<"cat">>, target_word => <<"dog">>,
        words => [<<"cat">>, <<"cot">>, <<"cog">>, <<"dog">>]}),
    Game = maps:get(body, GameResponse),
    GameId = maps:get(id, Game),
    MoveHeaders = Headers#{<<"idempotency-key">> => <<"move-test">>},
    MoveBody = #{word => <<"cot">>, idempotency_key => <<"move-test">>},
    First = ws_api_service:handle(post, <<"/api/v1/games/", GameId/binary, "/moves">>, MoveHeaders, MoveBody),
    Second = ws_api_service:handle(post, <<"/api/v1/games/", GameId/binary, "/moves">>, MoveHeaders, MoveBody),
    ?assertEqual(First, Second),
    ?assertEqual(10, maps:get(score, maps:get(body, Second))),
    gen_server:stop(GamesPid),
    gen_server:stop(SessionPid),
    ok.
