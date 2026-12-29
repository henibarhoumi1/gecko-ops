import { useMemo, useState } from "react";
import { useApp } from "../base/context";
import { Button, Icon, IconButton, Said, Stateful } from "../base/pieces";
import { dinars } from "../offer/address";
import { calendarDay, useLang, useWords } from "../words";
import {
  groupsOf,
  inOrder,
  learned,
  minutes,
  shares,
  type Day,
  type Group,
  type Shot,
  type Thing,
  type ThingKind,
} from "./day";
import { FactsWindow, ReelsWindow, ThingWindow } from "./windows";
import { dayLength, dayPress, mapOf, minText, putThing, useHow, useNameOf, whatsapp } from "./use";

type Win = { what: "facts" | "reels" } | { what: "thing"; kind: ThingKind; thing?: Thing } | null;

/** Before the day: the shot list on the left, everything around it on the right. */
export function Plan({ day }: { day: Day }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.shoots;
  const [win, setWin] = useState<Win>(null);
  const how = useHow();
  const nameOf = useNameOf();
  const home = store.home()!;
  const brand = (id?: string | null) => home.brands.find((b) => b.id === id)?.name ?? "";
  const groups = useMemo(() => groupsOf(day), [day]);
  const shots = inOrder(groups);
  const min = minutes(day, shots);
  const past = learned(day);
  const long = dayLength(day);
  const facts = (to: Record<string, unknown>, was: Record<string, unknown>) =>
    dayPress(store, day.id, "day", to, { what: "day", data: was });
  const swap = <T,>(list: T[], i: number, by: number) => {
    const next = [...list];
    [next[i], next[i + by]] = [next[i + by]!, next[i]!];
    return next;
  };
  const moveReel = (id: string, by: number) => {
    const ids = day.script.map((r) => r.id);
    const at = ids.indexOf(id);
    dayPress(
      store,
      day.id,
      "day_reels",
      { reels: swap(ids, at, by) },
      { what: "day_reels", data: { reels: ids } },
    );
  };
  const moveShot = (i: number, by: number) =>
    facts(
      {
        own: swap(
          shots.map((s) => s.id),
          i,
          by,
        ),
      },
      { own: day.own },
    );
  const sortBy = (sort: Day["sort"]) => {
    // My own order starts from the one on the screen.
    const own = sort === "own" && !day.own.length ? { own: shots.map((s) => s.id) } : {};
    if (sort !== day.sort) facts({ sort, ...own }, { sort: day.sort, own: day.own });
  };
  const filmed = (g: Group) => !!g.reel?.step && !["idea", "script", "shoot"].includes(g.reel.step);
  const row = (s: Shot, i: number) => {
    const added = !s.reel && day.things.find((t) => t.id === s.id);
    const words = (
      <>
        <b>
          <Said>{nameOf(s)}</Said>
        </b>
        {s.lines.map((l) => (
          <Said key={l.id} className="sd-say">
            {l.text}
          </Said>
        ))}
        <span className="mt">
          {[
            day.sort !== "script" &&
              (s.reel ? s.reel.title.trim() || all.month.untitled : brand(s.brand)),
            !s.reel && w.what[s.what],
            how(s, day.sort !== "place"),
          ]
            .filter(Boolean)
            .join(", ")}
        </span>
      </>
    );
    return (
      <li key={s.id} className="sd-shot">
        <span className="sd-n">{shots.indexOf(s) + 1}</span>
        {added ? (
          <button
            type="button"
            className="sd-w"
            onClick={() => setWin({ what: "thing", kind: "shot", thing: added })}
          >
            {words}
          </button>
        ) : (
          <div className="sd-w">{words}</div>
        )}
        {day.sort === "own" && (
          <span className="sd-move">
            <IconButton
              icon="up"
              label={w.earlier(nameOf(s))}
              disabled={!i}
              onClick={() => moveShot(i, -1)}
            />
            <IconButton
              icon="down"
              label={w.later(nameOf(s))}
              disabled={i === shots.length - 1}
              onClick={() => moveShot(i, 1)}
            />
          </span>
        )}
      </li>
    );
  };
  return (
    <div className="split">
      <main className="page">
        <div className="page-in">
          <div className="sd-bar">
            <h2 className="h1">{w.list}</h2>
            <span className="sp" />
            <Button onClick={() => setWin({ what: "reels" })}>{w.pick}</Button>
            <Button onClick={() => setWin({ what: "thing", kind: "shot" })}>
              <Icon name="plus" />
              {w.addShot}
            </Button>
          </div>
          {shots.length > 0 ? (
            <>
              <p className="mt sd-lead">
                {all.months.reels(day.script.length)}, {w.shots(shots.length)},{" "}
                {w.takes(minText(min))}.{" "}
                {past
                  ? w.learned(past.days, past.shots, Math.round(past.minutes / past.shots))
                  : w.guess}
              </p>
              {long !== null && min > long && (
                <p className="sd-warn" role="status">
                  {w.tooLong(minText(min - long))}
                </p>
              )}
              <div className="seg sd-sort" role="group" aria-label={w.sort.label}>
                {(["script", "place", "own"] as const).map((x) => (
                  <button
                    key={x}
                    type="button"
                    aria-pressed={day.sort === x}
                    onClick={() => sortBy(x)}
                  >
                    {w.sort[x]}
                  </button>
                ))}
              </div>
              {groups.map((g) => {
                const at = g.reel ? day.script.findIndex((r) => r.id === g.reel!.id) : -1;
                const title = g.reel?.title.trim() || all.month.untitled;
                return (
                  <section key={g.key} className="sd-group">
                    {g.key !== "own" && (
                      <div className="sd-h">
                        <h3 className="h2">
                          <Said>
                            {g.reel
                              ? title
                              : g.extra
                                ? g.brand
                                  ? w.extrasOf(brand(g.brand))
                                  : w.extras
                                : g.where || day.place || all.write.day.noPlace}
                          </Said>
                          {g.reel && (
                            <span className="mt">
                              {" "}
                              <bdi>{brand(g.reel.brand)}</bdi>
                              {(g.reel.step === "idea" || g.reel.step === "script") &&
                                `, ${w.noYes}`}
                              {filmed(g) && `, ${w.filmedAlready}`}
                            </span>
                          )}
                        </h3>
                        {at >= 0 && day.script.length > 1 && (
                          <span className="sd-move">
                            <IconButton
                              icon="up"
                              label={w.earlier(title)}
                              disabled={!at}
                              onClick={() => moveReel(g.reel!.id, -1)}
                            />
                            <IconButton
                              icon="down"
                              label={w.later(title)}
                              disabled={at === day.script.length - 1}
                              onClick={() => moveReel(g.reel!.id, 1)}
                            />
                          </span>
                        )}
                      </div>
                    )}
                    {g.sets.map((set) => (
                      <div key={set.key}>
                        {day.sort === "place" && (
                          <p className="w-set">
                            {[
                              set.light
                                ? all.write.light[set.light as "lamp"]
                                : all.write.day.anyLight,
                              set.lens ? all.write.mm(set.lens) : all.write.day.anyLens,
                            ].join(", ")}
                          </p>
                        )}
                        <ol className="sd-list">{set.shots.map(row)}</ol>
                      </div>
                    ))}
                  </section>
                );
              })}
            </>
          ) : (
            <Stateful
              title={w.noReels}
              act={
                <Button look="main" onClick={() => setWin({ what: "reels" })}>
                  {w.pick}
                </Button>
              }
            >
              {w.noReelsLead}
            </Stateful>
          )}
        </div>
      </main>
      <aside className="side" aria-label={w.facts}>
        <Around day={day} brand={brand} open={setWin} />
      </aside>
      {win?.what === "facts" && <FactsWindow day={day} onClose={() => setWin(null)} />}
      {win?.what === "reels" && <ReelsWindow day={day} onClose={() => setWin(null)} />}
      {win?.what === "thing" && (
        <ThingWindow day={day} kind={win.kind} thing={win.thing} onClose={() => setWin(null)} />
      )}
    </div>
  );
}

