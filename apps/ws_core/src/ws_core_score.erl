-module(ws_core_score).

-export([move_points/1, hint_penalty/0, final_score/3]).

-spec move_points(boolean()) -> integer().
move_points(true) -> 10;
move_points(false) -> 0.

-spec hint_penalty() -> integer().
hint_penalty() -> -5.

-spec final_score(integer(), boolean(), non_neg_integer()) -> non_neg_integer().
final_score(MoveScore, ReachedMinimalPath, HintCount) ->
    MinimalBonus = case ReachedMinimalPath of true -> 20; false -> 0 end,
    max(0, MoveScore + MinimalBonus + HintCount * hint_penalty()).
