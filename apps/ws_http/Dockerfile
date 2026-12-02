FROM erlang:27

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends rebar3 \
    && rm -rf /var/lib/apt/lists/*

COPY rebar.config rebar.lock ./
COPY apps ./apps

RUN rebar3 compile

ENV PORT=8080
EXPOSE 8080

CMD ["rebar3", "shell", "--apps", "ws_http"]
