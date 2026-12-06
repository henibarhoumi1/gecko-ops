import { useEffect, useMemo, useRef, useState } from "react";
import { GoArrow } from "@/components/GoArrow";
import { Button } from "@/components/Button";
import { t } from "@/lib/i18n";
import {
  editLine,
  lineLabel,
  readerLines,
  readSeconds,
  toggleLine,
  type ReaderLine,
  type ShootReel,
} from "./model";
import type { ReelChanges } from "./shootApi";
import { ShotPicker, ShotPlan } from "./ShotPicker";
import { ShotStrip } from "./shots";
import { LineEdit } from "./LineEdit";

/** Keeps the phone's screen on while the reader is open, where the browser allows it. */
function useWakeLock() {
  useEffect(() => {
    type Lock = { release: () => Promise<void> };
    const nav = navigator as Navigator & {
      wakeLock?: { request: (type: "screen") => Promise<Lock> };
    };
    let lock: Lock | null = null;
    let gone = false;
    const take = async () => {
      try {
        if (nav.wakeLock && document.visibilityState === "visible") {
          lock = await nav.wakeLock.request("screen");
          if (gone) void lock.release();
        }
      } catch {
        // Not allowed here (low battery, old browser): the screen may sleep.
      }
    };
    void take();
    document.addEventListener("visibilitychange", take);
    return () => {
      gone = true;
      document.removeEventListener("visibilitychange", take);
      void lock?.release().catch(() => undefined);
    };
  }, []);
}

/** Long lines get smaller type so the whole line fits on the screen. */
export function wordSize(words: string): string {
  const n = words.length;
  if (n > 360) return " is-xlong";
  if (n > 200) return " is-long";
  if (n > 110) return " is-mid";
  return "";
}

/** The number of each body line among body lines only, for "Line 3". */
function beatNumbers(lines: readonly ReaderLine[]): Map<string, number> {
  const numbers = new Map<string, number>();
  let n = 0;
  for (const l of lines) if (l.kind === "beat") numbers.set(l.key, ++n);
  return numbers;
}

const SPEEDS = [
  { id: "slow", px: 22, label: () => t("Slow", "Lent") },
  { id: "normal", px: 38, label: () => t("Normal", "Normal") },
  { id: "fast", px: 60, label: () => t("Fast", "Rapide") },
] as const;

/**
 * Reading lines to the talent on set: one line at a time in very large type, the next one underneath.
 * Tap or press space for the next line. Hook options come first so each one gets shot.
 */
