-module(ws_api_idempotency_tests).

-include_lib("eunit/include/eunit.hrl").

same_request_returns_cached_result_test() ->
    ws_api_idempotency:reset(),
    Counter = counters:new(1, [atomics]),
    Fun = fun() -> counters:add(Counter, 1, 1), #{status => 200} end,
    ?assertEqual({ok, #{status => 200}}, ws_api_idempotency:run(<<"s1">>, <<"k1">>, move, Fun)),
    ?assertEqual({ok, #{status => 200}}, ws_api_idempotency:run(<<"s1">>, <<"k1">>, move, Fun)),
    ?assertEqual(1, counters:get(Counter, 1)).

same_key_with_other_request_is_rejected_test() ->
    ws_api_idempotency:reset(),
    ?assertEqual({ok, first}, ws_api_idempotency:run(<<"s1">>, <<"k1">>, first, fun() -> first end)),
    ?assertEqual({error, conflict}, ws_api_idempotency:run(<<"s1">>, <<"k1">>, second, fun() -> second end)).
