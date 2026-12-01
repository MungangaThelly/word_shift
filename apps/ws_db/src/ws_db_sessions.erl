-module(ws_db_sessions).

-export([create/3, find_valid/2, renew/3, delete_expired/1]).

-spec create(pid(), binary(), pos_integer()) -> {ok, map()} | {error, term()}.
create(Connection, TokenHash, TtlSeconds) ->
    Sql = <<"INSERT INTO sessions (token_hash, expires_at) "
           "VALUES ($1, now() + make_interval(secs => $2)) "
           "RETURNING id, expires_at, last_activity_at">>,
    case epgsql:equery(Connection, Sql, [TokenHash, TtlSeconds]) of
        {ok, _Columns, [Row]} -> {ok, row_to_map(Row)};
        {error, Reason} -> {error, Reason}
    end.

-spec find_valid(pid(), binary()) -> {ok, map()} | {error, not_found} | {error, term()}.
find_valid(Connection, TokenHash) ->
    Sql = <<"SELECT id, expires_at, last_activity_at "
           "FROM sessions WHERE token_hash = $1 AND expires_at > now()">>,
    case epgsql:equery(Connection, Sql, [TokenHash]) of
        {ok, _Columns, [Row]} -> {ok, row_to_map(Row)};
        {ok, _Columns, []} -> {error, not_found};
        {error, Reason} -> {error, Reason}
    end.

-spec renew(pid(), binary(), pos_integer()) -> {ok, map()} | {error, not_found} | {error, term()}.
renew(Connection, TokenHash, TtlSeconds) ->
    Sql = <<"UPDATE sessions SET last_activity_at = now(), "
           "expires_at = now() + make_interval(secs => $2) "
           "WHERE token_hash = $1 AND expires_at > now() "
           "RETURNING id, expires_at, last_activity_at">>,
    case epgsql:equery(Connection, Sql, [TokenHash, TtlSeconds]) of
        {ok, _Columns, [Row]} -> {ok, row_to_map(Row)};
        {ok, _Columns, []} -> {error, not_found};
        {error, Reason} -> {error, Reason}
    end.

-spec delete_expired(pid()) -> {ok, non_neg_integer()} | {error, term()}.
delete_expired(Connection) ->
    case epgsql:squery(Connection, "DELETE FROM sessions WHERE expires_at <= now()") of
        {ok, Count} when is_integer(Count) -> {ok, Count};
        {ok, _Columns, _Rows} -> {ok, 0};
        {error, Reason} -> {error, Reason}
    end.

row_to_map({Id, ExpiresAt, LastActivityAt}) ->
    #{id => Id, expires_at => ExpiresAt, last_activity_at => LastActivityAt}.
