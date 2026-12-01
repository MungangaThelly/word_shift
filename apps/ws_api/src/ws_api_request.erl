-module(ws_api_request).

-export([validate/4, api_error/2]).

-spec validate(get | post, binary(), map(), map()) -> {ok, map()} | {error, map()}.
validate(Method, Path, Headers, Body) when is_map(Headers), is_map(Body) ->
    case ws_api_router:match(Method, Path) of
        {error, not_found} ->
            {error, api_error(404, route_not_found)};
        {ok, Route, Parameters} ->
            case requires_idempotency(Route) of
                true -> validate_idempotency(Route, Parameters, Headers, Body);
                false -> {ok, request(Route, Parameters, Headers, Body)}
            end
    end;
validate(_, _, _, _) ->
    {error, api_error(400, invalid_request)}.

-spec api_error(pos_integer(), atom()) -> map().
api_error(Status, Code) ->
    #{status => Status, body => #{error => Code}}.

requires_idempotency(submit_move) -> true;
requires_idempotency(request_hint) -> true;
requires_idempotency(_) -> false.

validate_idempotency(Route, Parameters, Headers, Body) ->
    case maps:get(<<"idempotency-key">>, Headers, undefined) of
        undefined -> {error, api_error(400, missing_idempotency_key)};
        <<>> -> {error, api_error(400, missing_idempotency_key)};
        Key when is_binary(Key), byte_size(Key) =< 255 ->
            {ok, request(Route, Parameters, Headers, Body#{idempotency_key => Key})};
        _ -> {error, api_error(400, invalid_idempotency_key)}
    end.

request(Route, Parameters, Headers, Body) ->
    #{route => Route, parameters => Parameters, headers => Headers, body => Body}.
