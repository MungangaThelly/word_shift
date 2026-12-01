-module(ws_games_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() -> supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init([]) ->
    Child = #{id => ws_games_server,
              start => {ws_games_server, start_link, []},
              restart => permanent,
              shutdown => 5000,
              type => worker,
              modules => [ws_games_server]},
    {ok, {{one_for_one, 1, 5}, [Child]}}.
