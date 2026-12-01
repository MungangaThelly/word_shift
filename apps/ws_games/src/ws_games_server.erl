-module(ws_games_server).
-behaviour(gen_server).

-export([start_link/0, create/5, get/2, move/3, hint/2, abandon/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() -> gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

-spec create(binary(), atom(), binary(), binary(), [binary()]) -> {ok, map()} | {error, term()}.
create(SessionId, Language, Start, Target, Words) ->
    gen_server:call(?MODULE, {create, SessionId, Language, Start, Target, Words}).

-spec get(binary(), binary()) -> {ok, map()} | {error, not_found | forbidden}.
get(SessionId, GameId) -> gen_server:call(?MODULE, {get, SessionId, GameId}).

-spec move(binary(), binary(), binary()) -> {ok, map()} | {error, term()}.
move(SessionId, GameId, Word) -> gen_server:call(?MODULE, {move, SessionId, GameId, Word}).

-spec hint(binary(), binary()) -> {ok, binary(), map()} | {error, term()}.
hint(SessionId, GameId) -> gen_server:call(?MODULE, {hint, SessionId, GameId}).

-spec abandon(binary(), binary()) -> {ok, map()} | {error, term()}.
abandon(SessionId, GameId) -> gen_server:call(?MODULE, {abandon, SessionId, GameId}).

init([]) ->
    case os:getenv("WS_DB_MODE") of
        "postgres" ->
            case ws_db:connect() of
                {ok, Connection} -> {ok, {postgres, Connection}};
                {error, Reason} -> {stop, {database_connection_failed, Reason}}
            end;
        _ -> {ok, {memory, #{}}}
    end.

handle_call({create, SessionId, Language, Start, Target, Words}, _From, {memory, State}) ->
    case ws_core_game_session:new(Start, Target, Words) of
        {error, Reason} -> {reply, {error, Reason}, {memory, State}};
        {ok, GameState} ->
            GameId = list_to_binary(io_lib:format("~b", [erlang:unique_integer([positive])])),
            Game = GameState#{id => GameId, session_id => SessionId, language => Language},
            {reply, {ok, public_game(Game)}, {memory, State#{GameId => Game}}}
    end;
handle_call({create, SessionId, Language, Start, Target, Words}, _From, {postgres, Connection} = State) ->
    case ws_core_game_session:new(Start, Target, Words) of
        {error, Reason} -> {reply, {error, Reason}, State};
        {ok, GameState} ->
            case ws_db_games:create(Connection, SessionId, GameState#{language => Language}, Words) of
                {ok, DbGame} -> {reply, {ok, public_game(DbGame#{session_id => SessionId})}, State};
                {error, Reason} -> {reply, {error, Reason}, State}
            end
    end;
handle_call({get, SessionId, GameId}, _From, {memory, State}) ->
    {reply, public_result(find_authorized(SessionId, GameId, State)), {memory, State}};
handle_call({get, SessionId, GameId}, _From, {postgres, Connection} = State) ->
    {reply, public_result(load_game(Connection, SessionId, GameId)), State};
handle_call({move, SessionId, GameId, Word}, _From, {memory, State}) ->
    memory_reply(transition(SessionId, GameId, fun(Game) -> ws_core_game_session:move(Game, Word) end, State));
handle_call({move, SessionId, GameId, Word}, _From, {postgres, Connection} = State) ->
    {reply, persist_transition(Connection, SessionId, GameId, fun(Game) -> ws_core_game_session:move(Game, Word) end, move), State};
handle_call({hint, SessionId, GameId}, _From, {memory, State}) ->
    memory_reply(transition(SessionId, GameId, fun(Game) -> ws_core_game_session:hint(Game) end, State));
handle_call({hint, SessionId, GameId}, _From, {postgres, Connection} = State) ->
    {reply, persist_transition(Connection, SessionId, GameId, fun(Game) -> ws_core_game_session:hint(Game) end, hint), State};
handle_call({abandon, SessionId, GameId}, _From, {memory, State}) ->
    case find_authorized(SessionId, GameId, State) of
        {error, _} = Error -> {reply, Error, {memory, State}};
        {ok, Game} ->
            Updated = Game#{status => abandoned},
            {reply, {ok, public_game(Updated)}, {memory, State#{GameId => Updated}}}
    end;
handle_call({abandon, SessionId, GameId}, _From, {postgres, Connection} = State) ->
    case load_game(Connection, SessionId, GameId) of
        {error, _} = Error -> {reply, Error, State};
        {ok, Game} ->
            Updated = Game#{status => abandoned},
            {reply, db_update(Connection, Updated), State}
    end.

handle_cast(_Message, State) -> {noreply, State}.
handle_info(_Info, State) -> {noreply, State}.
terminate(_Reason, {postgres, Connection}) -> ws_db:close(Connection);
terminate(_Reason, _State) -> ok.
code_change(_OldVsn, State, _Extra) -> {ok, State}.

transition(SessionId, GameId, Fun, State) ->
    case find_authorized(SessionId, GameId, State) of
        {error, _} = Error -> {reply, Error, State};
        {ok, Game} ->
            case Fun(Game) of
                {error, _} = Error -> {reply, Error, State};
                {ok, Updated} -> {reply, {ok, public_game(Updated)}, State#{GameId => Updated}};
                {ok, _Hint, Updated} -> {reply, {ok, _Hint, public_game(Updated)}, State#{GameId => Updated}}
            end
    end.

find_authorized(SessionId, GameId, State) ->
    case maps:get(GameId, State, undefined) of
        undefined -> {error, not_found};
        #{session_id := SessionId} = Game -> {ok, Game};
        _ -> {error, forbidden}
    end.

public_result({error, _} = Error) -> Error;
public_result({ok, Game}) -> {ok, public_game(Game)}.

public_game(Game) -> maps:without([allowed_words, used_words, session_id], Game).

memory_reply({reply, Reply, NewState}) -> {reply, Reply, {memory, NewState}}.

load_game(Connection, SessionId, GameId) ->
    case ws_db_games:find(Connection, SessionId, GameId) of
        {error, _} = Error -> Error;
        {ok, DbGame} ->
            case ws_db_games:list_moves(Connection, GameId) of
                {ok, Moves} -> {ok, reconstruct(DbGame, Moves)};
                {error, Reason} -> {error, Reason}
            end
    end.

reconstruct(Game, Moves) ->
    Used = [maps:get(start_word, Game) | [maps:get(to_word, Move) || Move <- Moves]],
    Game#{used_words => Used, move_count => length(Moves)}.

persist_transition(Connection, SessionId, GameId, Fun, Kind) ->
    case load_game(Connection, SessionId, GameId) of
        {error, _} = Error -> Error;
        {ok, Game} ->
            case Fun(Game) of
                {error, _} = Error -> Error;
                {ok, Updated} -> persist_updated(Connection, Game, Updated, Kind);
                {ok, Hint, Updated} ->
                    case db_update(Connection, Updated) of
                        {ok, Public} -> {ok, Hint, Public};
                        Error -> Error
                    end
            end
    end.

persist_updated(Connection, Previous, Updated, move) ->
    case ws_db_games:insert_move(Connection, maps:get(id, Updated), maps:get(move_count, Updated),
                                  maps:get(current_word, Previous), maps:get(current_word, Updated)) of
        {ok, _} -> db_update(Connection, Updated);
        {error, Reason} -> {error, Reason}
    end;
persist_updated(Connection, _Previous, Updated, _Kind) -> db_update(Connection, Updated).

db_update(Connection, Game) ->
    case ws_db_games:update(Connection, Game) of
        {ok, Updated} -> {ok, public_game(Updated)};
        Error -> Error
    end.
