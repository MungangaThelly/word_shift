-module(ws_api_router_tests).

-include_lib("eunit/include/eunit.hrl").

route_count_test() ->
    ?assertEqual(7, length(ws_api_router:routes())).

static_route_test() ->
    ?assertEqual({ok, create_session, #{}}, ws_api_router:match(post, <<"/api/v1/sessions">>)).

game_route_extracts_id_test() ->
    ?assertEqual({ok, submit_move, #{game_id => <<"abc">>}}, ws_api_router:match(post, <<"/api/v1/games/abc/moves">>)).

unknown_route_test() ->
    ?assertEqual({error, not_found}, ws_api_router:match(get, <<"/api/v1/unknown">>)).
