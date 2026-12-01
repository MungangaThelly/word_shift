-module(ws_http_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() -> supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init([]) ->
    Dispatch = cowboy_router:compile([
        {'_', [{<<"/api/v1/[...]">>, ws_http_handler, []},
               {<<"/healthz">>, ws_http_handler, []},
               {<<"/readyz">>, ws_http_handler, []}]}
    ]),
    Port = application:get_env(ws_http, port, 8080),
    {ok, _} = cowboy:start_clear(ws_http_listener,
                                 [{port, Port}],
                                 #{env => #{dispatch => Dispatch}}),
    {ok, {{one_for_one, 1, 5}, []}}.
