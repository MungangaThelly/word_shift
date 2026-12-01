-module(ws_api_service).

-export([handle/4]).

-spec handle(get | post, binary(), map(), map()) -> map().
handle(Method, Path, Headers, Body) ->
    case ws_api_request:validate(Method, Path, Headers, Body) of
        {error, Response} -> Response;
        {ok, Request} -> dispatch(Request)
    end.

dispatch(#{route := create_session}) ->
    {ok, Session} = ws_sessions_server:create(),
    response(201, Session);
dispatch(#{route := list_languages}) ->
    response(200, #{languages => [#{code => <<"fr">>, name => <<"Français">>},
                                  #{code => <<"en">>, name => <<"English">>}]});
dispatch(#{route := create_game, headers := Headers, body := Body}) ->
    with_session(Headers, fun(Session) ->
        Required = [language, start_word, target_word, words],
        case maps:with(Required, Body) of
            #{language := Language, start_word := Start, target_word := Target, words := Words} ->
                case ws_games_server:create(maps:get(id, Session), Language, Start, Target, Words) of
                    {ok, Game} -> response(201, Game);
                    {error, Reason} -> error_response(422, Reason)
                end;
            _ -> error_response(400, invalid_game_payload)
        end
    end);
dispatch(#{route := get_game, headers := Headers, parameters := #{game_id := GameId}}) ->
    with_session(Headers, fun(Session) -> result_response(ws_games_server:get(maps:get(id, Session), GameId)) end);
dispatch(#{route := submit_move, headers := Headers, parameters := #{game_id := GameId}, body := #{word := Word, idempotency_key := Key} = Body}) ->
    with_session(Headers, fun(Session) ->
        idempotent(Session, Key, {submit_move, GameId, Body}, fun() ->
            result_response(ws_games_server:move(maps:get(id, Session), GameId, Word))
        end)
    end);
dispatch(#{route := request_hint, headers := Headers, parameters := #{game_id := GameId}, body := #{idempotency_key := Key} = Body}) ->
    with_session(Headers, fun(Session) ->
        idempotent(Session, Key, {request_hint, GameId, Body}, fun() ->
            result_response(ws_games_server:hint(maps:get(id, Session), GameId))
        end)
    end);
dispatch(#{route := abandon_game, headers := Headers, parameters := #{game_id := GameId}}) ->
    with_session(Headers, fun(Session) -> result_response(ws_games_server:abandon(maps:get(id, Session), GameId)) end);
dispatch(_) ->
    error_response(400, invalid_payload).

with_session(Headers, Fun) ->
    case maps:get(<<"x-session-token">>, Headers, undefined) of
        undefined -> error_response(401, missing_session);
        Token ->
            case ws_sessions_server:authenticate(Token) of
                {ok, Session} -> Fun(Session);
                {error, _} -> error_response(401, invalid_session)
            end
    end.

result_response({ok, Value}) -> response(200, Value);
result_response({ok, Hint, Value}) -> response(200, #{hint => Hint, game => Value});
result_response({error, not_found}) -> error_response(404, not_found);
result_response({error, forbidden}) -> error_response(403, forbidden);
result_response({error, Reason}) -> error_response(422, Reason).

response(Status, Body) -> #{status => Status, body => Body}.
error_response(Status, Code) -> response(Status, #{error => Code}).

idempotent(Session, Key, Fingerprint, Fun) ->
    case ws_api_idempotency:run(maps:get(id, Session), Key, Fingerprint, Fun) of
        {ok, Response} -> Response;
        {error, conflict} -> error_response(409, idempotency_key_conflict)
    end.
