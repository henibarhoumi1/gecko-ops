import { useRef, useState, type FormEvent, type ReactNode } from "react";
import { Link, Navigate, useNavigate, useParams } from "react-router-dom";
import { originFor } from "@/lib/hosts";
import { useApp } from "../base/context";
import {
  Bad,
  Button,
  Choice,
  Field,
  Icon,
  IconButton,
  Said,
  Stateful,
  Waiting,
  Window,
} from "../base/pieces";
import {
  MOST,
  ROOM,
  inOrder,
  kindOf,
  sizeOf,
  type AllDeliveries,
  type Delivery,
  type Kept,
} from "../delivery/delivery";
import { Auto } from "../delivery/Auto";
import { SeenLine, VisitsPart } from "../delivery/VisitsPart";
import { useUploads } from "../delivery/uploads";
import { useAsked } from "../leads/leads";
import { codeFor, dinars, offerPath } from "../offer/address";
import { useLang, useWords, type Lang } from "../words";
import { useNo } from "./no";
import { useTitle } from "./title";

/** Every delivery there is. Money and final files: the founder's alone. */
export function Deliveries() {
  const { store } = useApp();
  const w = useWords();
  const d = w.delivery;
  const [adding, setAdding] = useState(false);
  const { value, trouble, again } = useAsked<AllDeliveries>("next_deliveries");
  useTitle(d.title);
  if (store.home()?.me?.role !== "founder") return <Navigate to="/" replace />;
  const add = (look: "main" | "plain") => (
    <Button look={look} onClick={() => setAdding(true)}>
      <Icon name="plus" />
      {d.new}
    </Button>
  );
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{d.title}</b>
        </span>
      </header>
      <main className="page">
        <div className="page-in">
          {!value ? (
            <NotYet trouble={trouble} again={again} />
          ) : !value.list.length ? (
            <Stateful title={d.emptyTitle} act={add("main")}>
              {d.empty}
            </Stateful>
          ) : (
            <>
              <div className="head">
                <h1 className="h1">{d.title}</h1>
                {add("plain")}
              </div>
              <ul className="list">
                {value.list.map((x) => (
                  <li key={x.id} className="of">
                    <div>
                      <b>
                        <Said>{x.name}</Said>
                      </b>
                      <span className="mt">
                        {d.of(x.files.filter((f) => f.kind === "video" && !f.gone).length)},{" "}
                        {x.closed ? d.shutNow : x.paid_at ? d.paid : d.notPaid}
                      </span>
                      <SeenLine of={x} />
                    </div>
                    <Link className="btn" to={`/deliveries/${x.id}`}>
                      {d.open}
                      <span className="sr"> {x.name}</span>
                    </Link>
                  </li>
                ))}
              </ul>
            </>
          )}
        </div>
      </main>
      {adding && <NewDelivery onClose={() => setAdding(false)} />}
    </div>
  );
}

function NotYet({ trouble, again }: { trouble?: string; again: () => Promise<void> }) {
  const w = useWords();
  if (!trouble) return <Waiting />;
  return (
    <Stateful
      title={trouble === "offline" ? w.no.offline : (w.no[trouble as "broken"] ?? w.no.broken)}
      act={<Button onClick={() => void again()}>{w.states.again}</Button>}
    >
      {w.delivery.empty}
    </Stateful>
  );
}

function NewDelivery({ onClose }: { onClose: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const d = w.delivery;
  const no = useNo();
  const go = useNavigate();
  const [id] = useState(() => crypto.randomUUID());
  const [name, setName] = useState("");
  const [lang, setLang] = useState<Lang>("fr");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const make = async (e: FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return setBad(w.newMonth.needsBrand);
    setBusy(true);
    setBad("");
    try {
      await store.wire.call("next_delivery_save", {
        p_id: id,
        p_data: { name: name.trim(), lang, code: codeFor(name, 10) },
      });
      void go(`/deliveries/${id}`);
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  };
  return (
    <Window title={d.new} onClose={onClose}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void make(e)}>
        <Field
          label={d.forWhom}
          data-first
          maxLength={160}
          autoComplete="off"
          value={name}
          onChange={(e) => setName(e.target.value)}
        />
        <Choice
          label={d.lang}
          value={lang}
          onPick={setLang}
          options={[
            { value: "fr", label: w.lang.fr },
            { value: "en", label: w.lang.en },
          ]}
        />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <Button type="submit" look="main" disabled={busy}>
            {d.make}
          </Button>
        </div>
      </form>
    </Window>
  );
}

/** One delivery from inside: drop everything, paste two links, and say when the money is here. */
export function DeliveryDesk() {
  const { store } = useApp();
  const w = useWords();
  const { id = "" } = useParams();
  const { value, trouble, again } = useAsked<AllDeliveries>("next_deliveries");
  const one = value?.list.find((x) => x.id === id);
  useTitle(one?.name ?? w.delivery.title);
  if (store.home()?.me?.role !== "founder") return <Navigate to="/" replace />;
  if (value && !one) return <Navigate to="/deliveries" replace />;
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <Link to="/deliveries">{w.delivery.title}</Link>
          {one && (
            <>
              <em>/</em>
              <b>
                <bdi>{one.name}</bdi>
              </b>
            </>
          )}
        </span>
      </header>
      <main className="page">
        <div className="page-in dv">
          {one ? (
            <Desk key={one.id} one={one} used={value!.used} again={again} />
          ) : (
            <NotYet trouble={trouble} again={again} />
          )}
        </div>
      </main>
    </div>
  );
}

