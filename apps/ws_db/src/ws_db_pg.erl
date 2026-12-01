-module(ws_db_pg).

-export([connect/0, close/1, query/2, transaction/2]).

-spec connect() -> {ok, pid()} | {error, term()}.
connect() ->
    Host = env("WS_DB_HOST", "localhost"),
    User = env("WS_DB_USER", "word_shift"),
    Password = env("WS_DB_PASSWORD", ""),
    Database = env("WS_DB_NAME", "word_shift"),
    Port = list_to_integer(env("WS_DB_PORT", "5432")),
    epgsql:connect(Host, User, Password, [{database, Database}, {port, Port}]).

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
