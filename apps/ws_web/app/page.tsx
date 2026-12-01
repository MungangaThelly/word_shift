"use client";

import { useEffect, useState } from "react";

type Game = {
  id: string;
  status: "active" | "completed" | "abandoned";
  current_word: string;
  target_word: string;
  move_count: number;
  score: number;
  hint_count: number;
};

type HintResponse = { hint: string; game: Game };

const API_BASE = process.env.NEXT_PUBLIC_API_BASE ?? "http://localhost:8080/api/v1";
const DEMO_WORDS = ["cat", "cot", "cog", "dog"];
const SESSION_STORAGE_KEY = "word_shift_session_token";
const GAME_STORAGE_KEY = "word_shift_game_id";
const HISTORY_STORAGE_KEY = "word_shift_game_history";

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const response = await fetch(`${API_BASE}${path}`, {
    ...init,
    headers: { "content-type": "application/json", ...(init?.headers ?? {}) }
  });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    throw new Error(body.error ?? `Erreur HTTP ${response.status}`);
  }
  return response.json() as Promise<T>;
}

export default function Home() {
  const [sessionToken, setSessionToken] = useState("");
  const [game, setGame] = useState<Game | null>(null);
  const [word, setWord] = useState("");
  const [history, setHistory] = useState<string[]>([]);
  const [hint, setHint] = useState("");
  const [message, setMessage] = useState("Commence une partie de démonstration.");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const savedToken = localStorage.getItem(SESSION_STORAGE_KEY);
    const savedGameId = localStorage.getItem(GAME_STORAGE_KEY);
    const savedHistory = localStorage.getItem(HISTORY_STORAGE_KEY);
    if (!savedToken || !savedGameId) return;

    setSessionToken(savedToken);
    if (savedHistory) {
      try {
        const parsedHistory = JSON.parse(savedHistory);
        if (Array.isArray(parsedHistory) && parsedHistory.every((item) => typeof item === "string")) {
          setHistory(parsedHistory);
        }
      } catch {
        localStorage.removeItem(HISTORY_STORAGE_KEY);
      }
    }
    request<Game>(`/games/${savedGameId}`, {
      headers: { "x-session-token": savedToken }
    }).then((savedGame) => {
      setGame(savedGame);
      setHistory((previous) => previous.length > 0 ? previous : [savedGame.current_word]);
      setMessage("Partie reprise.");
    }).catch(() => {
      localStorage.removeItem(GAME_STORAGE_KEY);
      setMessage("La partie précédente n'est plus disponible.");
    });
  }, []);

  async function startGame() {
    setBusy(true);
    setMessage("");
    try {
      const session = await request<{ token: string }>("/sessions", { method: "POST", body: "{}" });
      setSessionToken(session.token);
      localStorage.setItem(SESSION_STORAGE_KEY, session.token);
      const nextGame = await request<Game>("/games", {
        method: "POST",
        headers: { "x-session-token": session.token },
        body: JSON.stringify({ language: "en", start_word: "cat", target_word: "dog", words: DEMO_WORDS })
      });
      setGame(nextGame);
      localStorage.setItem(GAME_STORAGE_KEY, nextGame.id);
      setHistory([nextGame.current_word]);
      localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify([nextGame.current_word]));
      setHint("");
      setMessage("À toi de jouer : une seule lettre par coup.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Impossible de démarrer la partie.");
    } finally {
      setBusy(false);
    }
  }

  async function submitMove(event: React.FormEvent) {
    event.preventDefault();
    if (!game || !word.trim() || game.status !== "active") return;
    setBusy(true);
    try {
      const nextGame = await request<Game>(`/games/${game.id}/moves`, {
        method: "POST",
        headers: { "x-session-token": sessionToken, "idempotency-key": crypto.randomUUID() },
        body: JSON.stringify({ word: word.trim().toLowerCase() })
      });
      setGame(nextGame);
      localStorage.setItem(GAME_STORAGE_KEY, nextGame.id);
      setHistory((previous) => {
        const nextHistory = [...previous, nextGame.current_word];
        localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(nextHistory));
        return nextHistory;
      });
      setWord("");
      setMessage(nextGame.status === "completed" ? "Bravo, partie terminée !" : "Coup enregistré.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Coup refusé.");
    } finally {
      setBusy(false);
    }
  }

  async function requestHint() {
    if (!game || game.status !== "active") return;
    setBusy(true);
    try {
      const result = await request<HintResponse>(`/games/${game.id}/hints`, {
        method: "POST",
        headers: { "x-session-token": sessionToken, "idempotency-key": crypto.randomUUID() },
        body: "{}"
      });
      setGame(result.game);
      setHint(result.hint);
      setMessage("Indice obtenu : -5 points.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Indice indisponible.");
    } finally {
      setBusy(false);
    }
  }

  async function abandonGame() {
    if (!game || game.status !== "active") return;
    setBusy(true);
    try {
      const nextGame = await request<Game>(`/games/${game.id}/abandon`, {
        method: "POST",
        headers: { "x-session-token": sessionToken },
        body: "{}"
      });
      setGame(nextGame);
      localStorage.removeItem(GAME_STORAGE_KEY);
      localStorage.removeItem(HISTORY_STORAGE_KEY);
      setMessage("Partie abandonnée.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Impossible d'abandonner la partie.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="shell">
      <section className="hero">
        <p className="eyebrow">WORD SHIFT · JEU DE MOTS</p>
        <h1>Change le mot.<br /><span>Garde le rythme.</span></h1>
        <p className="intro">Atteins le mot cible en ne changeant qu&apos;une lettre à chaque coup.</p>
      </section>
      <section className="card" aria-live="polite">
        {!game ? (
          <>
            <div className="word-pair"><span>CAT</span><strong>→</strong><span>DOG</span></div>
            <p className="muted">Parcours de démonstration : CAT → COT → COG → DOG</p>
            <button onClick={startGame} disabled={busy}>{busy ? "Connexion…" : "Commencer"}</button>
          </>
        ) : (
          <>
            <div className="stats"><span>Score <b>{game.score}</b></span><span>Coups <b>{game.move_count}</b></span></div>
            <p className="label">Mot actuel</p><div className="current-word">{game.current_word.toUpperCase()}</div>
            <p className="target">Cible : <b>{game.target_word.toUpperCase()}</b></p>
            <div className="history" aria-label="Historique des mots">
              {history.map((item, index) => <span key={`${item}-${index}`}>{item.toUpperCase()}</span>)}
            </div>
            <form onSubmit={submitMove} className="move-form">
              <input id="move-word" name="word" value={word} onChange={(event) => setWord(event.target.value)} placeholder="Nouveau mot" maxLength={8} disabled={busy || game.status !== "active"} />
              <button type="submit" disabled={busy || !word.trim() || game.status !== "active"}>Jouer</button>
            </form>
            <div className="actions">
              <button className="secondary" onClick={requestHint} disabled={busy || game.status !== "active"}>Demander un indice</button>
              <button className="text-button" onClick={abandonGame} disabled={busy || game.status !== "active"}>Abandonner</button>
            </div>
            {hint && <p className="hint"><b>Indice :</b> {hint}</p>}
            <p className="status">{message}</p>
            {game.status !== "active" && (
              <button className="secondary new-game" onClick={startGame} disabled={busy}>
                {busy ? "Connexion…" : "Nouvelle partie"}
              </button>
            )}
          </>
        )}
      </section>
    </main>
  );
}
