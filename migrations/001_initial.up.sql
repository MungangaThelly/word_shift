CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE languages (
    code text PRIMARY KEY,
    name text NOT NULL,
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT languages_code_format CHECK (code ~ '^[a-z]{2,8}$')
);

CREATE TABLE users (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    email text UNIQUE,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sessions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    token_hash bytea NOT NULL UNIQUE,
    expires_at timestamptz NOT NULL,
    last_activity_at timestamptz NOT NULL DEFAULT now(),
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT sessions_expiry_after_creation CHECK (expires_at > created_at)
);

CREATE INDEX sessions_expiry_idx ON sessions (expires_at);
CREATE INDEX sessions_activity_idx ON sessions (last_activity_at);

CREATE TABLE games (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id uuid NOT NULL REFERENCES sessions(id) ON DELETE RESTRICT,
    language_code text NOT NULL REFERENCES languages(code),
    mode text NOT NULL,
    difficulty text NOT NULL,
    start_word text NOT NULL,
    target_word text NOT NULL,
    current_word text NOT NULL,
    status text NOT NULL DEFAULT 'active',
    minimal_length integer NOT NULL CHECK (minimal_length >= 0),
    score integer NOT NULL DEFAULT 0 CHECK (score >= 0),
    hint_count integer NOT NULL DEFAULT 0 CHECK (hint_count >= 0),
    started_at timestamptz NOT NULL DEFAULT now(),
    last_activity_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    CONSTRAINT games_mode_check CHECK (mode IN ('free', 'challenge')),
    CONSTRAINT games_difficulty_check CHECK (difficulty IN ('easy', 'intermediate', 'hard')),
    CONSTRAINT games_status_check CHECK (status IN ('active', 'completed', 'abandoned')),
    CONSTRAINT games_words_nonempty CHECK (start_word <> '' AND target_word <> '' AND current_word <> '')
);

CREATE INDEX games_session_activity_idx ON games (session_id, last_activity_at DESC);
CREATE INDEX games_status_idx ON games (status);

CREATE TABLE game_moves (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    game_id uuid NOT NULL REFERENCES games(id) ON DELETE CASCADE,
    move_number integer NOT NULL CHECK (move_number > 0),
    from_word text NOT NULL,
    to_word text NOT NULL,
    is_valid boolean NOT NULL,
    points integer NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (game_id, move_number)
);

CREATE INDEX game_moves_game_idx ON game_moves (game_id, move_number);

CREATE TABLE player_progress (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    language_code text NOT NULL REFERENCES languages(code),
    games_played integer NOT NULL DEFAULT 0 CHECK (games_played >= 0),
    games_completed integer NOT NULL DEFAULT 0 CHECK (games_completed >= 0),
    total_score integer NOT NULL DEFAULT 0 CHECK (total_score >= 0),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (user_id, language_code)
);

CREATE TABLE idempotency_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id uuid NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
    idempotency_key text NOT NULL,
    request_fingerprint bytea NOT NULL,
    response_status integer NOT NULL,
    response_body jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    UNIQUE (session_id, idempotency_key),
    CONSTRAINT idempotency_key_not_empty CHECK (length(idempotency_key) BETWEEN 1 AND 255),
    CONSTRAINT idempotency_status_valid CHECK (response_status BETWEEN 100 AND 599)
);

CREATE INDEX idempotency_expiry_idx ON idempotency_requests (expires_at);

INSERT INTO languages (code, name) VALUES
    ('fr', 'Français'),
    ('en', 'English')
ON CONFLICT (code) DO NOTHING;
