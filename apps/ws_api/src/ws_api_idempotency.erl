-module(ws_api_idempotency).

-behaviour(gen_server).

-export([start_link/0, run/4, reset/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

-define(TABLE, ws_api_idempotency).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec run(binary(), binary(), term(), fun(() -> term())) -> {ok, term()} | {error, conflict}.
run(SessionId, Key, Fingerprint, Fun) when is_function(Fun, 0) ->
    ensure_started(),
    gen_server:call(?MODULE, {run, SessionId, Key, Fingerprint, Fun}).

-spec reset() -> true.
reset() ->
    ensure_started(),
    gen_server:call(?MODULE, reset).

init([]) ->
    ets:new(?TABLE, [named_table, protected, set]),
    {ok, #{}}.

handle_call({run, SessionId, Key, Fingerprint, Fun}, _From, State) ->
    LookupKey = {SessionId, Key},
    Reply = case ets:lookup(?TABLE, LookupKey) of
        [] ->
            Value = Fun(),
            true = ets:insert_new(?TABLE, {LookupKey, Fingerprint, Value}),
            {ok, Value};
        [{LookupKey, Fingerprint, Value}] ->
            {ok, Value};
        [{LookupKey, _OtherFingerprint, _Value}] ->
            {error, conflict}
    end,
    {reply, Reply, State};
handle_call(reset, _From, State) ->
    ets:delete_all_objects(?TABLE),
    {reply, true, State}.

handle_cast(_Message, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVersion, State, _Extra) ->
    {ok, State}.

ensure_started() ->
    case whereis(?MODULE) of
        undefined ->
            case gen_server:start({local, ?MODULE}, ?MODULE, [], []) of
                {ok, _Pid} -> ok;
                {error, {already_started, _Pid}} -> ok
            end;
        _Pid ->
            ok
    end.
