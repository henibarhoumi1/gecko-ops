// Briefs inside the shoot day (Heni, 6 Dec 2026): one page per role (the producer's day, the DOP's plan) and the
// campaign overview on the Now tab, under the latest updates. Everything the team needs on set, in one place,
// instead of separate documents. Steps tick for everyone on the team.
import { useImageUrl } from "@/features/board/boardApi";
import { PHOTO_BUCKET } from "@/features/production/productionApi";
import { t } from "@/lib/i18n";
import {
  briefProducts,
  reelBrief,
  sortSchedule,
  statusName,
  type BriefItem,
  type BriefSection,
  type ShootBrief,
  type ShootDay,
} from "./model";
import { ProductChip, ProductsPanel } from "./SetParts";

function BriefPhoto({ src, alt }: { src: string; alt: string }) {
  const stored = useImageUrl(src && !src.startsWith("https://") ? src : undefined, PHOTO_BUCKET);
  const url = src.startsWith("https://") ? src : stored.data;
  if (!url) return null;
  return <img className="brief-photo" src={url} alt={alt} referrerPolicy="no-referrer" />;
}

/** Steps come as a flat list; a step with a time starts a new group, the ones after it belong to it. */
function groupSteps(items: readonly BriefItem[]) {
  const groups: { id: string; time: string; label: string; items: BriefItem[] }[] = [];
  for (const i of items) {
    const last = groups[groups.length - 1];
    if (!last || i.time || (i.label && last.label && i.label !== last.label))
      groups.push({ id: i.id, time: i.time, label: i.label, items: [i] });
    else last.items.push(i);
  }
  return groups;
}

