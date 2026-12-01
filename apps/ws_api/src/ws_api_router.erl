-module(ws_api_router).

-export([routes/0, match/2]).

-type route() :: #{method := get | post, path := binary(), name := atom()}.

-spec routes() -> [route()].
routes() ->
    [
        #{method => post, path => <<"/api/v1/sessions">>, name => create_session},
        #{method => get, path => <<"/api/v1/languages">>, name => list_languages},
        #{method => post, path => <<"/api/v1/games">>, name => create_game},
        #{method => get, path => <<"/api/v1/games/:game_id">>, name => get_game},
        #{method => post, path => <<"/api/v1/games/:game_id/moves">>, name => submit_move},
        #{method => post, path => <<"/api/v1/games/:game_id/hints">>, name => request_hint},
        #{method => post, path => <<"/api/v1/games/:game_id/abandon">>, name => abandon_game}
    ].

-spec match(get | post, binary()) -> {ok, atom(), map()} | {error, not_found}.
match(Method, Path) ->
    case [Route || Route <- routes(), maps:get(method, Route) =:= Method, path_matches(maps:get(path, Route), Path)] of
        [Route | _] -> {ok, maps:get(name, Route), path_parameters(maps:get(path, Route), Path)};
        [] -> {error, not_found}
    end.

path_matches(<<"/api/v1/games/:game_id">>, Path) ->
    is_game_path(Path);
path_matches(<<"/api/v1/games/:game_id/moves">>, Path) ->
    has_game_suffix(Path, <<"/moves">>);
path_matches(<<"/api/v1/games/:game_id/hints">>, Path) ->
    has_game_suffix(Path, <<"/hints">>);
path_matches(<<"/api/v1/games/:game_id/abandon">>, Path) ->
    has_game_suffix(Path, <<"/abandon">>);
path_matches(Expected, Expected) ->
    true;
path_matches(_, _) ->
    false.

is_game_path(Path) ->
    case binary:split(Path, <<"/">>, [global]) of
        [<<>>, <<"api">>, <<"v1">>, <<"games">>, GameId] when GameId =/= <<>> -> true;
        _ -> false
    end.

has_game_suffix(Path, Suffix) ->
    PrefixSize = byte_size(Path) - byte_size(Suffix),
    PrefixSize > 0 andalso binary:part(Path, PrefixSize, byte_size(Suffix)) =:= Suffix andalso is_game_path(binary:part(Path, 0, PrefixSize)).

path_parameters(<<"/api/v1/games/:game_id">>, Path) ->
    #{game_id => game_id_from_path(Path, <<>>)};
path_parameters(Route, Path) when Route =:= <<"/api/v1/games/:game_id/moves">>; Route =:= <<"/api/v1/games/:game_id/hints">>; Route =:= <<"/api/v1/games/:game_id/abandon">> ->
    Suffix = case Route of
        <<"/api/v1/games/:game_id/moves">> -> <<"/moves">>;
        <<"/api/v1/games/:game_id/hints">> -> <<"/hints">>;
        _ -> <<"/abandon">>
    end,
    #{game_id => game_id_from_path(Path, Suffix)};
path_parameters(_, _) ->
    #{}.

game_id_from_path(Path, Suffix) ->
    PrefixSize = byte_size(Path) - byte_size(Suffix),
    GamePath = binary:part(Path, 0, PrefixSize),
    [GameId] = lists:nthtail(4, binary:split(GamePath, <<"/">>, [global])),
    GameId.