export function Reader({
  reel,
  canTick,
  hasNext,
  startIn = "read",
  onUpdate,
  onNextReel,
  onClose,
}: {
  reel: ShootReel;
  /** Open on the shot plan rather than the lines. */
  startIn?: "read" | "plan" | "prompt";
  canTick: boolean;
  hasNext: boolean;
  onUpdate: (changes: ReelChanges) => void;
  onNextReel: () => void;
  onClose: () => void;
}) {
  useWakeLock();
  const lines = useMemo(() => readerLines(reel), [reel]);
  const numbers = useMemo(() => beatNumbers(lines), [lines]);
  const [index, setIndex] = useState(0);
  const [mode, setMode] = useState<"read" | "prompt" | "plan">(startIn);
  const [editing, setEditing] = useState<string | null>(null);
  const [picking, setPicking] = useState<string | null>(null);
  const end = index >= lines.length;
  const line = lines[index];
  const next = lines[index + 1];

  const go = (to: number) => {
    setEditing(null);
    setIndex(Math.max(0, Math.min(lines.length, to)));
  };

  const markLine = (key: string, on: boolean) => {
    if (!canTick) return;
    const changes: ReelChanges = { linesDone: toggleLine(reel.linesDone, key, on) };
    if (on && reel.status === "todo") changes.status = "shooting";
    onUpdate(changes);
  };

  // Keyboard on a laptop or a Bluetooth remote: space or → for next, ← for back, Esc to close.
  const keys = useRef({ index, go, onClose, editing, mode, picking });
  keys.current = { index, go, onClose, editing, mode, picking };
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const k = keys.current;
      if (k.editing || k.picking) return;
      if (e.key === "Escape") return k.onClose();
      if (k.mode !== "read") return;
      if (e.key === " " || e.key === "ArrowRight" || e.key === "PageDown") {
        e.preventDefault();
        k.go(k.index + 1);
      } else if (e.key === "ArrowLeft" || e.key === "PageUp") {
        e.preventDefault();
        k.go(k.index - 1);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const label = (l: ReaderLine) => lineLabel(l, numbers.get(l.key) ?? 0);

  return (
    <div className="reader" role="dialog" aria-modal="true" aria-label={reel.title}>
      <header className="reader-bar">
        <div className="reader-title">
          <strong dir="auto">{reel.title}</strong>
          <span className="small">
            {lines.length
              ? `${Math.min(index + 1, lines.length)} / ${lines.length} · ~${readSeconds(lines)} s`
              : ""}
          </span>
        </div>
        <div className="reader-tools">
          {(
            [
              ["read", t("Line by line", "Ligne par ligne")],
              ["plan", t("Shot plan", "Plans")],
              ["prompt", t("Prompter", "Prompteur")],
            ] as const
          ).map(([id, name]) => (
            <button
              key={id}
              type="button"
              className="reader-chip"
              aria-pressed={mode === id}
              onClick={() => setMode(id)}
            >
              {name}
            </button>
          ))}
          <button type="button" className="reader-chip" onClick={onClose}>
            {t("Close", "Fermer")}
          </button>
        </div>
      </header>

      {lines.length === 0 ? (
        <div className="reader-stage">
          <p className="reader-words small-words">
            {reel.shared
              ? t("This script has no lines yet.", "Ce script n'a pas encore de texte.")
              : t(
                  "Gecko hasn't sent this script to you yet.",
                  "Gecko ne vous a pas encore envoyé ce script.",
                )}
          </p>
        </div>
      ) : mode === "prompt" ? (
        <Prompter
          lines={lines}
          label={label}
          canEdit={canTick}
          onEdit={(line, nextLine) =>
            onUpdate({ lineChanges: editLine(reel.lineChanges, line, nextLine) })
          }
        />
      ) : mode === "plan" ? (
        <div className="reader-plan">
          <ShotPlan
            reel={reel}
            canPick={canTick}
            onChange={(lineShots) => onUpdate({ lineShots })}
            onEditLine={(line, nextLine) =>
              onUpdate({ lineChanges: editLine(reel.lineChanges, line, nextLine) })
            }
          />
        </div>
      ) : end ? (
        <div className="reader-stage">
          <p className="reader-words small-words">{t("All lines read.", "Tout est lu.")}</p>
          <div className="reader-end">
            {canTick && reel.status !== "done" && (
              <Button onClick={() => onUpdate({ status: "done" })}>
                {t("Mark the reel done", "Marquer la vidéo faite")}
              </Button>
            )}
            {hasNext && (
              <Button variant="secondary" onClick={onNextReel}>
                {t("Next reel", "Vidéo suivante")}
              </Button>
            )}
            <Button variant="secondary" onClick={() => go(0)}>
              {t("From the top", "Depuis le début")}
            </Button>
          </div>
        </div>
      ) : (
        line && (
          <>
            <button
              type="button"
              className="reader-stage reader-tap"
              onClick={() => go(index + 1)}
              aria-label={t("Next line", "Ligne suivante")}
            >
              <span className={`reader-label kind-${line.kind}`}>
                {label(line)}
                {line.chosen && <span className="reader-chosen">{t("chosen", "choisie")}</span>}
                {reel.linesDone.includes(line.key) && (
                  <span className="reader-got">{t("got it", "dans la boîte")}</span>
                )}
                {(line.written || line.seeWritten) && (
                  <span className="reader-changed">
                    {t("changed on set", "changé sur le plateau")}
                  </span>
                )}
              </span>
              {(line.see || (reel.lineShots[line.key]?.length ?? 0) > 0) && (
                <span className="rd-see">
                  <span className="rd-k k-see">{t("We see", "On voit")}</span>
                  {line.see && (
                    <span className="rd-see-text" dir="auto">
                      {line.see}
                    </span>
                  )}
                  {(reel.lineShots[line.key]?.length ?? 0) > 0 && (
                    <span className="reader-shots">
                      <ShotStrip ids={reel.lineShots[line.key] ?? []} size={44} />
                    </span>
                  )}
                </span>
              )}
              <span className="rd-say">
                <span className="rd-k k-say">
                  {line.words ? t("They say", "Ils disent") : t("No words", "Sans paroles")}
                </span>
                <span className={`reader-words${wordSize(line.words)}`} dir="auto">
                  {line.words || "…"}
                </span>
                {line.onScreen && (
                  <span className="reader-onscreen" dir="auto">
                    <span className="rd-k">{t("On screen", "À l'écran")}</span> {line.onScreen}
                  </span>
                )}
              </span>
              {next && (
                <span className="reader-next" dir="auto">
                  <span className="small">
                    {t("Next", "Ensuite")} · {label(next)}
                  </span>{" "}
                  {next.words || next.see}
                </span>
              )}
            </button>

            {picking === line.key && (
              <ShotPicker
                title={`${reel.title} · ${label(line)}`}
                context={[line.see, line.words].filter(Boolean).join(" · ")}
                picked={reel.lineShots[line.key] ?? []}
                onChange={(ids) => {
                  const next = { ...reel.lineShots };
                  if (ids.length) next[line.key] = ids;
                  else delete next[line.key];
                  onUpdate({ lineShots: next });
                }}
                onClose={() => setPicking(null)}
              />
            )}
            {editing === line.key ? (
              <div className="reader-edit-wrap">
                <LineEdit
                  dark
                  line={line}
                  onCancel={() => setEditing(null)}
                  onSave={(nextLine) => {
                    onUpdate({ lineChanges: editLine(reel.lineChanges, line, nextLine) });
                    setEditing(null);
                  }}
                />
              </div>
            ) : (
              <footer className="reader-controls">
                <button
                  type="button"
                  className="reader-btn"
                  onClick={() => go(index - 1)}
                  disabled={index === 0}
                >
                  <GoArrow back /> {t("Back", "Retour")}
                </button>
                {canTick && (
                  <button type="button" className="reader-btn" onClick={() => setPicking(line.key)}>
                    {reel.lineShots[line.key]?.length
                      ? t(
                          `Shots (${reel.lineShots[line.key]!.length})`,
                          `Plans (${reel.lineShots[line.key]!.length})`,
                        )
                      : t("Shots", "Plans")}
                  </button>
                )}
                {canTick && (
                  <button type="button" className="reader-btn" onClick={() => setEditing(line.key)}>
                    {t("Edit line", "Modifier")}
                  </button>
                )}
                {canTick && (
                  <button
                    type="button"
                    className="reader-btn"
                    onClick={() => markLine(line.key, false)}
                  >
                    {t("Again", "Encore")}
                  </button>
                )}
                <button
                  type="button"
                  className="reader-btn reader-btn-main"
                  onClick={() => {
                    markLine(line.key, true);
                    go(index + 1);
                  }}
                >
                  {canTick ? t("Got it →", "Dans la boîte →") : t("Next →", "Suivant →")}
                </button>
              </footer>
            )}
          </>
        )
      )}
    </div>
  );
}

/** Every line scrolling up at a steady pace, for talent reading for themselves. */
function Prompter({
  lines,
  label,
  canEdit,
  onEdit,
}: {
  lines: ReaderLine[];
  label: (l: ReaderLine) => string;
  canEdit: boolean;
  onEdit: (line: ReaderLine, next: { words: string; see: string }) => void;
}) {
  const box = useRef<HTMLDivElement>(null);
  const [editing, setEditing] = useState<string | null>(null);
  const [playing, setPlaying] = useState(false);
  const [speed, setSpeed] = useState<(typeof SPEEDS)[number]["id"]>("normal");

  useEffect(() => {
    if (!playing) return;
    const px = SPEEDS.find((s) => s.id === speed)?.px ?? 38;
    let last = performance.now();
    let frame = 0;
    const step = (now: number) => {
      const el = box.current;
      if (el) {
        el.scrollTop += (px * (now - last)) / 1000;
        if (el.scrollTop + el.clientHeight >= el.scrollHeight - 1) setPlaying(false);
      }
      last = now;
      frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [playing, speed]);

  return (
    <>
      <div className="prompter" ref={box}>
        <div className="prompter-pad" />
        {lines.map((l) =>
          editing === l.key ? (
            <LineEdit
              key={l.key}
              dark
              line={l}
              onCancel={() => setEditing(null)}
              onSave={(next) => {
                onEdit(l, next);
                setEditing(null);
              }}
            />
          ) : (
            <div key={l.key} className="prompter-line">
              <span className="prompter-top">
                <span className={`reader-label kind-${l.kind}`}>{label(l)}</span>
                {canEdit && (
                  <button
                    type="button"
                    className="reader-chip prompter-edit"
                    onClick={() => {
                      setPlaying(false);
                      setEditing(l.key);
                    }}
                  >
                    {t("Edit", "Modifier")}
                  </button>
                )}
              </span>
              {l.see && (
                <span className="prompter-see" dir="auto">
                  {l.see}
                </span>
              )}
              {l.words && (
                <span className="prompter-say" dir="auto">
                  {l.words}
                </span>
              )}
            </div>
          ),
        )}
        <div className="prompter-pad" />
      </div>
      <footer className="reader-controls">
        <button
          type="button"
          className="reader-btn"
          onClick={() => {
            if (box.current) box.current.scrollTop = 0;
          }}
        >
          {t("Top", "Début")}
        </button>
        {SPEEDS.map((s) => (
          <button
            key={s.id}
            type="button"
            className="reader-btn"
            aria-pressed={speed === s.id}
            onClick={() => setSpeed(s.id)}
          >
            {s.label()}
          </button>
        ))}
        <button
          type="button"
          className="reader-btn reader-btn-main"
          onClick={() => setPlaying(!playing)}
        >
          {playing ? t("Pause", "Pause") : t("Play", "Lecture")}
        </button>
      </footer>
    </>
  );
}
