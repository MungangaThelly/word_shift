-module(ws_api).
-behaviour(application).

-export([start/2, stop/1]).

start(_StartType, _StartArgs) ->
    ws_api_sup:start_link().

stop(_State) ->
    ok.
