-module(ws_db).

-export([connect/0, close/1, query/2, transaction/2]).

-spec connect() -> {ok, pid()} | {error, term()}.
connect() -> ws_db_pg:connect().

-spec close(pid()) -> ok.
close(Connection) -> ws_db_pg:close(Connection).

-spec query(pid(), iodata()) -> {ok, term()} | {error, term()}.
query(Connection, Sql) -> ws_db_pg:query(Connection, Sql).

-spec transaction(pid(), fun((pid()) -> term())) -> {ok, term()} | {error, term()}.
transaction(Connection, Fun) -> ws_db_pg:transaction(Connection, Fun).
