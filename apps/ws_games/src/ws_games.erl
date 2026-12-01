-module(ws_games).
-behaviour(application).

-export([start/2, stop/1]).

start(_StartType, _StartArgs) -> ws_games_sup:start_link().
stop(_State) -> ok.
