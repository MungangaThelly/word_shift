ALTER TABLE games
    ADD COLUMN allowed_words jsonb NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE games
    ADD CONSTRAINT games_allowed_words_array
    CHECK (jsonb_typeof(allowed_words) = 'array');
