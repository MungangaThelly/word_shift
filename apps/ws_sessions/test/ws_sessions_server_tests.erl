-module(ws_sessions_server_tests).

-include_lib("eunit/include/eunit.hrl").

session_lifecycle_test() ->
    {ok, _} = application:ensure_all_started(crypto),
    {ok, Pid} = ws_sessions_server:start_link(),
    {ok, Created} = ws_sessions_server:create(),
    Token = maps:get(token, Created),
    {ok, Authenticated} = ws_sessions_server:authenticate(Token),
    ?assertEqual(maps:get(id, Created), maps:get(id, Authenticated)),
    {ok, Touched} = ws_sessions_server:touch(Token),
    ?assert(maps:get(expires_at, Touched) >= maps:get(expires_at, Created)),
    gen_server:stop(Pid),
    ok.

invalid_token_test() ->
    {ok, _} = application:ensure_all_started(crypto),
    {ok, Pid} = ws_sessions_server:start_link(),
    ?assertEqual({error, invalid_token}, ws_sessions_server:authenticate(<<"invalid">>)),
    gen_server:stop(Pid),
    ok.
