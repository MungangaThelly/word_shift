-module(ws_core).
-behaviour(application).

-export([start/2, stop/1]).

start(_StartType, _StartArgs) ->
    ws_core_sup:start_link().

stop(_State) ->
    ok.
