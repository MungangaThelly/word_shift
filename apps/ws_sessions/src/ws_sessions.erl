-module(ws_sessions).
-behaviour(application).

-export([start/2, stop/1]).

start(_StartType, _StartArgs) ->
    ws_sessions_sup:start_link().

stop(_State) ->
    ok.
