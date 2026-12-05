// The day by set (Heni, 6 Dec 2026): the schedule's scenes in shooting order, each with the set's photo, and
// under it the reels shot there with their brief, the products to have in hand, the must-get shots and the
// b-roll written for them. And the products the brand sends, with their photos and the combos shot together.
import { useState } from "react";
import { Button } from "@/components/Button";
import { useImageUrl } from "@/features/board/boardApi";
import { PHOTO_BUCKET } from "@/features/production/productionApi";
import { t } from "@/lib/i18n";
import {
  blockSet,
  briefProducts,
  brollFor,
  reelBrief,
  reelsUsing,
  statusName,
  type ShootDay,
  type ShootProduct,
  type ShootReel,
} from "./model";
import { ShotStrip } from "./shots";

/** A set from the campaign's set list: its name and its photos (storage paths). */
export interface DaySet {
  name: string;
  notes: string;
  photos: string[];
}

function SetPhoto({ path, alt }: { path: string; alt: string }) {
  const url = useImageUrl(path, PHOTO_BUCKET);
  if (!url.data) return <span className="set-photo set-photo-empty" aria-hidden="true" />;
  return <img className="set-photo" src={url.data} alt={alt} loading="lazy" />;
}

export function ProductChip({ product }: { product: ShootProduct }) {
  return (
    <span className="product-chip" title={product.detail || product.name}>
      {product.image ? (
        <img src={product.image} alt="" loading="lazy" referrerPolicy="no-referrer" />
      ) : (
        <span className="product-chip-dot" aria-hidden="true" />
      )}
      <span dir="auto">{product.name}</span>
    </span>
  );
}

function ReelCard({
  reel,
  n,
  day,
  onRead,
  onShots,
}: {
  reel: ShootReel;
  n: number;
  day: ShootDay;
  onRead: (id: string) => void;
  onShots: (id: string) => void;
}) {
  const [open, setOpen] = useState(false);
  const brief = reelBrief(reel.note);
  const products = briefProducts(brief, day.products);
  const broll = brollFor(reel, day.broll);
  const brollDone = broll.filter((b) => b.done).length;
  return (
    <li className={`set-reel status-${reel.status}`}>
      <div className="set-reel-top">
        <span className="set-reel-n">{n}</span>
        <div className="set-reel-what">
          <strong dir="auto">{reel.title}</strong>
          <span className="small" dir="auto">
            {[
              reel.talent.join(", ") || t("Products only", "Produits seuls"),
              statusName(reel.status),
            ]
              .filter(Boolean)
              .join(" · ")}
          </span>
        </div>
        <span className="action-pair">
          <Button variant="secondary" className="btn-small" onClick={() => onShots(reel.id)}>
            {t("Shots", "Plans")}
          </Button>
          <Button className="btn-small" onClick={() => onRead(reel.id)}>
            {t("Read", "Lire")}
          </Button>
        </span>
      </div>
      {brief.idea && (
        <p className="set-reel-idea" dir="auto">
          {brief.idea}
        </p>
      )}
      {products.length > 0 && (
        <div className="set-reel-products" aria-label={t("Products", "Produits")}>
          {products.map((p) => (
            <ProductChip key={p.id} product={p} />
          ))}
        </div>
      )}
      {(brief.must.length > 0 || broll.length > 0 || brief.other.length > 0) && (
        <button
          type="button"
          className="set-reel-more"
          aria-expanded={open}
          onClick={() => setOpen(!open)}
        >
          {open
            ? t("Less", "Moins")
            : t("Must-get shots and b-roll", "Plans à avoir et plans de coupe")}
          <span className="small">
            {brief.must.length > 0 && ` · ${brief.must.length} ${t("must-get", "à avoir")}`}
            {broll.length > 0 && ` · b-roll ${brollDone}/${broll.length}`}
          </span>
        </button>
      )}
      {open && (
        <div className="set-reel-detail">
          {brief.must.length > 0 && (
            <div>
              <h5>{t("Don't leave without", "À ne pas oublier")}</h5>
              <ul className="set-must">
                {brief.must.map((m) => (
                  <li key={m} dir="auto">
                    {m}
                  </li>
                ))}
              </ul>
            </div>
          )}
          {broll.length > 0 && (
            <div>
              <h5>B-roll</h5>
              <ul className="set-broll">
                {broll.map((b) => (
                  <li key={b.id} className={b.done ? "done" : ""}>
                    {b.shot && <ShotStrip ids={[b.shot]} size={34} />}
                    <span dir="auto">{b.title}</span>
                  </li>
                ))}
              </ul>
            </div>
          )}
          {brief.other.map((o, i) => (
            <p key={i} className="small" dir="auto">
              {o.label && <strong>{o.label}: </strong>}
              {o.value}
            </p>
          ))}
        </div>
      )}
    </li>
  );
}

