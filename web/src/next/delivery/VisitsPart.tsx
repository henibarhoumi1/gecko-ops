import { useState } from "react";
import { Button, Joined, Said } from "../base/pieces";
import { useAsked } from "../leads/leads";
import { useLang, useWords } from "../words";
import {
  clock,
  lasting,
  moment,
  type Delivery,
  type Look,
  type Visit,
  type Visits,
} from "./delivery";

const FIRST = 5;

/** The two lines that say it all: how often it was opened, and how many videos were played. */
export function SeenLine({ of: x, big }: { of: Delivery; big?: boolean }) {
  const d = useWords().delivery;
  const lang = useLang();
  const videos = x.files.filter((f) => f.kind === "video" && !f.gone).length;
  const look = big ? "dv-seen" : "mt";
  // A preview whose database doesn't count yet.
  if (!x.seen) return null;
  if (!x.seen.last) return <span className={look}>{d.notOpened}</span>;
  return (
    <>
      <span className={look}>{d.opened(x.seen.n, moment(x.seen.last, lang))}</span>
      {videos > 0 && <span className={look}>{d.watched(x.seen.watched, videos)}</span>}
    </>
  );
}

/** Everything that is known of the visits: in all, one by one, and thing by thing. */
export function VisitsPart({ one }: { one: Delivery }) {
  const d = useWords().delivery;
  const lang = useLang();
  const { value } = useAsked<Visits>("next_delivery_visits", { p_id: one.id });
  const [all, setAll] = useState(false);
  if (!one.seen) return null;
  const list = value?.list ?? [];
  return (
    <section className="dv-v">
      <h2 className="h2">{d.visits}</h2>
      <SeenLine of={one} big />
      {value && value.n > 0 && (
        <p className="mt">
          <Joined
            of={[
              d.inAll(lasting(value.stay)),
              !value.unsure && value.devices > 0 && d.devices(value.devices),
            ]}
          />
        </p>
      )}
      {one.seen.from && <p className="mt">{d.from(moment(one.seen.from, lang))}</p>}
      <p className="mt">{d.notOurs}</p>
      {list.length > 0 && (
        <>
          <h3>{d.eachVisit}</h3>
          <ul className="list">
            {(all ? list : list.slice(0, FIRST)).map((v) => (
              <OneVisit key={v.id} v={v} one={one} />
            ))}
          </ul>
          {!all && list.length > FIRST && (
            <Button look="quiet" onClick={() => setAll(true)}>
              {d.allVisits(list.length)}
            </Button>
          )}
          <h3>{d.eachThing}</h3>
          <Things one={one} items={value!.items} />
        </>
      )}
    </section>
  );
}

function OneVisit({ v, one }: { v: Visit; one: Delivery }) {
  const d = useWords().delivery;
  const lang = useLang();
  const name = useName(one);
  const { kind, system, browser, model, w, h } = v.device;
  const NAMES: Record<string, string> = { iOS: "iPhone", iPadOS: "iPad", macOS: "Mac" };
  const what =
    NAMES[system] ?? (model || [kind && d.device[kind], system].filter(Boolean).join(" "));
  return (
    <li>
      <b>{moment(v.at, lang)}</b>
      <span className="mt">
        <Joined
          of={[what, model && system, browser || d.device.inApp, w > 0 && d.device.screen(w, h)]}
        />
      </span>
      <span className="mt">
        <Joined of={[d.stayed(lasting(v.stay)), v.nth > 0 && d.nth(v.nth)]} />
      </span>
      {v.looks.length ? (
        <ul>
          {v.looks.map((l) => (
            <li key={l.item}>
              <time>{clock(l.first)}</time>
              <span>
                <Said>{name(l, l.title)}</Said>
                <Did l={l} />
              </span>
            </li>
          ))}
        </ul>
      ) : (
        <span className="mt">{d.onlyLooked}</span>
      )}
    </li>
  );
}

/** Everything on the page, in its order, also what nobody touched. */
function Things({ one, items }: { one: Delivery; items: Look[] }) {
  const d = useWords().delivery;
  const lang = useLang();
  const name = useName(one);
  const on = one.files.filter((f) => !f.gone);
  const rows: { item: string; kind: Look["kind"]; title: string }[] = [
    ...(["video", "ad", "invoice"] as const).flatMap((kind) =>
      on.filter((f) => f.kind === kind).map((f) => ({ item: f.id, kind, title: f.title })),
    ),
    ...(one.broll ? [{ item: "broll", kind: "broll" as const, title: "" }] : []),
    ...(one.finals && one.paid_at ? [{ item: "finals", kind: "finals" as const, title: "" }] : []),
  ];
  return (
    <ul className="dv-things">
      {rows.map((r) => {
        const l = items.find((x) => x.item === r.item);
        return (
          <li key={r.item}>
            <span>
              <Said>{name(r, r.title)}</Said>
              {l ? (
                <Did l={l} last={moment(l.last, lang)} />
              ) : (
                <span className="mt">{d.notYet}</span>
              )}
            </span>
          </li>
        );
      })}
    </ul>
  );
}

/** What was done with it, in a few words. */
function Did({ l, last }: { l: Look; last?: string }) {
  const d = useWords().delivery;
  const words =
    l.kind !== "video"
      ? [d.openedIt(l.n)]
      : !l.n
        ? [d.neverStarted]
        : [d.played(l.n), d.part(l.part), d.playedFor(lasting(l.sec))];
  return (
    <span className="mt">
      <Joined of={[...words, last && l.n > 1 ? d.lastOn(last) : last]} />
    </span>
  );
}

function useName(one: Delivery) {
  const w = useWords();
  const d = w.delivery;
  const videos = one.files.filter((f) => f.kind === "video" && !f.gone);
  return (x: { item: string; kind: Look["kind"] }, title: string) =>
    title ||
    (x.kind === "video" ? w.final.video(videos.findIndex((v) => v.id === x.item) + 1) : d[x.kind]);
}