function Section({
  section,
  canTick,
  onTick,
}: {
  section: BriefSection;
  canTick: boolean;
  onTick?: (itemId: string, done: boolean) => void;
}) {
  const { kind, items } = section;
  return (
    <section className={`brief-sec brief-k-${kind}`}>
      {section.title && <h3 dir="auto">{section.title}</h3>}
      {section.note && kind !== "callout" && (
        <p className="brief-note" dir="auto">
          {section.note}
        </p>
      )}
      {kind === "callout" && (
        <div className="brief-callout" dir="auto">
          {section.note}
          {items.map((i) => (
            <p key={i.id}>
              {i.label && <strong>{i.label} </strong>}
              {i.text}
            </p>
          ))}
        </div>
      )}
      {kind === "text" &&
        items.map((i) => (
          <p key={i.id} className="brief-text" dir="auto">
            {i.label && <strong>{i.label}: </strong>}
            {i.text}
          </p>
        ))}
      {kind === "facts" && (
        <div className="brief-facts">
          {items.map((i) => (
            <div key={i.id} className="brief-fact">
              <span className="small">{i.label}</span>
              <strong dir="auto">{i.text}</strong>
            </div>
          ))}
        </div>
      )}
      {kind === "rules" && (
        <ol className="brief-rules">
          {items.map((i) => (
            <li key={i.id} dir="auto">
              <strong>{i.label}</strong>
              {i.text && <span>{i.text}</span>}
            </li>
          ))}
        </ol>
      )}
      {kind === "list" && (
        <ul className="brief-list">
          {items.map((i) => (
            <li key={i.id} dir="auto">
              {i.label && <strong>{i.label}</strong>}
              {i.label && i.text ? " · " : ""}
              {i.text}
            </li>
          ))}
        </ul>
      )}
      {kind === "phrases" && (
        <div className="brief-phrases">
          {items.map((i) => (
            <div key={i.id}>
              <strong dir="auto">{i.label}</strong>
              <span className="small" dir="auto">
                {i.text}
              </span>
            </div>
          ))}
        </div>
      )}
      {kind === "table" && (
        <div className="brief-table">
          {items.map((i) => (
            <div key={i.id} className="brief-row">
              <strong dir="auto">{i.label}</strong>
              <span dir="auto">{i.text}</span>
              {i.time && <span className="brief-time">{i.time}</span>}
            </div>
          ))}
        </div>
      )}
      {kind === "steps" && (
        <div className="brief-step-groups">
          {groupSteps(items).map((g) => (
            <div
              key={g.id}
              className={`brief-step-group${g.items.every((i) => i.done) ? " done" : ""}`}
            >
              <div className="brief-step-head">
                {g.time && <span className="brief-time">{g.time}</span>}
                {g.label && <strong dir="auto">{g.label}</strong>}
              </div>
              <ul>
                {g.items.map((i) => (
                  <li key={i.id} className={i.done ? "done" : ""}>
                    <label className="brief-step">
                      <input
                        type="checkbox"
                        checked={i.done}
                        disabled={!canTick || !onTick}
                        onChange={(e) => onTick?.(i.id, e.target.checked)}
                      />
                      <span dir="auto">{i.text}</span>
                    </label>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      )}
    </section>
  );
}

/** A role's page: a cover with the person's photo and the key numbers, then its numbered sections. */
export function BriefPage({
  brief,
  canTick,
  onTick,
}: {
  brief: ShootBrief;
  canTick: boolean;
  onTick?: (sectionId: string, itemId: string, done: boolean) => void;
}) {
  const steps = brief.sections.flatMap((s) => (s.kind === "steps" ? s.items : []));
  const done = steps.filter((i) => i.done).length;
  const facts = brief.sections.find((s) => s.kind === "facts");
  const rest = brief.sections.filter((s) => s !== facts);
  return (
    <article className="brief">
      <header className="brief-cover">
        <div className="brief-cover-main">
          {brief.photo && <BriefPhoto src={brief.photo} alt={brief.person} />}
          <div>
            {brief.person && <span className="brief-eyebrow">{brief.person}</span>}
            <h2 dir="auto">{brief.title}</h2>
            {brief.intro && (
              <p className="brief-intro" dir="auto">
                {brief.intro}
              </p>
            )}
            {steps.length > 0 && (
              <p className="brief-progress">
                <strong>
                  {done}/{steps.length}
                </strong>{" "}
                <span className="small">{t("steps done", "étapes faites")}</span>
                <span className="shoot-bar">
                  <span style={{ width: `${(100 * done) / steps.length}%` }} />
                </span>
              </p>
            )}
          </div>
        </div>
        {facts && <Section section={facts} canTick={false} />}
      </header>
      <div className="brief-body">
        {rest.map((s) => (
          <Section
            key={s.id}
            section={s}
            canTick={canTick}
            onTick={onTick ? (itemId, d) => onTick(s.id, itemId, d) : undefined}
          />
        ))}
      </div>
    </article>
  );
}

const ago = (iso: string, now: number): string => {
  const ms = now - new Date(iso).getTime();
  if (!Number.isFinite(ms)) return "";
  const min = Math.round(ms / 60000);
  if (min < 1) return t("just now", "à l'instant");
  if (min < 60) return t(`${min} min ago`, `il y a ${min} min`);
  const h = Math.round(min / 60);
  if (h < 24) return t(`${h} h ago`, `il y a ${h} h`);
  return new Date(iso).toLocaleDateString();
};

/** The latest log entries and reel changes, newest first. */
export function RecentUpdates({ day }: { day: ShootDay }) {
  const now = Date.now();
  const items = [
    ...day.log.map((l) => ({
      id: `l${l.id}`,
      at: l.createdAt,
      who: l.authorName,
      what: l.body,
      kind: "log" as const,
    })),
    ...day.reels
      .filter((r) => r.status !== "todo" && r.updatedAt)
      .map((r) => ({
        id: `r${r.id}`,
        at: r.updatedAt,
        who: r.updatedBy,
        what: `${r.title}: ${statusName(r.status).toLowerCase()}`,
        kind: r.status,
      })),
  ]
    .sort((a, b) => b.at.localeCompare(a.at))
    .slice(0, 8);
  const done = day.reels.filter((r) => r.status === "done").length;
  return (
    <section className="shoot-section recent">
      <div className="shoot-section-head">
        <h3>{t("Recent updates", "Dernières nouvelles")}</h3>
        <span className="small">
          {done}/{day.reels.length} {t("reels shot", "vidéos tournées")}
        </span>
      </div>
      {items.length === 0 ? (
        <p className="empty-state">
          {t(
            "Nothing yet today. Reels marked shooting or done, and log notes, show up here.",
            "Rien encore. Les vidéos en tournage ou faites, et le journal, s'affichent ici.",
          )}
        </p>
      ) : (
        <ul className="recent-list">
          {items.map((i) => (
            <li key={i.id} className={`recent-${i.kind}`}>
              <span className="recent-dot" aria-hidden="true" />
              <span dir="auto">{i.what}</span>
              <span className="small">{[i.who, ago(i.at, now)].filter(Boolean).join(" · ")}</span>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

/** The campaign at a glance: the overview brief, the reels, the family, the day and the products. */
export function OverviewPanel({ day }: { day: ShootDay }) {
  const brief = day.briefs.find((b) => b.kind === "overview");
  const talents = day.people.filter((p) => p.side === "talent");
  const plan = sortSchedule(day.schedule);
  const [lead, ...rest] = brief?.sections ?? [];
  return (
    <div className="overview">
      <header className="brief-head overview-head">
        <div>
          <span className="brief-eyebrow">{t("Campaign overview", "Aperçu de la campagne")}</span>
          <h2 dir="auto">{brief?.title || day.title || t("The shoot", "Le tournage")}</h2>
          {brief?.intro && (
            <p className="brief-intro" dir="auto">
              {brief.intro}
            </p>
          )}
        </div>
      </header>
      {lead && <Section section={lead} canTick={false} />}

      <section className="brief-sec">
        <h3>
          {t("The videos", "Les vidéos")} <span className="count">{day.reels.length}</span>
        </h3>
        <ol className="ov-reels">
          {day.reels.map((r, i) => {
            const b = reelBrief(r.note);
            const line = b.other.find((o) => o.label.toLowerCase() === "line")?.value;
            const products = briefProducts(b, day.products).slice(0, 4);
            return (
              <li key={r.id} className={`ov-reel status-${r.status}`}>
                <div className="ov-reel-top">
                  <span className="set-reel-n">{i + 1}</span>
                  {line && <span className={`ov-line line-${line.toLowerCase()}`}>{line}</span>}
                  {r.status !== "todo" && (
                    <span className={`ov-status s-${r.status}`}>{statusName(r.status)}</span>
                  )}
                </div>
                <strong dir="auto">{r.title}</strong>
                {b.idea && (
                  <p className="small" dir="auto">
                    {b.idea.replace(/^NEW · /, "")}
                  </p>
                )}
                {products.length > 0 && (
                  <div className="set-reel-products">
                    {products.map((p) => (
                      <ProductChip key={p.id} product={p} />
                    ))}
                  </div>
                )}
                <span className="small ov-cast" dir="auto">
                  {r.talent.join(", ") || t("Products only", "Produits seuls")}
                </span>
              </li>
            );
          })}
        </ol>
      </section>

      {talents.length > 0 && (
        <section className="brief-sec">
          <h3>{t("The family on screen", "La famille à l'écran")}</h3>
          <ul className="ov-people">
            {talents.map((p) => (
              <li key={p.id}>
                <strong dir="auto">{p.name}</strong>
                <span className="small" dir="auto">
                  {p.role.replace(/^Talent · /, "")}
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}

      {plan.length > 0 && (
        <section className="brief-sec">
          <h3>{t("The day", "La journée")}</h3>
          <ol className="ov-plan">
            {plan.map((b) => (
              <li key={b.id} className={`kind-${b.kind}${b.done ? " done" : ""}`}>
                <span className="brief-time">
                  {b.time}
                  {b.end && `–${b.end}`}
                </span>
                <span dir="auto">{b.title}</span>
              </li>
            ))}
          </ol>
        </section>
      )}

      {day.products.length > 0 && (
        <section className="brief-sec">
          <h3>{t("The products", "Les produits")}</h3>
          <ProductsPanel day={day} />
        </section>
      )}

      {rest.map((s) => (
        <Section key={s.id} section={s} canTick={false} />
      ))}
    </div>
  );
}
