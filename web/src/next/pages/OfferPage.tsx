import { useCallback, useEffect, useRef, useState, type FormEvent } from "react";
import { fingerprint, newSecret } from "../data/secret";
import { Offline, Refused } from "../data/wire";
import { useApp } from "../base/context";
import { Bad, Button, Field, Languages, Logo, Said, Waiting } from "../base/pieces";
import { writeTo } from "../base/studio";
import { dinars, keepKey, keyFor } from "../offer/address";
import { Form } from "../offer/Form";
import type { Page } from "../offer/links";
import type { Answers } from "../offer/questions";
import { Sheets } from "../offer/Sheets";
import { setLang, useLang, useWords, type Lang } from "../words";
import { Alone } from "./App";
import { useNo } from "./no";
import { useTitle } from "./title";

interface Shown {
  closed?: true;
  name: string;
  lang: Lang;
  title: string;
  file: string;
  pages: Page[];
  price: number;
  deposit: number;
  yes: boolean;
  mine: boolean;
  who: string | null;
  pay: string | null;
  paid: boolean;
  /** Their answers, on the device that said yes. */
  form?: Answers;
  form_done?: boolean;
}

/** What a lead opens: the document, and what comes after it, until their month. No account, no password. */
export function OfferPage({ code }: { code: string }) {
  const { store } = useApp();
  const w = useWords();
  const p = w.lead;
  const lang = useLang();
  const no = useNo();
  const [offer, setOffer] = useState<Shown | "gone" | "offline">();
  const [files, setFiles] = useState<string[]>([]);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const [form, setForm] = useState({ name: "", phone: "", email: "" });
  // After the yes the questions take the document's place. Both stay one press away.
  const [side, setSide] = useState<"form" | "doc" | null>(null);
  const top = useRef<HTMLDivElement>(null);
  const steps = useRef<HTMLElement>(null);
  const spoke = useRef(false);
  const said = useRef(false);
  useTitle(typeof offer === "object" ? offer.name : undefined);

  const look = useCallback(async () => {
    const secret = keyFor(code);
    const p_hash = secret ? await fingerprint(secret) : null;
    try {
      const x = await store.wire.call<Shown>("lead_offer", { p_code: code, p_hash });
      if (x.mine) {
        const { form, done } = await store.wire.call<{ form: Answers; done: boolean }>(
          "form_read",
          {
            p_code: code,
            p_hash,
          },
        );
        Object.assign(x, { form, form_done: done });
      }
      if (!spoke.current) setLang(x.lang);
      if (!x.closed && !spoke.current) {
        const name = `${x.name} x Gecko.pdf`.replace(/[^\p{L}\p{N} ._-]/gu, " ");
        setFiles(
          await Promise.all([
            store.wire.file(`${x.file}/document.pdf`, name),
            ...x.pages.map((_, i) => store.wire.file(`${x.file}/${i + 1}`)),
          ]),
        );
      }
      spoke.current = true;
      setOffer(x);
      if (!said.current && !x.closed) {
        said.current = true;
        store.wire.call("lead_seen", { p_code: code }).catch(() => {}); // a count, nothing else
      }
    } catch (e) {
      if (e instanceof Refused) setOffer("gone");
      else setOffer((had) => (typeof had === "object" ? had : "offline"));
    }
  }, [store, code]);
  const save = useCallback(
    async (p_data: Answers, p_done: boolean) => {
      const secret = keyFor(code);
      const p_hash = secret ? await fingerprint(secret) : null;
      return store.wire.call("form_save", { p_code: code, p_hash, p_data, p_done });
    },
    [store, code],
  );
  // A proposal made before links were kept with its pages: they are read out of the document itself.
  const without = typeof offer === "object" && !offer.closed && !offer.pages.some((x) => x.links);
  const [original] = files;
  const [found, setFound] = useState<Page["links"][]>();
  useEffect(() => {
    if (!without || !original) return;
    let on = true;
    import("../offer/pdf")
      .then(({ linksIn }) => linksIn(original))
      .then((all) => on && setFound(all))
      .catch(() => {}); // the document still reads, and the PDF itself can be kept
    return () => void (on = false);
  }, [without, original]);
  useEffect(() => {
    void look();
    // Back from the bank's app, or the next morning: the page shows where things stand now.
    const back = () => document.visibilityState === "visible" && void look();
    document.addEventListener("visibilitychange", back);
    window.addEventListener("online", back);
    return () => {
      document.removeEventListener("visibilitychange", back);
      window.removeEventListener("online", back);
    };
  }, [look]);

  // The button at the bottom of a phone leads to the steps, and goes once they are on the screen.
  const [there, setThere] = useState(false);
  const shown = typeof offer === "object" && !offer.closed;
  useEffect(() => {
    if (!shown || !steps.current || typeof IntersectionObserver === "undefined") return;
    const eye = new IntersectionObserver(([e]) => setThere(!!e?.isIntersecting));
    eye.observe(steps.current);
    return () => eye.disconnect();
  }, [shown]);

  if (!offer) return <Waiting />;
  if (offer === "offline")
    return (
      <Alone wide>
        <h1 className="h1">{w.no.offline}</h1>
        <div className="acts">
          <Button tall onClick={() => void look()}>
            {p.again}
          </Button>
        </div>
      </Alone>
    );
  const ask = (
    <a
      className="btn"
      href={writeTo(p.question(typeof offer === "object" ? offer.name : ""))}
      target="_blank"
      rel="noreferrer"
    >
      {p.ask}
    </a>
  );
  if (offer === "gone" || offer.closed)
    return (
      <Alone wide>
        <h1 className="h1">{offer === "gone" ? p.goneTitle : p.closedTitle}</h1>
        <p className="lead">{offer === "gone" ? p.gone : p.closed}</p>
        <div className="acts">{ask}</div>
      </Alone>
    );

  const yes = async (e: FormEvent) => {
    e.preventDefault();
    if (!form.name.trim()) return setBad(p.needsName);
    if (form.phone.replace(/\D/g, "").length < 8) return setBad(p.needsPhone);
    if (form.email.trim() && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(form.email.trim()))
      return setBad(p.badEmail);
    setBusy(true);
    setBad("");
    // Kept before it is sent: if the answer gets lost, the same device asks again with the same key.
    const secret = keyFor(code) ?? newSecret();
    keepKey(code, secret);
    try {
      await store.wire.call("lead_yes", {
        p_code: code,
        p_id: crypto.randomUUID(),
        p_hash: await fingerprint(secret),
        p_data: form,
      });
    } catch (error) {
      setBad(no(error));
    }
    await look();
    setBusy(false);
    top.current?.scrollIntoView?.({ behavior: "smooth", block: "start" });
  };
  const open = async () => {
    const secret = keyFor(code);
    if (!secret) return;
    setBusy(true);
    setBad("");
    try {
      await store.wire.openLink(secret);
      location.assign("/next/");
    } catch (error) {
      const used = error instanceof Refused && error.code === "link_used";
      const later = error instanceof Refused && error.code === "not_ready";
      if (used) location.assign("/next/"); // opened before, on this same device: they are already in
      setBad(later ? w.open.notYet : error instanceof Offline ? w.no.offline : no(error));
      setBusy(false);
    }
  };
  const down = offer.deposit > 0;
  const { yes: agreed, mine: own, paid } = offer;
  const list = [
    { key: "read", name: p.read, done: agreed, here: !agreed },
    { key: "agree", name: p.agree, done: agreed, here: !agreed },
    ...(own
      ? [{ key: "form", name: w.form.step, done: !!offer.form_done, here: !offer.form_done }]
      : []),
    ...(down ? [{ key: "deposit", name: p.deposit, done: paid, here: agreed && !paid }] : []),
    { key: "month", name: p.month, done: false, here: paid || (agreed && !down) },
  ];
  const shows = own ? (side ?? "form") : "doc";
  const turn = (to: "form" | "doc") => {
    setSide(to);
    top.current?.scrollIntoView?.({ block: "start" });
  };
  return (
    <div className="ld">
      <header className="ld-top">
        <Logo />
        <span className="sp" />
        {ask}
        <Languages />
      </header>
      <main>
        <div className="ld-doc" ref={top}>
          {own && (
            <div className="seg ld-two" role="group" aria-label={p.next}>
              {(["form", "doc"] as const).map((x) => (
                <button key={x} type="button" aria-pressed={shows === x} onClick={() => turn(x)}>
                  {x === "form" ? w.form.tab : w.form.doc}
                </button>
              ))}
            </div>
          )}
          {/* Stays there while the document is read: what they were writing is still in front of them after. */}
          {own && (
            <div hidden={shows !== "form"}>
              <Form
                code={code}
                save={save}
                start={offer.form ?? {}}
                done={!!offer.form_done}
                onDone={() => void look()}
              />
            </div>
          )}
          {shows === "doc" && (
            <>
              <h1 className="h1 big">
                <Said>{offer.title}</Said>
              </h1>
              <p className="lead">
                <Said>{p.forYou(offer.name)}</Said>
              </p>
              <Sheets
                pages={offer.pages.map((x, i) => (x.links ? x : { ...x, links: found?.[i] }))}
                files={files}
              />
            </>
          )}
        </div>
        <section className="ld-next" ref={steps} aria-label={p.next}>
          <h2 className="h1">{p.next}</h2>
          <ol>
            {list.map(({ key, name, done, here }) => {
              return (
                <li key={key} className={done ? "done" : here ? "here" : undefined}>
                  <h3>
                    {name}
                    {done && <span className="sr">, {p.done}</span>}
                  </h3>
                  {key === "agree" && !offer.yes && (
                    <form onSubmit={(e) => void yes(e)} noValidate>
                      <p className="mt">
                        {p.agreeLead(offer.price ? dinars(offer.price, lang) : "")}
                      </p>
                      <Field
                        label={p.yourName}
                        autoComplete="name"
                        maxLength={120}
                        value={form.name}
                        onChange={(e) => setForm({ ...form, name: e.target.value })}
                      />
                      <Field
                        label={p.phone}
                        type="tel"
                        autoComplete="tel"
                        maxLength={40}
                        value={form.phone}
                        onChange={(e) => setForm({ ...form, phone: e.target.value })}
                      />
                      <Field
                        label={p.email}
                        type="email"
                        autoComplete="email"
                        maxLength={200}
                        value={form.email}
                        onChange={(e) => setForm({ ...form, email: e.target.value })}
                      />
                      {bad && <Bad>{bad}</Bad>}
                      <Button type="submit" look="main" tall disabled={busy}>
                        {busy ? p.sending : p.yes}
                      </Button>
                    </form>
                  )}
                  {key === "agree" && offer.yes && (
                    <p className="mt">{offer.mine ? p.thanks(offer.who ?? "") : p.somebody}</p>
                  )}
                  {key === "form" && (
                    <>
                      <p className="mt">{done ? w.form.stepDone : w.form.stepLead}</p>
                      <Button onClick={() => turn("form")}>{w.form.stepGo}</Button>
                    </>
                  )}
                  {key === "deposit" && (
                    <>
                      <p className="mt">
                        {offer.deposit < offer.price
                          ? p.depositLead(
                              dinars(offer.deposit, lang),
                              dinars(offer.price - offer.deposit, lang),
                            )
                          : p.fullLead(dinars(offer.deposit, lang))}
                      </p>
                      {offer.yes && !offer.paid && offer.mine && (
                        <>
                          {offer.pay && (
                            <p className="ld-pay" dir="auto">
                              {offer.pay}
                            </p>
                          )}
                          <p className="mt">{p.waiting}</p>
                        </>
                      )}
                    </>
                  )}
                  {key === "month" && (
                    <>
                      <p className="mt">{offer.paid ? p.monthReady : p.monthLead}</p>
                      {offer.paid &&
                        (offer.mine ? (
                          <>
                            {bad && <Bad>{bad}</Bad>}
                            <Button look="main" tall disabled={busy} onClick={() => void open()}>
                              {busy ? w.open.going : w.open.go}
                            </Button>
                          </>
                        ) : (
                          <p className="mt">{p.otherDevice}</p>
                        ))}
                    </>
                  )}
                </li>
              );
            })}
          </ol>
        </section>
      </main>
      {!offer.yes && (
        <div className={`ld-stick${there ? " off" : ""}`}>
          <Button
            look="main"
            tall
            onClick={() => steps.current?.scrollIntoView({ behavior: "smooth", block: "start" })}
          >
            {p.next}
          </Button>
        </div>
      )}
    </div>
  );
}
