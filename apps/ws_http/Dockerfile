FROM erlang:27

WORKDIR /app

COPY rebar.config rebar.lock ./
COPY apps ./apps

RUN rebar3 compile

ENV PORT=8080
EXPOSE 8080

CMD ["rebar3", "shell", "--apps", "ws_http"]
