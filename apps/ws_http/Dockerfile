FROM erlang:27

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends rebar3 \
    && rm -rf /var/lib/apt/lists/*

COPY rebar.config rebar.lock ./
COPY apps ./apps

RUN rebar3 compile

ENV PORT=10000
EXPOSE 10000

CMD ["sh", "-c", "exec erl -noshell -pa _build/default/lib/*/ebin -eval 'case application:ensure_all_started(ws_http) of {ok, _} -> timer:sleep(infinity); {error, Reason} -> io:format(standard_error, \"Startup failed: ~p~n\", [Reason]), halt(1) end.'"]
