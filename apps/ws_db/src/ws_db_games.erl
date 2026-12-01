-module(ws_db_games).

-export([create/4, find/3, list_moves/2, insert_move/5, update/2]).

-spec create(pid(), binary(), map(), [binary()]) ->
    {ok, map()} | {error, term()}.
create(Connection, SessionId, Game, Words) ->
    Sql = <<"INSERT INTO games "
           "(session_id, language_code, mode, difficulty, start_word, target_word, "
           "current_word, minimal_length, allowed_words) "
           "VALUES ($1, $2, 'free', $3, $4, $5, $6, $7, $8::jsonb) "
           "RETURNING id, session_id, language_code, start_word, target_word, "
           "current_word, status, minimal_length, score, hint_count, allowed_words">>,
    Start = maps:get(start_word, Game),
    Target = maps:get(target_word, Game),
    Language = maps:get(language, Game),
    Difficulty = difficulty(length(unicode:characters_to_list(Start))),
    Params = [uuid_param(SessionId), atom_to_binary(Language, utf8), Difficulty, Start, Target,
              maps:get(current_word, Game), maps:get(minimal_length, Game), jsx:encode(Words)],
    case epgsql:equery(Connection, Sql, Params) of
        {ok, _Columns, [Row]} -> {ok, row_to_map(Row)};
        {error, Reason} -> {error, Reason}
    end.

-spec list_moves(pid(), binary()) -> {ok, [map()]} | {error, term()}.
list_moves(Connection, GameId) ->
    Sql = <<"SELECT move_number, from_word, to_word, is_valid, points "
           "FROM game_moves WHERE game_id = $1 ORDER BY move_number">>,
    case epgsql:equery(Connection, Sql, [uuid_param(GameId)]) of
        {ok, _Columns, Rows} -> {ok, [move_to_map(Row) || Row <- Rows]};
        {error, Reason} -> {error, Reason}
    end.

-spec insert_move(pid(), binary(), pos_integer(), binary(), binary()) -> {ok, term()} | {error, term()}.
insert_move(Connection, GameId, MoveNumber, FromWord, ToWord) ->
    Sql = <<"INSERT INTO game_moves (game_id, move_number, from_word, to_word, is_valid, points) "
           "VALUES ($1, $2, $3, $4, true, 10)">>,
    case epgsql:equery(Connection, Sql, [uuid_param(GameId), MoveNumber, FromWord, ToWord]) of
        {ok, _Columns, _Rows} -> {ok, inserted};
        {error, Reason} -> {error, Reason}
    end.

-spec find(pid(), binary(), binary()) -> {ok, map()} | {error, not_found | term()}.
find(Connection, SessionId, GameId) ->
    Sql = <<"SELECT id, session_id, language_code, start_word, target_word, "
           "current_word, status, minimal_length, score, hint_count, allowed_words "
           "FROM games WHERE id = $1 AND session_id = $2">>,
    case epgsql:equery(Connection, Sql, [uuid_param(GameId), uuid_param(SessionId)]) of
        {ok, _Columns, [Row]} -> {ok, row_to_map(Row)};
        {ok, _Columns, []} -> {error, not_found};
        {error, Reason} -> {error, Reason}
    end.

-spec update(pid(), map()) -> {ok, map()} | {error, term()}.
update(Connection, Game) ->
    Sql = <<"UPDATE games SET current_word = $2, status = $3, score = $4, "
           "hint_count = $5, last_activity_at = now(), "
           "completed_at = CASE WHEN $3 = 'completed' THEN now() ELSE completed_at END "
           "WHERE id = $1 RETURNING id, session_id, language_code, start_word, "
           "target_word, current_word, status, minimal_length, score, hint_count, "
           "allowed_words">>,
    Params = [uuid_param(maps:get(id, Game)), maps:get(current_word, Game),
              atom_to_binary(maps:get(status, Game), utf8), maps:get(score, Game),
              maps:get(hint_count, Game)],
    case epgsql:equery(Connection, Sql, Params) of
        {ok, _Columns, [Row]} -> {ok, row_to_map(Row)};
        {ok, _Columns, []} -> {error, not_found};
        {error, Reason} -> {error, Reason}
    end.

row_to_map({Id, SessionId, Language, Start, Target, Current, Status,
            MinimalLength, Score, HintCount, AllowedWords}) ->
    #{id => format_id(Id), session_id => format_id(SessionId),
      language => binary_to_atom(Language, utf8), start_word => Start,
      target_word => Target, current_word => Current,
      status => binary_to_atom(Status, utf8), minimal_length => MinimalLength,
      score => Score, hint_count => HintCount,
      allowed_words => decode_words(AllowedWords)}.

move_to_map({Number, FromWord, ToWord, IsValid, Points}) ->
    #{move_number => Number, from_word => FromWord, to_word => ToWord,
      is_valid => IsValid, points => Points}.

difficulty(Length) when Length =< 4 -> <<"easy">>;
difficulty(Length) when Length =< 6 -> <<"intermediate">>;
difficulty(_Length) -> <<"hard">>.

decode_words(Value) when is_binary(Value) ->
    try jsx:decode(Value, [return_maps]) catch _:_ -> [] end;
decode_words(Value) -> Value.

uuid_param(Value) when is_binary(Value), byte_size(Value) =:= 16 -> Value;
uuid_param(Value) when is_binary(Value), byte_size(Value) =:= 32 -> hex_to_bytes(Value);
uuid_param(Value) -> Value.

hex_to_bytes(Value) ->
    hex_to_bytes(Value, <<>>).

hex_to_bytes(<<>>, Acc) -> Acc;
hex_to_bytes(<<A, B, Rest/binary>>, Acc) ->
    hex_to_bytes(Rest, <<Acc/binary, (hex_digit(A) bsl 4 bor hex_digit(B))>>).

hex_digit(C) when C >= $0, C =< $9 -> C - $0;
hex_digit(C) when C >= $a, C =< $f -> C - $a + 10;
hex_digit(C) when C >= $A, C =< $F -> C - $A + 10.

format_id(Value) when is_binary(Value), byte_size(Value) =:= 16 ->
    list_to_binary([io_lib:format("~2.16.0b", [Byte]) || <<Byte>> <= Value]);
format_id(Value) -> Value.
