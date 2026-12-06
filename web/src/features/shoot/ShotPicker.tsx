import { useMemo, useState } from "react";
import { Button } from "@/components/Button";
import { Sheet } from "@/components/Sheet";
import { t } from "@/lib/i18n";
import { lineLabel, readerLines, type ReaderLine, type ShootReel } from "./model";
import { LineEdit } from "./LineEdit";
import { FAMILIES, SHOTS, ShotDrawing, ShotStrip, toggleShot, type ShotFamily } from "./shots";

/** The library in a side sheet: tap shots to pick them for one line, in the order they get shot. */
export function ShotPicker({
  title,
  context,
  picked,
  onChange,
  onClose,
}: {
  title: string;
  /** What the line says and shows, so the picker is read with the script in mind. */
  context?: string;
  picked: readonly string[];
  onChange: (ids: string[]) => void;
  onClose: () => void;
}) {
  const [family, setFamily] = useState<ShotFamily | "all">("all");
  const shown = family === "all" ? SHOTS : SHOTS.filter((s) => s.family === family);
  return (
    <Sheet
      title={title}
      sub={t(
        "Tap shots in the order you'll shoot them. Six at most.",
        "Touchez les plans dans l'ordre du tournage. Six au plus.",
      )}
      onClose={onClose}
      wide
    >
      {context && (
        <p className="shot-context" dir="auto">
          {context}
        </p>
      )}
      <div
        className="seg-row shot-families"
        role="group"
        aria-label={t("Kind of shot", "Type de plan")}
      >
        <button type="button" aria-pressed={family === "all"} onClick={() => setFamily("all")}>
          {t("All", "Tous")}
        </button>
        {FAMILIES.map((f) => (
          <button
            key={f.id}
            type="button"
            aria-pressed={family === f.id}
            onClick={() => setFamily(f.id)}
          >
            {f.name()}
          </button>
        ))}
      </div>
      <ul className="shot-grid">
        {shown.map((shot) => {
          const at = picked.indexOf(shot.id);
          return (
            <li key={shot.id}>
              <button
                type="button"
                className="shot-card"
                aria-pressed={at >= 0}
                onClick={() => onChange(toggleShot(picked, shot.id))}
              >
                <ShotDrawing id={shot.id} size={72} />
                <span className="shot-card-text">
                  <strong>{shot.name()}</strong>
                  <span>{shot.tip()}</span>
                </span>
                {at >= 0 && <span className="shot-order">{at + 1}</span>}
              </button>
            </li>
          );
        })}
      </ul>
      <div className="actions">
        <Button onClick={onClose}>{t("Done", "Terminé")}</Button>
      </div>
    </Sheet>
  );
}

/** "Line 3" numbers among body lines only. */
function useLabels(lines: readonly ReaderLine[]) {
  return useMemo(() => {
    const numbers = new Map<string, number>();
    let n = 0;
    for (const l of lines) if (l.kind === "beat") numbers.set(l.key, ++n);
    return (l: ReaderLine) => lineLabel(l, numbers.get(l.key) ?? 0);
  }, [lines]);
}

/**
 * The shot plan of one reel: every line with what we see, what we hear and the shots picked for it,
 * like a storyboard. Picking needs the right to tick the day.
 */
export function ShotPlan({
  reel,
  canPick,
  onChange,
  onEditLine,
}: {
  reel: ShootReel;
  canPick: boolean;
  onChange: (lineShots: Record<string, string[]>) => void;
  /** Change what we see and what is said on a line, on set. */
  onEditLine?: (line: ReaderLine, next: { words: string; see: string }) => void;
}) {
  const [editing, setEditing] = useState<string | null>(null);
  const lines = useMemo(() => readerLines(reel), [reel]);
  const label = useLabels(lines);
  const [picking, setPicking] = useState<ReaderLine | null>(null);
  const shotsOf = (key: string) => reel.lineShots[key] ?? [];
  const setShots = (key: string, ids: string[]) => {
    const next = { ...reel.lineShots };
    if (ids.length) next[key] = ids;
    else delete next[key];
    onChange(next);
  };
  const total = Object.values(reel.lineShots).reduce((n, ids) => n + ids.length, 0);

  if (lines.length === 0)
    return (
      <p className="empty-state">
        {t("This script has no lines yet.", "Ce script n'a pas encore de texte.")}
      </p>
    );

  return (
    <div className="shot-plan">
      <p className="small">
        {total
          ? t(`${total} shots planned for this reel.`, `${total} plans prévus pour cette vidéo.`)
          : t(
              "No shots picked yet. Pick them line by line, before the day or on set.",
              "Aucun plan choisi. Choisissez-les ligne par ligne, avant ou sur le plateau.",
            )}
      </p>
      <ol className="shot-plan-list">
        {lines.map((line) => {
          const ids = shotsOf(line.key);
          return (
            <li key={line.key} className={`shot-plan-line kind-${line.kind}`}>
              <div className="shot-plan-text">
                <span className={`reader-label kind-${line.kind}`}>{label(line)}</span>
                {editing === line.key && onEditLine ? (
                  <LineEdit
                    line={line}
                    onCancel={() => setEditing(null)}
                    onSave={(next) => {
                      onEditLine(line, next);
                      setEditing(null);
                    }}
                  />
                ) : (
                  <>
                    {line.see && (
                      <p className="shot-plan-see" dir="auto">
                        <span className="rd-k k-see">{t("We see", "On voit")}</span>
                        {line.see}
                      </p>
                    )}
                    {line.words && (
                      <p className="shot-plan-words" dir="auto">
                        <span className="rd-k k-say">{t("They say", "Ils disent")}</span>
                        {line.words}
                      </p>
                    )}
                    {onEditLine && canPick && (
                      <button
                        type="button"
                        className="shot-plan-edit"
                        onClick={() => setEditing(line.key)}
                      >
                        {t("Edit line", "Modifier")}
                      </button>
                    )}
                  </>
                )}
              </div>
              <div className="shot-plan-shots">
                {ids.length > 0 ? (
                  <ShotStrip ids={ids} size={46} />
                ) : (
                  <span className="small">{t("No shot yet", "Pas encore de plan")}</span>
                )}
                {canPick && (
                  <Button
                    variant="secondary"
                    className="btn-small"
                    onClick={() => setPicking(line)}
                  >
                    {ids.length
                      ? t("Change shots", "Changer")
                      : t("Pick shots", "Choisir les plans")}
                  </Button>
                )}
              </div>
            </li>
          );
        })}
      </ol>
      {picking && (
        <ShotPicker
          title={`${reel.title} · ${label(picking)}`}
          context={[picking.see, picking.words].filter(Boolean).join(" · ")}
          picked={shotsOf(picking.key)}
          onChange={(ids) => setShots(picking.key, ids)}
          onClose={() => setPicking(null)}
        />
      )}
    </div>
  );
}