function Around({
  day,
  brand,
  open,
}: {
  day: Day;
  brand: (id?: string | null) => string;
  open: (w: Win) => void;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.shoots;
  const lang = useLang();
  const of = (kind: ThingKind) => day.things.filter((t) => t.kind === kind);
  const head = (title: string, add?: [label: string, go: () => void]) => (
    <div className="side-h">
      <h2 className="h2">{title}</h2>
      {add && <IconButton icon="plus" label={add[0]} onClick={add[1]} />}
    </div>
  );
  const adding = (kind: "who" | "slot" | "gear" | "bring"): [string, () => void] => [
    w.add[kind],
    () => open({ what: "thing", kind }),
  ];
  const map = mapOf(day);
  const cost = shares(day);
  const ticks = (kind: "gear" | "bring") => (
    <ul className="sd-things">
      {of(kind).map((t) => (
        <li key={t.id} className="sd-tick">
          <input
            type="checkbox"
            aria-label={w.packed(t.text!)}
            checked={!!t.ok}
            onChange={(e) => putThing(store, day.id, { ...t, ok: e.target.checked }, t, false)}
          />
          <button
            type="button"
            className={t.ok ? "ok" : ""}
            onClick={() => open({ what: "thing", kind, thing: t })}
          >
            <Said>{t.text!}</Said>
            {t.brand && <span className="mt"> {brand(t.brand)}</span>}
          </button>
        </li>
      ))}
    </ul>
  );
  return (
    <>
      <section>
        <div className="side-h">
          <h2 className="h2">{w.facts}</h2>
          <Button onClick={() => open({ what: "facts" })}>{w.edit}</Button>
        </div>
        <div className="sh">
          <b>{calendarDay(day.day, lang)}</b>
          {day.at && <span>{w.hours(day.at, day.until ?? "")}</span>}
          {day.place && <Said>{day.place}</Said>}
          {day.address && <Said className="mt">{day.address}</Said>}
          {map && (
            <a href={map} target="_blank" rel="noreferrer">
              {w.openMap}
            </a>
          )}
          {day.note && <Said className="mt sd-lines">{day.note}</Said>}
        </div>
      </section>
      <section>
        {head(w.who, adding("who"))}
        <ul className="sd-things">
          {of("who").map((t) => (
            <li key={t.id}>
              <button type="button" onClick={() => open({ what: "thing", kind: "who", thing: t })}>
                <Said>{t.name!}</Said>
                <span className="mt">{[t.role, t.at].filter(Boolean).join(", ")}</span>
              </button>
              {t.phone && (
                <a
                  href={whatsapp(t.phone)}
                  target="_blank"
                  rel="noreferrer"
                  aria-label={w.whatsapp(t.name!)}
                >
                  WhatsApp
                </a>
              )}
            </li>
          ))}
        </ul>
      </section>
      <section>
        {head(w.slot, adding("slot"))}
        <ul className="sd-things">
          {[...of("slot")]
            .sort((a, b) => a.at!.localeCompare(b.at!))
            .map((t) => (
              <li key={t.id}>
                <button
                  type="button"
                  onClick={() => open({ what: "thing", kind: "slot", thing: t })}
                >
                  <span>
                    <time>{t.at}</time> <Said>{t.text || brand(t.brand)}</Said>
                  </span>
                  {t.text && t.brand && <span className="mt">{brand(t.brand)}</span>}
                </button>
              </li>
            ))}
        </ul>
      </section>
      <section>
        {head(w.gear, adding("gear"))}
        {ticks("gear")}
      </section>
      <section>
        {head(w.bring, adding("bring"))}
        {ticks("bring")}
      </section>
      {day.told.length > 0 && <Told day={day} brand={brand} />}
      <section>
        {head(w.cost, [w.addCost, () => open({ what: "thing", kind: "cost" })])}
        {of("cost").length ? (
          <>
            <ul className="sd-things">
              {of("cost").map((t) => (
                <li key={t.id}>
                  <button
                    type="button"
                    onClick={() => open({ what: "thing", kind: "cost", thing: t })}
                  >
                    <Said>{t.label!}</Said>
                    {t.brand && <span className="mt">{brand(t.brand)}</span>}
                  </button>
                  <span className="sd-num">{dinars(t.amount!, lang)}</span>
                </li>
              ))}
              <li className="sd-total">
                <b>{w.total}</b>
                <b className="sd-num">{dinars(cost.total, lang)}</b>
              </li>
              {day.brands.length > 1 &&
                cost.by.map((x) => (
                  <li key={x.brand} className="mt">
                    <bdi>{brand(x.brand)}</bdi>
                    <span className="sd-num">{dinars(x.amount, lang)}</span>
                  </li>
                ))}
            </ul>
            {day.brands.length > 1 && (
              <div className="seg" role="group" aria-label={w.split.label}>
                {(["even", "reels"] as const).map((x) => (
                  <button
                    key={x}
                    type="button"
                    aria-pressed={day.split === x}
                    onClick={() =>
                      x !== day.split &&
                      dayPress(
                        store,
                        day.id,
                        "day",
                        { split: x },
                        { what: "day", data: { split: day.split } },
                      )
                    }
                  >
                    {w.split[x]}
                  </button>
                ))}
              </div>
            )}
          </>
        ) : (
          <p className="mt">{w.noCost}</p>
        )}
      </section>
      <Crew day={day} />
    </>
  );
}

/** What each client has on their page now. Nothing here reaches them without a press. */
function Told({ day, brand }: { day: Day; brand: (id: string) => string }) {
  const { store } = useApp();
  const w = useWords().shoots;
  const lang = useLang();
  const place = [day.place, day.address].filter(Boolean).join(", ").slice(0, 200);
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.told}</h2>
      </div>
      <ul className="sd-told">
        {day.told.map((t) => {
          const at = day.things.find((x) => x.kind === "slot" && x.brand === t.brand)?.at ?? day.at;
          const mine = day.things
            .filter((x) => x.kind === "bring" && x.brand === t.brand)
            .map((x) => x.text!);
          const now = t.shoot;
          const same =
            !!now &&
            now.day === day.day &&
            (now.at ?? null) === (at ?? null) &&
            now.place === place &&
            mine.every((x) => now.ready.includes(x));
          const give = () => {
            const ready = [...new Set([...(now?.ready ?? []), ...mine])];
            const { id } = store.press("shoot", t.month, { day: day.day, at, place, ready });
            store.say("shoot", undefined, () => void store.press("undo", id, { shoot: now }));
          };
          return (
            <li key={t.month}>
              <b>
                <bdi>{brand(t.brand)}</bdi>
              </b>
              <span className="mt">
                {!now
                  ? w.toldNone
                  : same
                    ? w.toldYes
                    : `${w.toldOld} ${calendarDay(now.day, lang)}${now.at ? `, ${now.at}` : ""}.`}
              </span>
              {!t.open && <span className="mt">{w.noDeposit}</span>}
              {!same && <Button onClick={give}>{w.tell(brand(t.brand))}</Button>}
            </li>
          );
        })}
      </ul>
      <p className="mt">{w.tellHint}</p>
    </section>
  );
}