function Desk({
  one,
  used,
  again,
}: {
  one: Delivery;
  used: number | null;
  again: () => Promise<void>;
}) {
  const { store } = useApp();
  const w = useWords();
  const d = w.delivery;
  const lang = useLang();
  const no = useNo();
  const [bad, setBad] = useState<string[]>([]);
  const [over, setOver] = useState(false);
  const [copied, setCopied] = useState(false);
  const [clearing, setClearing] = useState(false);
  const [busy, setBusy] = useState(false);
  const pick = useRef<HTMLInputElement>(null);
  const up = useUploads(store.wire, one.id, again);

  const link = originFor("client") + offerPath(one.code);
  const shown = one.files.filter((f) => !f.gone);
  const off = one.files.filter((f) => f.gone);
  const videos = shown.filter((f) => f.kind === "video");
  const waiting = up.list
    .filter((j) => j.state !== "up" && j.state !== "cantPlay")
    .reduce((n, j) => n + j.size, 0);
  const left = used === null ? null : Math.max(0, ROOM - used - waiting);

  /** One press on the server, and the page as it stands after it. */
  const say = async (work: () => Promise<unknown>) => {
    setBusy(true);
    setBad([]);
    try {
      await work();
    } catch (e) {
      setBad([no(e)]);
    }
    await again();
    setBusy(false);
  };
  const save = async (p_data: Record<string, unknown>) => {
    await store.wire.call("next_delivery_save", { p_id: one.id, p_data });
    await again();
  };
  const file = (f: Kept, p_data: Record<string, unknown>) =>
    store.wire.call("next_delivery_file", { p_id: f.id, p_data });
  const take = (dropped: File[]) => {
    const wrong = dropped.flatMap((f) =>
      !kindOf(f.name) ? [d.wrongKind(f.name)] : f.size > MOST ? [d.tooBig(f.name)] : [],
    );
    const good = inOrder(dropped.filter((f) => kindOf(f.name) && f.size <= MOST));
    const needs = good.reduce((n, f) => n + f.size, 0);
    if (left !== null && needs > left)
      return setBad([...wrong, d.noRoom(sizeOf(needs, lang), sizeOf(left, lang))]);
    setBad(wrong);
    if (good.length) up.add(good, Math.max(0, ...one.files.map((f) => f.pos)) + up.list.length + 1);
  };
  const move = (from: number, to: number) => {
    const next = [...videos];
    next.splice(to, 0, ...next.splice(from, 1));
    void say(() =>
      Promise.all(next.map((f, i) => (f.pos === i + 1 ? null : file(f, { pos: i + 1 })))),
    );
  };
  const drop = (f: Kept) =>
    void say(async () => {
      await file(f, { gone: true });
      store.say("delivery_off", f.title, () => void say(() => file(f, { gone: false })));
    });
  const paid = (p_done: boolean) =>
    void say(async () => {
      await store.wire.call("next_delivery_paid", { p_id: one.id, p_done });
      store.say(p_done ? "delivery_paid" : "delivery_unpaid", one.name, () => paid(!p_done));
    });
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(link);
      setCopied(true);
    } catch {
      setCopied(false); // the link stands there to be selected
    }
  };
  const isLink = (v: string) => (!v || /^https:\/\/[^\s.]+\.[^\s]+$/i.test(v) ? "" : d.notLink);
  const number = (v: string) => Number(v.trim().replace(/\s/g, "").replace(",", "."));
  const isSum = (v: string) => (number(v) >= 0 ? "" : d.notNumber);
  const part = (
    title: string,
    none: string,
    files: Kept[],
    row: (f: Kept, i: number) => ReactNode,
  ) => (
    <section>
      <h2 className="h2">{title}</h2>
      {files.length ? <ul className="list">{files.map(row)}</ul> : <p className="mt">{none}</p>}
    </section>
  );
  const plain = (f: Kept) => (
    <li key={f.id} className="dv-f">
      <Still file={f} />
      <span className="dv-t">
        <Said>{f.title || (f.kind === "invoice" ? d.invoice : d.ad)}</Said>
        <span className="mt">
          {sizeOf(f.size, lang)}
          {f.kind === "invoice" && `. ${d.invoiceOne}`}
        </span>
      </span>
      <Button look="quiet" disabled={busy} onClick={() => drop(f)}>
        {d.takeOff}
      </Button>
    </li>
  );
  const done = up.list.filter((j) => j.state === "up").length;
  return (
    <div
      onDragOver={(e) => (e.preventDefault(), setOver(true))}
      onDragLeave={() => setOver(false)}
      onDrop={(e) => {
        e.preventDefault();
        setOver(false);
        take([...e.dataTransfer.files]);
      }}
    >
      <h1 className="h1">
        <Said>{one.name}</Said>
      </h1>

      <section>
        <h2 className="h2">{d.link}</h2>
        {one.closed ? (
          <p className="mt">{d.shutNow}</p>
        ) : (
          <>
            <p className="mt">{d.linkLead}</p>
            <p className="offer-link">
              <a href={offerPath(one.code)} target="_blank" rel="noreferrer" title={d.see}>
                {link.replace(/^https?:\/\//, "")}
              </a>
              <Button onClick={() => void copy()}>{copied ? d.copied : d.copy}</Button>
            </p>
          </>
        )}
        <p className="dv-acts">
          {!one.closed && (
            <a className="btn" href={offerPath(one.code)} target="_blank" rel="noreferrer">
              {d.see}
            </a>
          )}
          <Button
            look="quiet"
            disabled={busy}
            onClick={() => void say(() => save({ closed: !one.closed }))}
          >
            {one.closed ? d.reopen : d.shut}
          </Button>
        </p>
      </section>

      <VisitsPart one={one} />

      <section>
        <h2 className="h2">{d.files}</h2>
        <input
          ref={pick}
          type="file"
          multiple
          hidden
          accept="video/mp4,video/quicktime,video/webm,image/jpeg,image/png,image/webp,application/pdf"
          aria-label={d.choose}
          onChange={(e) => {
            take([...(e.target.files ?? [])]);
            e.target.value = "";
          }}
        />
        <button
          type="button"
          className={`dropper${over ? " over" : ""}`}
          onClick={() => pick.current?.click()}
        >
          <b>{d.drop}</b>
          <span className="mt">{d.dropLead}</span>
          {left !== null && <span className="mt">{d.room(sizeOf(left, lang))}</span>}
        </button>
        {bad.map((b) => (
          <Bad key={b}>{b}</Bad>
        ))}
        {up.list.length > 0 && (
          <>
            <p className="dv-go" role="status">
              {up.busy ? d.going(done, up.list.length) : done === up.list.length ? d.allUp : null}
            </p>
            <progress max={up.list.length} value={done} aria-label={d.files} />
            <ul className="list">
              {up.list
                .filter((j) => j.state !== "up")
                .map((j) => (
                  <li key={j.id} className="dv-f">
                    <span className="dv-t">
                      <Said>{j.name}</Said>
                      <span className="mt">
                        {j.state === "cantPlay" ? d.cantPlay(j.name) : d[j.state as "waits"]}
                      </span>
                    </span>
                    {j.state === "failed" && (
                      <Button onClick={() => up.retry(j.id)}>{d.retry}</Button>
                    )}
                    {(j.state === "failed" || j.state === "cantPlay") && (
                      <Button look="quiet" onClick={() => up.forget(j.id)}>
                        {d.forget}
                      </Button>
                    )}
                  </li>
                ))}
            </ul>
          </>
        )}
      </section>

      {part(
        videos.length ? `${d.previews}, ${videos.length}` : d.previews,
        d.previewsNone,
        videos,
        (f, i) => (
          <li key={f.id} className="dv-f">
            <Still file={f} />
            <Auto
              label={d.name}
              bare
              value={f.title}
              maxLength={200}
              onSave={async (title) => {
                await file(f, { title });
                await again();
              }}
            />
            <span className="mt dv-s">{sizeOf(f.size, lang)}</span>
            <span className="dv-m">
              <button
                type="button"
                className="ib"
                aria-label={`${d.up}, ${f.title}`}
                disabled={busy || i === 0}
                onClick={() => move(i, i - 1)}
              >
                <span className="dv-up">
                  <Icon name="left" />
                </span>
              </button>
              <button
                type="button"
                className="ib"
                aria-label={`${d.down}, ${f.title}`}
                disabled={busy || i === videos.length - 1}
                onClick={() => move(i, i + 1)}
              >
                <span className="dv-up">
                  <Icon name="right" />
                </span>
              </button>
              <IconButton
                icon="x"
                label={`${d.takeOff}, ${f.title}`}
                disabled={busy}
                onClick={() => drop(f)}
              />
            </span>
          </li>
        ),
      )}
      {part(
        d.ad,
        d.adNone,
        shown.filter((f) => f.kind === "ad"),
        plain,
      )}
      {part(
        d.invoice,
        d.invoiceNone,
        shown.filter((f) => f.kind === "invoice"),
        plain,
      )}
      {off.length > 0 && (
        <p className="dv-off mt">
          {d.aside(
            off.length,
            sizeOf(
              off.reduce((n, f) => n + f.size, 0),
              lang,
            ),
          )}{" "}
          <Button look="quiet" onClick={() => setClearing(true)}>
            {d.empties}
          </Button>
        </p>
      )}

      <section className="dv-form">
        <h2 className="h2">{d.links}</h2>
        <Auto
          label={d.broll}
          type="url"
          inputMode="url"
          placeholder={d.brollHint}
          value={one.broll}
          check={isLink}
          onSave={(broll) => save({ broll })}
        />
        <Auto
          label={d.finals}
          type="url"
          inputMode="url"
          placeholder={d.finalsHint}
          value={one.finals}
          check={isLink}
          onSave={(finals) => save({ finals })}
        />
        <p className="mt">{one.paid_at ? d.finalsOpen : d.finalsShut}</p>
      </section>

      <section className="dv-form">
        <h2 className="h2">{d.money}</h2>
        <div className="dv-sums">
          <Auto
            label={d.due}
            inputMode="decimal"
            value={one.due ? String(one.due) : ""}
            check={isSum}
            onSave={(v) => save({ due: number(v) })}
          />
          <Auto
            label={d.had}
            inputMode="decimal"
            value={one.had ? String(one.had) : ""}
            check={isSum}
            onSave={(v) => save({ had: number(v) })}
          />
          <Auto
            label={d.hadOn}
            type="date"
            value={one.had_on ?? ""}
            onSave={(had_on) => save({ had_on })}
          />
        </div>
        <p className="dv-acts">
          {one.paid_at ? (
            <>
              <b>{d.paid}</b>
              <Button disabled={busy} onClick={() => paid(false)}>
                {d.notAfterAll}
              </Button>
            </>
          ) : (
            <Button look="main" disabled={busy} onClick={() => paid(true)}>
              {d.arrived}
              {one.due > 0 && `, ${dinars(one.due, lang)}`}
            </Button>
          )}
        </p>
      </section>

      {clearing && (
        <Window title={d.emptiesTitle} onClose={() => setClearing(false)}>
          <ul className="dv-names">
            {off.map((f) => (
              <li key={f.id}>
                <Said>{f.title || (f.kind === "invoice" ? d.invoice : d.ad)}</Said>
              </li>
            ))}
          </ul>
          <p className="lead">{d.emptiesLead}</p>
          <div className="win-end">
            <Button
              look="main"
              disabled={busy}
              onClick={() => {
                setClearing(false);
                void say(async () => {
                  await store.wire.take(off.flatMap((f) => [f.file, f.still].filter(Boolean)));
                  await store.wire.call("next_delivery_emptied", { p_id: one.id });
                });
              }}
            >
              {d.empties}
            </Button>
          </div>
        </Window>
      )}
    </div>
  );
}

/** A small picture of a file, so a wrong one is seen at a glance. */
function Still({ file }: { file: Kept }) {
  const { store } = useApp();
  const path = file.still || (file.kind === "ad" ? file.file : "");
  const [url, setUrl] = useState<string>();
  const asked = useRef("");
  if (path && asked.current !== path) {
    asked.current = path;
    void store.wire.show(`deliveries/${path}`).then(setUrl, () => {});
  }
  return (
    <span className="dv-i">
      {url ? (
        <img src={url} alt="" loading="lazy" />
      ) : (
        <Icon name={file.kind === "invoice" ? "docs" : "film"} />
      )}
    </span>
  );
}