/** The scenes of the schedule, in order, each on its set with its reels. */
export function SetsPanel({
  day,
  sets,
  onRead,
  onShots,
}: {
  day: ShootDay;
  sets: readonly DaySet[];
  onRead: (id: string) => void;
  onShots: (id: string) => void;
}) {
  const number = new Map(day.reels.map((r, i) => [r.id, i + 1]));
  const blocks = day.schedule.filter((b) => b.kind === "scene" || b.reelIds.length > 0);
  const placed = new Set(blocks.flatMap((b) => b.reelIds));
  const loose = day.reels.filter((r) => !placed.has(r.id));

  if (blocks.length === 0 && day.reels.length === 0)
    return (
      <p className="empty-state">
        {t(
          "No sets yet: plan the day in the Plan tab, then pick the reels of each scene.",
          "Pas encore de décors : préparez le programme, puis les vidéos de chaque scène.",
        )}
      </p>
    );

  return (
    <div className="day-sets">
      {blocks.map((b, i) => {
        const set = blockSet(b.title, sets);
        const reels = b.reelIds
          .map((id) => day.reels.find((r) => r.id === id))
          .filter((r): r is ShootReel => Boolean(r));
        return (
          <section key={b.id} className={`set-block${b.done ? " is-done" : ""}`}>
            <header className="set-head">
              {set?.photos[0] ? (
                <SetPhoto path={set.photos[0]} alt={set.name} />
              ) : (
                <span className="set-photo set-photo-empty" aria-hidden="true">
                  {i + 1}
                </span>
              )}
              <div className="set-head-text">
                <span className="set-time">
                  {b.time}
                  {b.end && `–${b.end}`}
                  <span className="set-step">
                    {t("Set", "Décor")} {i + 1}/{blocks.length}
                  </span>
                </span>
                <h3 dir="auto">{b.title}</h3>
                {b.note && (
                  <p className="small" dir="auto">
                    {b.note}
                  </p>
                )}
                {set?.notes && (
                  <p className="set-notes small" dir="auto">
                    {set.notes}
                  </p>
                )}
              </div>
            </header>
            {reels.length > 0 && (
              <ol className="set-reels">
                {reels.map((r) => (
                  <ReelCard
                    key={r.id}
                    reel={r}
                    n={number.get(r.id) ?? 0}
                    day={day}
                    onRead={onRead}
                    onShots={onShots}
                  />
                ))}
              </ol>
            )}
          </section>
        );
      })}
      {loose.length > 0 && (
        <section className="set-block">
          <header className="set-head">
            <span className="set-photo set-photo-empty" aria-hidden="true">
              ?
            </span>
            <div className="set-head-text">
              <h3>{t("Not on a set yet", "Pas encore placées")}</h3>
              <p className="small">
                {t(
                  "Add these reels to a scene in the Plan tab.",
                  "Ajoutez ces vidéos à une scène du programme.",
                )}
              </p>
            </div>
          </header>
          <ol className="set-reels">
            {loose.map((r) => (
              <ReelCard
                key={r.id}
                reel={r}
                n={number.get(r.id) ?? 0}
                day={day}
                onRead={onRead}
                onShots={onShots}
              />
            ))}
          </ol>
        </section>
      )}
    </div>
  );
}

/** The products on set, with how many pieces, how to film them and the reels they're in; then the combos. */
export function ProductsPanel({ day }: { day: ShootDay }) {
  const items = day.products.filter((p) => p.kind === "product");
  const combos = day.products.filter((p) => p.kind === "combo");
  if (items.length === 0)
    return (
      <p className="empty-state">
        {t("No products listed for this day yet.", "Pas encore de produits pour ce jour.")}
      </p>
    );
  const pieces = items.reduce((sum, p) => sum + p.count, 0);
  const name = (id: string) => items.find((p) => p.id === id);
  return (
    <div className="day-products">
      <p className="products-sum">
        <strong>{items.length}</strong> {t("products", "produits")} · <strong>{pieces}</strong>{" "}
        {t("pieces in the pack", "pièces dans le pack")}
      </p>
      <ul className="product-grid">
        {items.map((p) => {
          const used = reelsUsing(p, day.reels, day.products);
          return (
            <li key={p.id} className="product-card">
              <div className="product-img">
                {p.image ? (
                  <img src={p.image} alt={p.name} loading="lazy" referrerPolicy="no-referrer" />
                ) : (
                  <span aria-hidden="true">{p.name.slice(0, 1)}</span>
                )}
                {p.count > 1 && <span className="product-count">×{p.count}</span>}
              </div>
              <div className="product-text">
                <strong dir="auto">{p.name}</strong>
                {p.detail && (
                  <span className="small" dir="auto">
                    {p.detail}
                  </span>
                )}
                {p.note && (
                  <p className="product-note" dir="auto">
                    {p.note}
                  </p>
                )}
                {used.length > 0 && (
                  <span className="product-used small">
                    {t("In reels", "Dans les vidéos")} {used.join(", ")}
                  </span>
                )}
              </div>
            </li>
          );
        })}
      </ul>
      {combos.length > 0 && (
        <section className="shoot-section">
          <h3>{t("Combos to shoot together", "Combinaisons à filmer ensemble")}</h3>
          <ul className="combo-list">
            {combos.map((c) => (
              <li key={c.id} className="combo">
                <div className="combo-head">
                  <strong dir="auto">{c.name}</strong>
                  {c.note && (
                    <span className="small" dir="auto">
                      {c.note}
                    </span>
                  )}
                </div>
                <div className="set-reel-products">
                  {c.items
                    .map(name)
                    .filter((p): p is ShootProduct => Boolean(p))
                    .map((p) => (
                      <ProductChip key={p.id} product={p} />
                    ))}
                </div>
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  );
}
