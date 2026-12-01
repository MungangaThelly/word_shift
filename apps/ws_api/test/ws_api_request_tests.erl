-module(ws_api_request_tests).

-include_lib("eunit/include/eunit.hrl").

session_request_does_not_need_idempotency_test() ->
    {ok, Request} = ws_api_request:validate(post, <<"/api/v1/sessions">>, #{}, #{}),
    ?assertEqual(create_session, maps:get(route, Request)).

move_requires_idempotency_test() ->
    ?assertEqual({error, #{status => 400, body => #{error => missing_idempotency_key}}},
        ws_api_request:validate(post, <<"/api/v1/games/abc/moves">>, #{}, #{})).

move_keeps_idempotency_key_test() ->
    Headers = #{<<"idempotency-key">> => <<"move-1">>},
    {ok, Request} = ws_api_request:validate(post, <<"/api/v1/games/abc/moves">>, Headers, #{word => <<"cot">>}),
    ?assertEqual(<<"move-1">>, maps:get(idempotency_key, maps:get(body, Request))).

unknown_route_has_json_error_shape_test() ->
    {error, Response} = ws_api_request:validate(get, <<"/api/v1/nope">>, #{}, #{}),
    ?assertEqual(404, maps:get(status, Response)),
    ?assertEqual(#{error => route_not_found}, maps:get(body, Response)).
