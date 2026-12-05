import { useEffect, useMemo, useState, type FormEvent, type ReactNode } from "react";
import { Button } from "@/components/Button";
import { BulkBar, PickBox, useSelection } from "@/components/Selection";
import { t } from "@/lib/i18n";
import {
  BLOCK_KINDS,
  blockKindName,
  draftSchedule,
  ESSENTIAL_KEYS,
  essentialName,
  hhmm,
  ledgerTotals,
  mapHref,
  methodName,
  money,
  newId,
  nextReel,
  PAY_METHODS,
  sortSchedule,
  whereNow,
  type BlockKind,
  type Essentials,
  type LedgerItem,
  type ScheduleBlock,
  type ShootDay,
  type ShootReel,
} from "./model";
import { ShotDrawing, ShotStrip } from "./shots";
import { ShotPicker } from "./ShotPicker";
import { brollLibrary, BROLL_GROUPS, groupBroll } from "./broll";
import type { BrollItem } from "./model";

// ---------- the tabs of a day ----------

export type DayTab =
  | "now"
  | "plan"
  | "sets"
  | "reels"
  | "products"
  | "broll"
  | "people"
  | "place"
  | "money"
  | "log"
  | `brief:${string}`;

export function DayTabs({
  tab,
  onTab,
  tabs,
}: {
  tab: DayTab;
  onTab: (tab: DayTab) => void;
  tabs: { id: DayTab; label: string; badge?: string | number }[];
}) {
  return (
    <div className="wtabs day-tabs">
      <div
        className="wtabs-row"
        role="tablist"
        aria-label={t("Sections of the day", "Parties de la journée")}
      >
        {tabs.map((x) => (
          <button
            key={x.id}
            type="button"
            role="tab"
            className="wtab"
            aria-selected={tab === x.id}
            onClick={() => onTab(x.id)}
          >
            {x.label}
            {x.badge !== undefined && x.badge !== "" && x.badge !== 0 && (
              <span className="wtab-badge">{x.badge}</span>
            )}
          </button>
        ))}
      </div>
    </div>
  );
}

