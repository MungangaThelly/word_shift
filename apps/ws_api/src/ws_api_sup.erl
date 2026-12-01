-module(ws_api_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init([]) ->
    Child = #{id => ws_api_idempotency,
              start => {ws_api_idempotency, start_link, []},
              restart => permanent,
              shutdown => 5000,
              type => worker,
              modules => [ws_api_idempotency]},
    {ok, {{one_for_one, 1, 5}, [Child]}}.
