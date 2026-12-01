-module(ws_http_handler).
-behaviour(cowboy_handler).

-export([init/2]).

init(Req0, State) ->
    Path = cowboy_req:path(Req0),
    case cowboy_req:method(Req0) of
        <<"OPTIONS">> ->
            Req1 = cowboy_req:reply(204, cors_headers(), <<>>, Req0),
            {ok, Req1, State};
        RawMethod ->
            case Path of
                <<"/healthz">> -> health_response(Req0, State, RawMethod);
                <<"/readyz">> -> readiness_response(Req0, State, RawMethod);
                _ -> api_response(Req0, State, RawMethod, Path)
            end
    end.

health_response(Req0, State, RawMethod) ->
    Json = jsx:encode(#{status => ok, service => word_shift}),
    Req1 = cowboy_req:reply(200,
                            maps:merge(#{<<"content-type">> => <<"application/json">>}, cors_headers()),
                            Json, Req0),
    log_request(RawMethod, <<"/healthz">>, 200),
    {ok, Req1, State}.

readiness_response(Req0, State, RawMethod) ->
    Ready = is_pid(whereis(ws_sessions_server)) andalso is_pid(whereis(ws_games_server)),
    {Status, Body} = case Ready of
        true -> {200, #{status => ready, service => word_shift}};
        false -> {503, #{status => not_ready, service => word_shift}}
    end,
    Req1 = cowboy_req:reply(Status,
                            maps:merge(#{<<"content-type">> => <<"application/json">>}, cors_headers()),
                            jsx:encode(Body), Req0),
    log_request(RawMethod, <<"/readyz">>, Status),
    {ok, Req1, State}.

api_response(Req0, State, RawMethod, Path) ->
    Method = method(RawMethod),
    {ok, RawBody, Req1} = cowboy_req:read_body(Req0, #{length => 65536, period => 5000}),
    Headers = headers(Req1),
    Body = normalize_body(decode_body(RawBody)),
    Response = ws_api_service:handle(Method, Path, Headers, Body),
    Status = maps:get(status, Response),
    Json = jsx:encode(maps:get(body, Response)),
    ResponseHeaders = maps:merge(#{<<"content-type">> => <<"application/json">>},
                                 cors_headers()),
    Req2 = cowboy_req:reply(Status, ResponseHeaders, Json, Req1),
    log_request(RawMethod, Path, Status),
    {ok, Req2, State}.

log_request(Method, Path, Status) ->
    logger:info(#{event => http_request, method => Method, path => Path, status => Status}).

cors_headers() ->
    #{<<"access-control-allow-origin">> => cors_origin(),
      <<"access-control-allow-methods">> => <<"GET, POST, OPTIONS">>,
      <<"access-control-allow-headers">> => <<"content-type, x-session-token, idempotency-key">>,
      <<"access-control-max-age">> => <<"600">>,
      <<"x-content-type-options">> => <<"nosniff">>,
      <<"x-frame-options">> => <<"DENY">>,
      <<"referrer-policy">> => <<"no-referrer">>}.

cors_origin() ->
    case os:getenv("WS_CORS_ORIGIN") of
        false -> <<"http://localhost:3000">>;
        Origin -> list_to_binary(Origin)
    end.

method(<<"GET">>) -> get;
method(<<"POST">>) -> post;
method(_) -> post.

headers(Req) ->
    #{<<"x-session-token">> => cowboy_req:header(<<"x-session-token">>, Req),
      <<"idempotency-key">> => cowboy_req:header(<<"idempotency-key">>, Req)}.

decode_body(<<>>) -> #{};
decode_body(RawBody) ->
    try jsx:decode(RawBody, [return_maps]) of
        Body when is_map(Body) -> Body;
        _ -> #{}
    catch
        _:_ -> #{}
    end.

normalize_body(Body) when is_map(Body) ->
    maps:fold(fun(Key, Value, Acc) ->
        NormalizedKey = normalize_key(Key),
        Acc#{NormalizedKey => normalize_value(NormalizedKey, Value)}
    end, #{}, Body);
normalize_body(Body) -> Body.

normalize_key(<<"language">>) -> language;
normalize_key(<<"start_word">>) -> start_word;
normalize_key(<<"target_word">>) -> target_word;
normalize_key(<<"words">>) -> words;
normalize_key(<<"word">>) -> word;
normalize_key(Key) -> Key.

normalize_value(language, <<"en">>) -> en;
normalize_value(language, <<"fr">>) -> fr;
normalize_value(_Key, Value) when is_list(Value) -> [normalize_value(item, Item) || Item <- Value];
normalize_value(_Key, Value) -> Value.