const LETTERS = "abcdefghjkmnpqrstuvwxyz23456789";
const newCode = () =>
  [...crypto.getRandomValues(new Uint32Array(24))].map((n) => LETTERS[n % LETTERS.length]).join("");

function Crew({ day }: { day: Day }) {
  const { store } = useApp();
  const w = useWords().shoots;
  const lang = useLang();
  const [copied, setCopied] = useState(false);
  const link = `${location.origin}/call/${day.code}`;
  const set = (code: string | null, toast?: string) =>
    dayPress(
      store,
      day.id,
      "day_link",
      { code },
      { what: "day_link", data: { code: day.code } },
      toast,
    );
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.crew}</h2>
      </div>
      <p className="mt">{w.crewLead}</p>
      {day.code ? (
        <div className="sd-crew">
          <a href={link} target="_blank" rel="noreferrer" className="sd-link">
            {link.replace(/^https?:\/\//, "")}
          </a>
          <Button
            onClick={() =>
              void navigator.clipboard
                .writeText(link)
                .then(() => setCopied(true))
                .catch(() => {})
            }
          >
            {copied ? w.crewCopied : w.crewCopy}
          </Button>
          <a
            className="btn"
            href={`https://wa.me/?text=${encodeURIComponent(w.crewText(calendarDay(day.day, lang, true), link))}`}
            target="_blank"
            rel="noreferrer"
          >
            {w.crewSend}
          </a>
          <Button look="quiet" onClick={() => set(null, "crewOffNow")}>
            {w.crewOff}
          </Button>
        </div>
      ) : (
        <Button onClick={() => set(newCode())}>{w.crewMake}</Button>
      )}
    </section>
  );
}
