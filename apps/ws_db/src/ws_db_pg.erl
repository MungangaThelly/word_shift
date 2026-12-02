-module(ws_db_pg).

-export([connect/0, close/1, query/2, transaction/2]).

-spec connect() -> {ok, pid()} | {error, term()}.
connect() ->
    connect(1).

connect(Attempt) when Attempt =< 10 ->
    case connect_once() of
        {ok, _Connection} = Result ->
            Result;
        {error, _Reason} = Error when Attempt =:= 10 ->
            Error;
        {error, _Reason} ->
            timer:sleep(2000),
            connect(Attempt + 1)
    end.

connect_once() ->
    case os:getenv("WS_DB_URL") of
        false -> connect_from_parts();
        Url -> connect_url(Url)
    end.

connect_from_parts() ->
    Host = env("WS_DB_HOST", "localhost"),
    User = env("WS_DB_USER", "word_shift"),
    Password = env("WS_DB_PASSWORD", ""),
    Database = env("WS_DB_NAME", "word_shift"),
    Port = list_to_integer(env("WS_DB_PORT", "5432")),
    epgsql:connect(Host, User, Password, [{database, Database}, {port, Port}]).

connect_url(Url) ->
    Parsed = uri_string:parse(Url),
    Host = as_list(maps:get(host, Parsed)),
    Port = maps:get(port, Parsed, 5432),
    Database = string:trim(as_list(maps:get(path, Parsed)), leading, "/"),
    {User, Password} = userinfo(maps:get(userinfo, Parsed, "")),
    epgsql:connect(Host, User, Password, [{database, Database}, {port, Port}]).

userinfo(Value) ->
    Parts = string:split(uri_string:percent_decode(as_list(Value)), ":", all),
    case Parts of
        [User, Password] -> {User, Password};
        [User | PasswordParts] -> {User, string:join(PasswordParts, ":")};
        _ -> {"", ""}
    end.

as_list(Value) when is_binary(Value) -> binary_to_list(Value);
as_list(Value) -> Value.

-spec close(pid()) -> ok.
close(Connection) -> epgsql:close(Connection).

-spec query(pid(), iodata()) -> {ok, term()} | {error, term()}.
query(Connection, Sql) -> epgsql:squery(Connection, Sql).

-spec transaction(pid(), fun((pid()) -> term())) -> {ok, term()} | {error, term()}.
transaction(Connection, Fun) ->
    case epgsql:squery(Connection, "BEGIN") of
        {ok, _} ->
            try Fun(Connection) of
                {ok, _Value} = Result ->
                    case epgsql:squery(Connection, "COMMIT") of
                        {ok, _} -> Result;
                        {error, Reason} -> {error, {commit_failed, Reason}}
                    end;
                {error, Reason} ->
                    _ = epgsql:squery(Connection, "ROLLBACK"),
                    {error, Reason};
                Value ->
                    case epgsql:squery(Connection, "COMMIT") of
                        {ok, _} -> {ok, Value};
                        {error, Reason} -> {error, {commit_failed, Reason}}
                    end
            catch
                Class:Reason:Stacktrace ->
                    _ = epgsql:squery(Connection, "ROLLBACK"),
                    {error, {transaction_exception, Class, Reason, Stacktrace}}
            end;
        {error, Reason} -> {error, {begin_failed, Reason}}
    end.

env(Name, Default) ->
    case os:getenv(Name) of
        false -> Default;
        Value -> Value
    end.
