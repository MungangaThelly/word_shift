ALTER TABLE games
    DROP CONSTRAINT IF EXISTS games_allowed_words_array;

ALTER TABLE games
    DROP COLUMN IF EXISTS allowed_words;