/** The time of day, HH:MM, ticking every 20 seconds. */
export function useClock(): string {
  const read = () => {
    const d = new Date();
    return `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
  };
  const [now, setNow] = useState(read);
  useEffect(() => {
    const id = window.setInterval(() => setNow(read()), 20_000);
    return () => window.clearInterval(id);
  }, []);
  return now;
}

/** The reels of a block, leaving out one whose name is already the block's title. */
const reelNames = (day: ShootDay, ids: readonly string[], title = "") =>
  ids
    .map((id) => day.reels.find((r) => r.id === id)?.title)
    .filter((name): name is string => Boolean(name) && name !== title.trim())
    .join(" · ");

// ---------- now ----------

/** What's happening, what's next and what's late, at a glance. The first tab on the day. */
export function NowPanel({
  day,
  team,
  canPlan,
  onRead,
  onShots,
  onBlockDone,
  onLog,
  onTab,
}: {
  day: ShootDay;
  team: boolean;
  /** May tick blocks of the plan done. */
  canPlan: boolean;
  onRead: (reelId: string) => void;
  onShots: (reelId: string) => void;
  onBlockDone: (blockId: string) => void;
  /** One-tap log entries; left out where the reader can't log (crew links). */
  onLog?: (body: string) => void;
  onTab: (tab: DayTab) => void;
}) {
  const clock = useClock();
  const plan = useMemo(() => sortSchedule(day.schedule), [day.schedule]);
  const where = whereNow(plan, clock);
  const block = where.current;
  const after = block ? plan.slice(plan.indexOf(block) + 1, plan.indexOf(block) + 4) : [];
  const blockReels = block ? day.reels.filter((r) => block.reelIds.includes(r.id)) : [];
  const next: ShootReel | null = blockReels.find((r) => r.status !== "done") ?? nextReel(day.reels);
  const totals = day.ledger ? ledgerTotals(day.ledger) : null;
  const shots = next ? Object.values(next.lineShots).flat() : [];

  return (
    <div className="day-now">
      <section className="now-clock">
        <strong className="now-time">{clock}</strong>
        {plan.length > 0 ? (
          where.late > 0 ? (
            <span className="now-late">
              {t(`${where.late} min behind the plan`, `${where.late} min de retard sur le plan`)}
            </span>
          ) : (
            <span className="now-ontime">{t("On time", "À l'heure")}</span>
          )
        ) : (
          <span className="small">
            {t("No plan yet.", "Pas encore de plan.")}{" "}
            <Button variant="link" onClick={() => onTab("plan")}>
              {t("Make the plan", "Faire le plan")}
            </Button>
          </span>
        )}
      </section>

      {block && (
        <section className={`now-block kind-${block.kind}`}>
          <p className="small">
            {block.time}
            {block.end && `–${block.end}`} · {blockKindName(block.kind)}
          </p>
          <h3 dir="auto">{block.title || blockKindName(block.kind)}</h3>
          {reelNames(day, block.reelIds, block.title) && (
            <p className="small" dir="auto">
              {reelNames(day, block.reelIds, block.title)}
            </p>
          )}
          {block.note && (
            <p className="now-note" dir="auto">
              {block.note}
            </p>
          )}
          {canPlan && (
            <Button className="btn-small" onClick={() => onBlockDone(block.id)}>
              {t("Done, next block", "Fait, bloc suivant")}
            </Button>
          )}
        </section>
      )}

      {next && day.state !== "wrapped" && (
        <section className="now-reel">
          <p className="small">
            {next.status === "shooting"
              ? t("Shooting now", "En cours")
              : t("Next reel", "Vidéo suivante")}
          </p>
          <h3 dir="auto">{next.title}</h3>
          <p className="small" dir="auto">
            {[next.talent.join(", "), next.set].filter(Boolean).join(" · ")}
          </p>
          {shots.length > 0 && <ShotStrip ids={[...new Set(shots)].slice(0, 6)} size={38} />}
          <div className="action-pair">
            <Button onClick={() => onRead(next.id)}>{t("Read the lines", "Lire le texte")}</Button>
            <Button variant="secondary" onClick={() => onShots(next.id)}>
              {t("Shot plan", "Plans")}
            </Button>
          </div>
        </section>
      )}

      {after.length > 0 && (
        <section className="now-after">
          <h3>{t("After that", "Ensuite")}</h3>
          <ol>
            {after.map((b) => (
              <li key={b.id}>
                <span className="now-after-time">{b.time}</span>
                <span dir="auto">{b.title || blockKindName(b.kind)}</span>
              </li>
            ))}
          </ol>
        </section>
      )}

      {onLog && (
        <section className="now-quick">
          <h3>{t("One-tap log", "Journal en un geste")}</h3>
          <div className="now-quick-row">
            {[
              t("Crew arrived", "Équipe arrivée"),
              t("Talents all here", "Talents tous là"),
              t("Lunch started", "Déjeuner commencé"),
              t("Back from lunch", "Retour du déjeuner"),
              t("Card backed up", "Carte sauvegardée"),
              t("Talents left", "Talents partis"),
              t("Place handed back", "Lieu rendu"),
            ].map((body) => (
              <button key={body} type="button" className="chip-toggle" onClick={() => onLog(body)}>
                {body}
              </button>
            ))}
          </div>
        </section>
      )}

      {(day.essentials.keys || day.essentials.food || day.essentials.contact) && (
        <section className="now-essentials">
          {(["keys", "food", "contact"] as const)
            .filter((k) => day.essentials[k])
            .map((k) => (
              <p key={k}>
                <strong>{essentialName(k)}</strong> <span dir="auto">{day.essentials[k]}</span>
              </p>
            ))}
          <Button variant="link" onClick={() => onTab("place")}>
            {t("All the essentials", "Tout l'essentiel")}
          </Button>
        </section>
      )}

      {team && totals && totals.costs > 0 && (
        <section className="now-money">
          <p>
            <strong>{money(totals.left)}</strong>{" "}
            <span className="small">
              {t(`left to pay of ${money(totals.costs)}`, `à payer sur ${money(totals.costs)}`)}
            </span>
          </p>
          <Button variant="link" onClick={() => onTab("money")}>
            {t("Money", "Argent")}
          </Button>
        </section>
      )}
    </div>
  );
}

// ---------- the plan ----------

const blankBlock = (time: string): ScheduleBlock => ({
  id: newId("b"),
  time,
  end: "",
  title: "",
  kind: "scene",
  reelIds: [],
  note: "",
  done: false,
});

const shift = (time: string, by: number) => {
  const m = /^(\d{2}):(\d{2})$/.exec(time);
  return m ? hhmm(Number(m[1]) * 60 + Number(m[2]) + by) : time;
};

/** The day hour by hour. The team edits it; everyone else reads it. */
export function PlanPanel({
  day,
  canEdit,
  onSave,
}: {
  day: ShootDay;
  canEdit: boolean;
  onSave: (schedule: ScheduleBlock[]) => void;
}) {
  const plan = useMemo(() => sortSchedule(day.schedule), [day.schedule]);
  const [editing, setEditing] = useState<string | null>(null);
  const [drafting, setDrafting] = useState(false);
  const selection = useSelection(plan.map((b) => b.id));
  const clock = useClock();
  const nowId = whereNow(plan, clock).now?.id;

  const save = (blocks: ScheduleBlock[]) => onSave(sortSchedule(blocks));
  const update = (id: string, change: Partial<ScheduleBlock>) =>
    save(plan.map((b) => (b.id === id ? { ...b, ...change } : b)));
  const last = plan.at(-1);
  const addAt = last ? last.end || shift(last.time, 30) : (day.callTime ?? "08:00");

  return (
    <div className="day-plan">
      {canEdit && (
        <div className="day-plan-tools">
          <Button
            className="btn-small"
            onClick={() => {
              const b = blankBlock(addAt);
              save([...plan, b]);
              setEditing(b.id);
            }}
          >
            {t("Add a block", "Ajouter un bloc")}
          </Button>
          <Button variant="secondary" className="btn-small" onClick={() => setDrafting(!drafting)}>
            {t("Draft from the reels", "Préparer depuis les vidéos")}
          </Button>
        </div>
      )}
      {drafting && (
        <DraftForm
          day={day}
          replacing={plan.length}
          onCancel={() => setDrafting(false)}
          onDraft={(blocks) => {
            save(blocks);
            setDrafting(false);
          }}
        />
      )}
      {canEdit && (
        <BulkBar
          selection={selection}
          total={plan.length}
          noun={[t("block", "bloc"), t("blocks", "blocs")]}
          actions={[
            {
              label: t("Mark done", "Marquer fait"),
              run: (ids) => save(plan.map((b) => (ids.includes(b.id) ? { ...b, done: true } : b))),
            },
            {
              label: t("Push 15 min later", "Décaler de 15 min"),
              run: (ids) =>
                save(
                  plan.map((b) =>
                    ids.includes(b.id)
                      ? { ...b, time: shift(b.time, 15), end: shift(b.end, 15) }
                      : b,
                  ),
                ),
            },
            {
              label: t("15 min earlier", "15 min plus tôt"),
              run: (ids) =>
                save(
                  plan.map((b) =>
                    ids.includes(b.id)
                      ? { ...b, time: shift(b.time, -15), end: shift(b.end, -15) }
                      : b,
                  ),
                ),
            },
            {
              label: t("Remove", "Retirer"),
              confirm: t("Remove these blocks from the plan?", "Retirer ces blocs du plan ?"),
              run: (ids) => save(plan.filter((b) => !ids.includes(b.id))),
            },
          ]}
        />
      )}
      {plan.length === 0 && !drafting && (
        <p className="empty-state">
          {canEdit
            ? t(
                "No plan yet. Draft it from the reels, then move blocks to fit the day.",
                "Pas encore de plan. Préparez-le depuis les vidéos, puis ajustez.",
              )
            : t(
                "The plan of the day isn't set yet.",
                "Le plan de la journée n'est pas encore fait.",
              )}
        </p>
      )}
      <ol className="plan-list">
        {plan.map((b) =>
          editing === b.id ? (
            <li key={b.id} className="plan-row is-editing">
              <BlockForm
                block={b}
                reels={day.reels}
                onCancel={() => setEditing(null)}
                onSave={(next) => {
                  update(b.id, next);
                  setEditing(null);
                }}
              />
            </li>
          ) : (
            <li
              key={b.id}
              className={`plan-row kind-${b.kind}${b.done ? " is-done" : ""}${b.id === nowId ? " is-now" : ""}`}
            >
              {canEdit && (
                <PickBox
                  on={selection.has(b.id)}
                  onChange={(on) => selection.toggle(b.id, on)}
                  label={b.title}
                />
              )}
              <span className="plan-time">
                <strong>{b.time || "--:--"}</strong>
                {b.end && <span className="small">{b.end}</span>}
              </span>
              <span className="plan-what">
                <span className={`plan-kind kind-${b.kind}`}>{blockKindName(b.kind)}</span>
                <strong dir="auto">{b.title || blockKindName(b.kind)}</strong>
                {reelNames(day, b.reelIds, b.title) && (
                  <span className="small" dir="auto">
                    {reelNames(day, b.reelIds, b.title)}
                  </span>
                )}
                {b.note && (
                  <span className="small" dir="auto">
                    {b.note}
                  </span>
                )}
              </span>
              {canEdit && (
                <span className="plan-acts">
                  <button
                    type="button"
                    className="plan-done"
                    aria-pressed={b.done}
                    onClick={() => update(b.id, { done: !b.done })}
                  >
                    {b.done ? t("Done", "Fait") : t("Mark done", "Fait ?")}
                  </button>
                  <Button variant="link" onClick={() => setEditing(b.id)}>
                    {t("Edit", "Modifier")}
                  </Button>
                </span>
              )}
            </li>
          ),
        )}
      </ol>
    </div>
  );
}

function DraftForm({
  day,
  replacing,
  onDraft,
  onCancel,
}: {
  day: ShootDay;
  replacing: number;
  onDraft: (blocks: ScheduleBlock[]) => void;
  onCancel: () => void;
}) {
  const [perReel, setPerReel] = useState(45);
  const [lunchAt, setLunchAt] = useState("13:00");
  const [lunchFor, setLunchFor] = useState(30);
  const [setup, setSetup] = useState(40);
  return (
    <form
      className="day-form"
      onSubmit={(e) => {
        e.preventDefault();
        onDraft(draftSchedule(day, { perReel, lunchAt, lunchFor, setup }));
      }}
    >
      <p className="small">
        {t(
          `Starts at the call time${day.callTime ? ` (${day.callTime})` : ""}, the reels in their order.`,
          `Commence à l'heure de convocation${day.callTime ? ` (${day.callTime})` : ""}, les vidéos dans l'ordre.`,
        )}
        {replacing > 0 &&
          ` ${t(`It replaces the ${replacing} blocks there now.`, `Il remplace les ${replacing} blocs actuels.`)}`}
      </p>
      <div className="day-form-row">
        <label className="field">
          <span>{t("Set-up, minutes", "Installation, minutes")}</span>
          <input
            type="number"
            min={0}
            max={240}
            value={setup}
            onChange={(e) => setSetup(Number(e.target.value))}
          />
        </label>
        <label className="field">
          <span>{t("Minutes per reel", "Minutes par vidéo")}</span>
          <input
            type="number"
            min={5}
            max={240}
            value={perReel}
            onChange={(e) => setPerReel(Number(e.target.value))}
          />
        </label>
        <label className="field">
          <span>{t("Lunch at", "Déjeuner à")}</span>
          <input type="time" value={lunchAt} onChange={(e) => setLunchAt(e.target.value)} />
        </label>
        <label className="field">
          <span>{t("Lunch, minutes", "Déjeuner, minutes")}</span>
          <input
            type="number"
            min={0}
            max={120}
            value={lunchFor}
            onChange={(e) => setLunchFor(Number(e.target.value))}
          />
        </label>
      </div>
      <div className="actions">
        <Button variant="secondary" onClick={onCancel}>
          {t("Cancel", "Annuler")}
        </Button>
        <Button type="submit">{t("Draft the plan", "Préparer le plan")}</Button>
      </div>
    </form>
  );
}

function BlockForm({
  block,
  reels,
  onSave,
  onCancel,
}: {
  block: ScheduleBlock;
  reels: readonly ShootReel[];
  onSave: (block: ScheduleBlock) => void;
  onCancel: () => void;
}) {
  const [b, setB] = useState(block);
  const set = (change: Partial<ScheduleBlock>) => setB((old) => ({ ...old, ...change }));
  return (
    <form
      className="day-form"
      onSubmit={(e: FormEvent) => {
        e.preventDefault();
        onSave({ ...b, title: b.title.trim().slice(0, 120), note: b.note.trim().slice(0, 400) });
      }}
    >
      <div className="day-form-row">
        <label className="field">
          <span>{t("From", "De")}</span>
          <input type="time" value={b.time} onChange={(e) => set({ time: e.target.value })} />
        </label>
        <label className="field">
          <span>{t("To", "À")}</span>
          <input type="time" value={b.end} onChange={(e) => set({ end: e.target.value })} />
        </label>
        <label className="field">
          <span>{t("Kind", "Type")}</span>
          <select value={b.kind} onChange={(e) => set({ kind: e.target.value as BlockKind })}>
            {BLOCK_KINDS.map((k) => (
              <option key={k} value={k}>
                {blockKindName(k)}
              </option>
            ))}
          </select>
        </label>
      </div>
      <label className="field">
        <span>{t("What", "Quoi")}</span>
        <input
          value={b.title}
          maxLength={120}
          placeholder={t("Living room: the couple skits", "Salon : les sketchs du couple")}
          onChange={(e) => set({ title: e.target.value })}
          dir="auto"
          autoFocus
        />
      </label>
      {reels.length > 0 && (
        <fieldset className="plan-reels">
          <legend className="small">{t("Reels in this block", "Vidéos de ce bloc")}</legend>
          {reels.map((r) => (
            <button
              key={r.id}
              type="button"
              className="chip-toggle"
              aria-pressed={b.reelIds.includes(r.id)}
              onClick={() =>
                set({
                  reelIds: b.reelIds.includes(r.id)
                    ? b.reelIds.filter((x) => x !== r.id)
                    : [...b.reelIds, r.id].slice(0, 20),
                })
              }
            >
              {r.title}
            </button>
          ))}
        </fieldset>
      )}
      <label className="field">
        <span>{t("Note: who, where, what to prepare", "Note : qui, où, quoi préparer")}</span>
        <input
          value={b.note}
          maxLength={400}
          onChange={(e) => set({ note: e.target.value })}
          dir="auto"
        />
      </label>
      <div className="actions">
        <Button variant="secondary" onClick={onCancel}>
          {t("Cancel", "Annuler")}
        </Button>
        <Button type="submit">{t("Save the block", "Enregistrer")}</Button>
      </div>
    </form>
  );
}

// ---------- the place and the essentials ----------

const ESSENTIAL_HINTS: Record<(typeof ESSENTIAL_KEYS)[number], () => string> = {
  keys: () =>
    t(
      "Who opens, at what time, the floor and the door code.",
      "Qui ouvre, à quelle heure, l'étage et le code.",
    ),
  parking: () =>
    t(
      "Where to park, how far to walk with the gear.",
      "Où se garer, la distance avec le matériel.",
    ),
  food: () =>
    t(
      "Coffee, water, lunch time and who orders.",
      "Café, eau, l'heure du déjeuner et qui commande.",
    ),
  wardrobe: () =>
    t(
      "What talents bring: plain, no logos, no stripes.",
      "Ce que les talents apportent : uni, sans logo, sans rayures.",
    ),
  rules: () =>
    t("Noise, smoking, shoes, rooms we don't use.", "Bruit, tabac, chaussures, pièces interdites."),
  power: () =>
    t(
      "Sockets per room, the fuse box, daylight hours.",
      "Prises par pièce, le disjoncteur, la lumière du jour.",
    ),
  wifi: () => t("Network and password.", "Réseau et mot de passe."),
  contact: () =>
    t(
      "The host, the producer, an emergency number.",
      "L'hôte, le producteur, un numéro d'urgence.",
    ),
};

export function PlacePanel({
  day,
  canEdit,
  onSave,
}: {
  day: ShootDay;
  canEdit: boolean;
  onSave: (essentials: Essentials) => void;
}) {
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState<Essentials>(day.essentials);
  const map = mapHref(day);
  const filled = ESSENTIAL_KEYS.filter((k) => day.essentials[k]);

  return (
    <div className="day-place">
      <section className="place-card">
        <h3 dir="auto">{day.place || t("The place", "Le lieu")}</h3>
        {day.address && (
          <p dir="auto" className="small">
            {day.address}
          </p>
        )}
        <p className="action-pair">
          {map && (
            <a
              className="btn btn-primary btn-small"
              href={map}
              target="_blank"
              rel="noreferrer noopener"
            >
              {t("Open the map", "Ouvrir le plan")}
            </a>
          )}
          {day.callTime && (
            <span className="small">
              {t("Call", "Convocation")} <strong>{day.callTime}</strong>
              {day.wrapTime && (
                <>
                  {" "}
                  · {t("Wrap", "Fin")} <strong>{day.wrapTime}</strong>
                </>
              )}
            </span>
          )}
        </p>
      </section>

      {editing ? (
        <form
          className="day-form"
          onSubmit={(e) => {
            e.preventDefault();
            const clean: Essentials = {};
            for (const k of ESSENTIAL_KEYS) {
              const v = draft[k]?.trim();
              if (v) clean[k] = v.slice(0, 400);
            }
            onSave(clean);
            setEditing(false);
          }}
        >
          {ESSENTIAL_KEYS.map((k) => (
            <label key={k} className="field">
              <span>{essentialName(k)}</span>
              <textarea
                rows={2}
                maxLength={400}
                value={draft[k] ?? ""}
                placeholder={ESSENTIAL_HINTS[k]()}
                onChange={(e) => setDraft({ ...draft, [k]: e.target.value })}
                dir="auto"
              />
            </label>
          ))}
          <div className="actions">
            <Button variant="secondary" onClick={() => setEditing(false)}>
              {t("Cancel", "Annuler")}
            </Button>
            <Button type="submit">{t("Save", "Enregistrer")}</Button>
          </div>
        </form>
      ) : (
        <>
          {filled.length === 0 ? (
            <p className="empty-state">
              {canEdit
                ? t(
                    "Add the keys, parking, food and house rules so nobody has to call you on the day.",
                    "Ajoutez clés, parking, repas et règles pour que personne n'ait à vous appeler.",
                  )
                : t("Nothing added yet.", "Rien pour l'instant.")}
            </p>
          ) : (
            <dl className="essentials">
              {filled.map((k) => (
                <div key={k} className="essential">
                  <dt>{essentialName(k)}</dt>
                  <dd dir="auto">{day.essentials[k]}</dd>
                </div>
              ))}
            </dl>
          )}
          {canEdit && (
            <Button
              variant="secondary"
              className="btn-small"
              onClick={() => {
                setDraft(day.essentials);
                setEditing(true);
              }}
            >
              {filled.length
                ? t("Edit the essentials", "Modifier")
                : t("Add the essentials", "Ajouter")}
            </Button>
          )}
        </>
      )}
    </div>
  );
}

// ---------- money ----------

const PRESETS: { label: () => string; method: LedgerItem["method"] }[] = [
  { label: () => t("Talent fee", "Cachet talent"), method: "cash" },
  { label: () => t("Casting agent", "Agent casting"), method: "cash" },
  { label: () => t("Location balance", "Solde du lieu"), method: "cash" },
  { label: () => t("Food and water", "Repas et eau"), method: "cash" },
  { label: () => t("Gear rental", "Location matériel"), method: "cash" },
  { label: () => t("Transport", "Transport"), method: "cash" },
];

/** The money of the day: what's paid, to whom, how. The team only. */
export function MoneyPanel({
  ledger,
  onSave,
}: {
  ledger: LedgerItem[];
  onSave: (ledger: LedgerItem[]) => void;
}) {
  const totals = ledgerTotals(ledger);
  const selection = useSelection(ledger.map((m) => m.id));
  const [adding, setAdding] = useState<LedgerItem | null>(null);
  const [editing, setEditing] = useState<string | null>(null);
  const update = (id: string, change: Partial<LedgerItem>) =>
    onSave(ledger.map((m) => (m.id === id ? { ...m, ...change } : m)));
  const blank = (label = "", method: LedgerItem["method"] = "cash"): LedgerItem => ({
    id: newId("m"),
    label,
    amount: 0,
    to: "",
    method,
    paid: false,
    note: "",
    kind: "cost",
  });

  return (
    <div className="day-money">
      <div className="money-totals">
        <Total label={t("Planned", "Prévu")} value={money(totals.costs)} />
        <Total label={t("Paid", "Payé")} value={money(totals.paid)} />
        <Total label={t("Left to pay", "Reste à payer")} value={money(totals.left)} strong />
        {totals.income > 0 && <Total label={t("Received", "Reçu")} value={money(totals.income)} />}
      </div>

      <div className="money-presets">
        {PRESETS.map((p) => (
          <button
            key={p.label()}
            type="button"
            className="chip-toggle"
            onClick={() => setAdding(blank(p.label(), p.method))}
          >
            + {p.label()}
          </button>
        ))}
        <button
          type="button"
          className="chip-toggle"
          onClick={() =>
            setAdding({ ...blank(t("Budget received", "Budget reçu")), kind: "income" })
          }
        >
          + {t("Money received", "Argent reçu")}
        </button>
        <button type="button" className="chip-toggle" onClick={() => setAdding(blank())}>
          + {t("Other", "Autre")}
        </button>
      </div>

      {adding && (
        <LedgerForm
          item={adding}
          onCancel={() => setAdding(null)}
          onSave={(item) => {
            onSave([...ledger, item]);
            setAdding(null);
          }}
        />
      )}

      <BulkBar
        selection={selection}
        total={ledger.length}
        noun={[t("payment", "paiement"), t("payments", "paiements")]}
        actions={[
          {
            label: t("Mark paid", "Marquer payé"),
            run: (ids) =>
              onSave(ledger.map((m) => (ids.includes(m.id) ? { ...m, paid: true } : m))),
          },
          {
            label: t("Not paid yet", "Pas encore payé"),
            run: (ids) =>
              onSave(ledger.map((m) => (ids.includes(m.id) ? { ...m, paid: false } : m))),
          },
          {
            label: t("Remove", "Retirer"),
            confirm: t("Remove these lines?", "Retirer ces lignes ?"),
            run: (ids) => onSave(ledger.filter((m) => !ids.includes(m.id))),
          },
        ]}
      />

      {ledger.length === 0 && !adding && (
        <p className="empty-state">
          {t(
            "Nothing yet. Add what gets paid today: talents, the place, food. Tick each one when the money changes hands.",
            "Rien pour l'instant. Ajoutez ce qui se paie aujourd'hui, et cochez à chaque paiement.",
          )}
        </p>
      )}
      <ul className="money-list">
        {ledger.map((m) =>
          editing === m.id ? (
            <li key={m.id} className="money-row is-editing">
              <LedgerForm
                item={m}
                onCancel={() => setEditing(null)}
                onSave={(item) => {
                  update(m.id, item);
                  setEditing(null);
                }}
              />
            </li>
          ) : (
            <li key={m.id} className={`money-row${m.paid ? " is-paid" : ""} kind-${m.kind}`}>
              <PickBox
                on={selection.has(m.id)}
                onChange={(on) => selection.toggle(m.id, on)}
                label={m.label}
              />
              <span className="money-what">
                <strong dir="auto">{m.label}</strong>
                <span className="small" dir="auto">
                  {[m.to, methodName(m.method), m.note].filter(Boolean).join(" · ")}
                </span>
              </span>
              <span className="money-amount">
                {m.kind === "income" ? "+" : ""}
                {money(m.amount)}
              </span>
              <button
                type="button"
                className="plan-done"
                aria-pressed={m.paid}
                onClick={() => update(m.id, { paid: !m.paid })}
              >
                {m.kind === "income"
                  ? m.paid
                    ? t("Received", "Reçu")
                    : t("Waiting", "En attente")
                  : m.paid
                    ? t("Paid", "Payé")
                    : t("To pay", "À payer")}
              </button>
              <Button variant="link" onClick={() => setEditing(m.id)}>
                {t("Edit", "Modifier")}
              </Button>
            </li>
          ),
        )}
      </ul>
    </div>
  );
}

function Total({ label, value, strong }: { label: string; value: string; strong?: boolean }) {
  return (
    <div className={`money-total${strong ? " is-strong" : ""}`}>
      <span className="small">{label}</span>
      <strong>{value}</strong>
    </div>
  );
}

function LedgerForm({
  item,
  onSave,
  onCancel,
}: {
  item: LedgerItem;
  onSave: (item: LedgerItem) => void;
  onCancel: () => void;
}) {
  const [m, setM] = useState(item);
  const set = (change: Partial<LedgerItem>) => setM((old) => ({ ...old, ...change }));
  return (
    <form
      className="day-form"
      onSubmit={(e) => {
        e.preventDefault();
        if (!m.label.trim()) return;
        onSave({
          ...m,
          label: m.label.trim().slice(0, 120),
          to: m.to.trim().slice(0, 120),
          note: m.note.trim().slice(0, 300),
          amount: Math.max(0, Math.min(10_000_000, Number(m.amount) || 0)),
        });
      }}
    >
      <div className="day-form-row">
        <label className="field grow">
          <span>{t("What", "Quoi")}</span>
          <input
            value={m.label}
            maxLength={120}
            onChange={(e) => set({ label: e.target.value })}
            dir="auto"
            autoFocus
            required
          />
        </label>
        <label className="field">
          <span>{t("Amount (DT)", "Montant (DT)")}</span>
          <input
            type="number"
            min={0}
            step="0.5"
            inputMode="decimal"
            value={m.amount || ""}
            onChange={(e) => set({ amount: Number(e.target.value) })}
          />
        </label>
      </div>
      <div className="day-form-row">
        <label className="field grow">
          <span>{m.kind === "income" ? t("From", "De") : t("To", "À")}</span>
          <input
            value={m.to}
            maxLength={120}
            onChange={(e) => set({ to: e.target.value })}
            dir="auto"
          />
        </label>
        <label className="field">
          <span>{t("How", "Comment")}</span>
          <select
            value={m.method}
            onChange={(e) => set({ method: e.target.value as LedgerItem["method"] })}
          >
            {PAY_METHODS.map((x) => (
              <option key={x} value={x}>
                {methodName(x)}
              </option>
            ))}
          </select>
        </label>
      </div>
      <label className="field">
        <span>{t("Note", "Note")}</span>
        <input
          value={m.note}
          maxLength={300}
          onChange={(e) => set({ note: e.target.value })}
          dir="auto"
        />
      </label>
      <label className="money-paid">
        <input type="checkbox" checked={m.paid} onChange={(e) => set({ paid: e.target.checked })} />{" "}
        {m.kind === "income" ? t("Received", "Reçu") : t("Already paid", "Déjà payé")}
      </label>
      <div className="actions">
        <Button variant="secondary" onClick={onCancel}>
          {t("Cancel", "Annuler")}
        </Button>
        <Button type="submit">{t("Save", "Enregistrer")}</Button>
      </div>
    </form>
  );
}

export function PanelNote({ children }: { children: ReactNode }) {
  return <p className="small panel-note">{children}</p>;
}

// ---------- b-roll ----------

/** The b-roll of the day, by group, ticked as it's shot. The team edits it; everyone reads it. */
export function BrollPanel({
  items,
  canEdit,
  onSave,
}: {
  items: BrollItem[];
  canEdit: boolean;
  onSave: (items: BrollItem[]) => void;
}) {
  const selection = useSelection(items.map((i) => i.id));
  const [hideDone, setHideDone] = useState(false);
  const [adding, setAdding] = useState(false);
  const [picking, setPicking] = useState<string | null>(null);
  const done = items.filter((i) => i.done).length;
  const groups = groupBroll(hideDone ? items.filter((i) => !i.done) : items);
  const update = (id: string, change: Partial<BrollItem>) =>
    onSave(items.map((i) => (i.id === id ? { ...i, ...change } : i)));
  const pickingItem = items.find((i) => i.id === picking);

  if (items.length === 0)
    return (
      <div className="day-broll">
        <p className="empty-state">
          {canEdit
            ? t(
                "No b-roll list yet. Load the cleaning campaign library: every product in use, before and after in each room, textures, the pack, phone trends and Gecko's BTS. Then remove or add what you need.",
                "Pas encore de liste. Chargez la bibliothèque de la campagne, puis ajustez.",
              )
            : t(
                "The b-roll list isn't set yet.",
                "La liste des plans de coupe n'est pas encore faite.",
              )}
        </p>
        {canEdit && (
          <Button onClick={() => onSave(brollLibrary())}>
            {t("Load the b-roll library", "Charger la bibliothèque")}
          </Button>
        )}
      </div>
    );

  return (
    <div className="day-broll">
      <div className="broll-head">
        <p>
          <strong>
            {done} / {items.length}
          </strong>{" "}
          <span className="small">{t("in the can", "dans la boîte")}</span>
        </p>
        <span className="shoot-bar">
          <span style={{ width: `${(100 * done) / items.length}%` }} />
        </span>
        <div className="action-pair">
          <button
            type="button"
            className="chip-toggle"
            aria-pressed={hideDone}
            onClick={() => setHideDone(!hideDone)}
          >
            {t("Hide what's done", "Masquer ce qui est fait")}
          </button>
          {canEdit && (
            <Button variant="secondary" className="btn-small" onClick={() => setAdding(!adding)}>
              {t("Add a shot", "Ajouter un plan")}
            </Button>
          )}
        </div>
      </div>
      {adding && (
        <BrollForm
          onCancel={() => setAdding(false)}
          onSave={(item) => {
            onSave([...items, item]);
            setAdding(false);
          }}
        />
      )}
      {canEdit && (
        <BulkBar
          selection={selection}
          total={items.length}
          noun={[t("shot", "plan"), t("shots", "plans")]}
          actions={[
            {
              label: t("Mark shot", "Marquer fait"),
              run: (ids) =>
                onSave(items.map((i) => (ids.includes(i.id) ? { ...i, done: true } : i))),
            },
            {
              label: t("Not shot yet", "Pas encore"),
              run: (ids) =>
                onSave(items.map((i) => (ids.includes(i.id) ? { ...i, done: false } : i))),
            },
            {
              label: t("Remove", "Retirer"),
              confirm: t("Remove these shots from the list?", "Retirer ces plans ?"),
              run: (ids) => onSave(items.filter((i) => !ids.includes(i.id))),
            },
          ]}
        />
      )}
      {groups.map((g) => (
        <section key={g.group} className="broll-group">
          <h3>
            {g.group}{" "}
            <span className="count">
              {g.items.filter((i) => i.done).length}/{g.items.length}
            </span>
          </h3>
          <ul className="broll-grid">
            {g.items.map((item) => (
              <li key={item.id} className={`broll-item${item.done ? " is-done" : ""}`}>
                {canEdit && (
                  <PickBox
                    on={selection.has(item.id)}
                    onChange={(on) => selection.toggle(item.id, on)}
                    label={item.title}
                  />
                )}
                <button
                  type="button"
                  className="broll-frame"
                  disabled={!canEdit}
                  onClick={() => setPicking(item.id)}
                  aria-label={t("Change the frame", "Changer le cadre")}
                >
                  {item.shot ? (
                    <ShotDrawing id={item.shot} size={44} />
                  ) : (
                    <span className="broll-noframe">+</span>
                  )}
                </button>
                <span className="broll-text">
                  <strong dir="auto">{item.title}</strong>
                  {item.note && (
                    <span className="small" dir="auto">
                      {item.note}
                    </span>
                  )}
                </span>
                {canEdit ? (
                  <button
                    type="button"
                    className="plan-done"
                    aria-pressed={item.done}
                    onClick={() => update(item.id, { done: !item.done })}
                  >
                    {item.done ? t("Got it", "Fait") : t("To shoot", "À faire")}
                  </button>
                ) : (
                  item.done && (
                    <span className="plan-done" aria-pressed="true">
                      {t("Got it", "Fait")}
                    </span>
                  )
                )}
              </li>
            ))}
          </ul>
        </section>
      ))}
      {pickingItem && (
        <ShotPicker
          title={pickingItem.title}
          picked={pickingItem.shot ? [pickingItem.shot] : []}
          onChange={(ids) =>
            update(pickingItem.id, { shot: ids.filter((x) => x !== pickingItem.shot)[0] ?? "" })
          }
          onClose={() => setPicking(null)}
        />
      )}
    </div>
  );
}

function BrollForm({
  onSave,
  onCancel,
}: {
  onSave: (item: BrollItem) => void;
  onCancel: () => void;
}) {
  const [title, setTitle] = useState("");
  const [group, setGroup] = useState(BROLL_GROUPS[0] ?? "");
  const [note, setNote] = useState("");
  return (
    <form
      className="day-form"
      onSubmit={(e) => {
        e.preventDefault();
        if (!title.trim()) return;
        onSave({
          id: newId("r"),
          title: title.trim().slice(0, 160),
          group: group.trim().slice(0, 60) || "Other",
          shot: "",
          done: false,
          note: note.trim().slice(0, 300),
        });
      }}
    >
      <div className="day-form-row">
        <label className="field grow">
          <span>{t("The shot", "Le plan")}</span>
          <input
            value={title}
            maxLength={160}
            onChange={(e) => setTitle(e.target.value)}
            autoFocus
            dir="auto"
          />
        </label>
        <label className="field">
          <span>{t("Group", "Groupe")}</span>
          <input
            list="broll-groups"
            value={group}
            maxLength={60}
            onChange={(e) => setGroup(e.target.value)}
          />
          <datalist id="broll-groups">
            {BROLL_GROUPS.map((g) => (
              <option key={g} value={g} />
            ))}
          </datalist>
        </label>
      </div>
      <label className="field">
        <span>{t("Note", "Note")}</span>
        <input value={note} maxLength={300} onChange={(e) => setNote(e.target.value)} dir="auto" />
      </label>
      <div className="actions">
        <Button variant="secondary" onClick={onCancel}>
          {t("Cancel", "Annuler")}
        </Button>
        <Button type="submit">{t("Add", "Ajouter")}</Button>
      </div>
    </form>
  );
}
