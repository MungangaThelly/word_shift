-module(ws_sessions_server).
-behaviour(gen_server).

-export([start_link/0, create/0, authenticate/1, touch/1, delete_expired/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-define(SESSION_TTL, 7 * 24 * 60 * 60).

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec create() -> {ok, map()} | {error, term()}.
create() -> gen_server:call(?MODULE, create).

-spec authenticate(binary()) -> {ok, map()} | {error, expired | invalid_token}.
authenticate(Token) -> gen_server:call(?MODULE, {authenticate, Token}).

-spec touch(binary()) -> {ok, map()} | {error, expired | invalid_token}.
touch(Token) -> gen_server:call(?MODULE, {touch, Token}).

-spec delete_expired() -> non_neg_integer().
delete_expired() -> gen_server:call(?MODULE, delete_expired).

init([]) ->
    case os:getenv("WS_DB_MODE") of
        "postgres" ->
            case ws_db:connect() of
                {ok, Connection} -> {ok, {postgres, Connection}};
                {error, Reason} -> {stop, {database_connection_failed, Reason}}
            end;
        _ ->
            {ok, {memory, #{}}}
    end.

handle_call(create, _From, {memory, State}) ->
    Token = new_token(),
    Id = list_to_binary(io_lib:format("~b", [erlang:unique_integer([positive])])),
    Now = erlang:system_time(second),
    Session = #{id => Id, token_hash => hash(Token), last_activity_at => Now,
                expires_at => Now + ?SESSION_TTL},
    Reply = {ok, #{id => Id, token => Token, expires_at => Now + ?SESSION_TTL}},
    {reply, Reply, {memory, State#{hash(Token) => Session}}};
handle_call(create, _From, {postgres, Connection} = State) ->
    Token = new_token(),
    case ws_db_sessions:create(Connection, hash(Token), ?SESSION_TTL) of
        {ok, Session} ->
            {reply, {ok, (public_session(Session))#{token => Token}}, State};
        {error, Reason} ->
            {reply, {error, Reason}, State}
    end;
handle_call({authenticate, Token}, _From, {memory, State}) ->
    {Reply, NewState} = memory_find_valid(Token, State, false),
    {reply, Reply, {memory, NewState}};
handle_call({authenticate, Token}, _From, {postgres, Connection} = State) ->
    {reply, find_postgres(Connection, Token, false), State};
handle_call({touch, Token}, _From, {memory, State}) ->
    {Reply, NewState} = memory_find_valid(Token, State, true),
    {reply, Reply, {memory, NewState}};
handle_call({touch, Token}, _From, {postgres, Connection} = State) ->
    {reply, find_postgres(Connection, Token, true), State};
handle_call(delete_expired, _From, {memory, State}) ->
    Now = erlang:system_time(second),
    NewState = maps:filter(fun(_Hash, Session) -> maps:get(expires_at, Session) > Now end, State),
    {reply, maps:size(State) - maps:size(NewState), {memory, NewState}};
handle_call(delete_expired, _From, {postgres, Connection} = State) ->
    Reply = case ws_db_sessions:delete_expired(Connection) of
        {ok, Count} -> Count;
        {error, _Reason} -> 0
    end,
    {reply, Reply, State}.

handle_cast(_Message, State) -> {noreply, State}.
handle_info(_Info, State) -> {noreply, State}.

terminate(_Reason, {postgres, Connection}) -> ws_db:close(Connection);
terminate(_Reason, _State) -> ok.

code_change(_OldVsn, State, _Extra) -> {ok, State}.

memory_find_valid(Token, State, Renew) ->
    TokenHash = hash(Token),
    case maps:get(TokenHash, State, undefined) of
        undefined -> {{error, invalid_token}, State};
        Session ->
            Now = erlang:system_time(second),
            case maps:get(expires_at, Session) > Now of
                false -> {{error, expired}, maps:remove(TokenHash, State)};
                true ->
                    Updated = case Renew of
                        true -> Session#{last_activity_at => Now, expires_at => Now + ?SESSION_TTL};
                        false -> Session
                    end,
                    {{ok, maps:without([token_hash], Updated)}, State#{TokenHash => Updated}}
            end
    end.

find_postgres(Connection, Token, Renew) ->
    Result = case Renew of
        true -> ws_db_sessions:renew(Connection, hash(Token), ?SESSION_TTL);
        false -> ws_db_sessions:find_valid(Connection, hash(Token))
    end,
    case Result of
        {ok, Session} -> {ok, public_session(Session)};
        {error, not_found} -> {error, invalid_token};
        {error, _Reason} -> {error, invalid_token}
    end.

public_session(Session) ->
    #{id => format_id(maps:get(id, Session)),
      expires_at => timestamp_to_epoch(maps:get(expires_at, Session)),
      last_activity_at => timestamp_to_epoch(maps:get(last_activity_at, Session))}.

new_token() -> base64:encode(crypto:strong_rand_bytes(32)).
hash(Token) -> crypto:hash(sha256, Token).

timestamp_to_epoch(Value) when is_integer(Value) -> Value;
timestamp_to_epoch({{Year, Month, Day}, {Hour, Minute, Second}}) ->
    calendar:datetime_to_gregorian_seconds({{Year, Month, Day}, {Hour, Minute, Second}})
        - calendar:datetime_to_gregorian_seconds({{1970, 1, 1}, {0, 0, 0}});
timestamp_to_epoch(_Value) -> erlang:system_time(second).

format_id(Value) when is_binary(Value), byte_size(Value) =:= 16 ->
    list_to_binary([io_lib:format("~2.16.0b", [Byte]) || <<Byte>> <= Value]);
format_id(Value) -> Value.
