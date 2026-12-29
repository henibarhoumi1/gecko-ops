import { useCallback, useEffect, useRef, useState } from "react";
import { Offline, Refused } from "../data/wire";
import { useApp } from "../base/context";
import { Button, Icon, Languages, Logo, Said, Waiting, Window } from "../base/pieces";
import { writeTo } from "../base/studio";
import { fullDay, type Final, type Shown } from "../delivery/delivery";
import { dinars } from "../offer/address";
import { setLang, useLang, useWords } from "../words";
import { Alone } from "./App";
import { useTitle } from "./title";

type Seen = Shown & { url: string; picture?: string };
type Ready = Omit<Final, "files"> & { files: Seen[] };

/** What a client opens at the end: everything to watch, what is paid, and the final files once it is. Nothing here asks them anything. */
export function DeliveryPage({ code }: { code: string }) {
  const { store } = useApp();
  const w = useWords();
  const f = w.final;
  const lang = useLang();
  const [all, setAll] = useState<Ready | "gone" | "offline">();
  const [watching, setWatching] = useState<string | null>(null);
  const spoke = useRef(false);
  useTitle(typeof all === "object" ? all.title || f.title : undefined);

  const look = useCallback(async () => {
    try {
      const x = await store.wire.call<Final>("lead_delivery", { p_code: code });
      const at = (path: string) => store.wire.file(path, undefined, "deliveries");
      const files = await Promise.all(
        x.files.map(async (v) => ({
          ...v,
          url: await at(v.file),
          picture: v.still ? await at(v.still) : undefined,
        })),
      );
      if (!spoke.current) setLang(x.lang);
      spoke.current = true;
      setAll((had) => {
        // The same file keeps the address it has: a video that plays goes on playing.
        const kept = typeof had === "object" ? had.files : [];
        return {
          ...x,
          files: files.map((v) => {
            const same = kept.find((k) => k.id === v.id && k.file === v.file);
            return same ? { ...v, url: same.url, picture: same.picture } : v;
          }),
        };
      });
    } catch (e) {
      if (e instanceof Refused) setAll("gone");
      else if (e instanceof Offline) setAll((had) => (typeof had === "object" ? had : "offline"));
      else throw e;
    }
  }, [store, code]);
  useEffect(() => {
    void look().catch(() => setAll("offline"));
    // Paid while the page was open on their phone: it shows it as they come back.
    const back = () => {
      if (document.visibilityState === "visible") void look().catch(() => {});
    };
    document.addEventListener("visibilitychange", back);
    window.addEventListener("online", back);
    return () => {
      document.removeEventListener("visibilitychange", back);
      window.removeEventListener("online", back);
    };
  }, [look]);

  if (!all) return <Waiting />;
  const ask = (
    <a
      className="btn"
      href={writeTo(f.question(typeof all === "object" ? all.name : ""))}
      target="_blank"
      rel="noreferrer"
    >
      {w.lead.ask}
    </a>
  );
  if (all === "offline")
    return (
      <Alone wide>
        <h1 className="h1">{w.no.offline}</h1>
        <div className="acts">
          <Button tall onClick={() => void look()}>
            {w.lead.again}
          </Button>
        </div>
      </Alone>
    );
  if (all === "gone")
    return (
      <Alone wide>
        <h1 className="h1">{f.goneTitle}</h1>
        <p className="lead">{w.lead.gone}</p>
        <div className="acts">{ask}</div>
      </Alone>
    );

  const videos = all.files.filter((v) => v.kind === "video");
  const ads = all.files.filter((v) => v.kind === "ad");
  const invoice = all.files.find((v) => v.kind === "invoice");
  const nameOf = (v: Seen) => v.title || f.video(videos.indexOf(v) + 1);
  const at = videos.findIndex((v) => v.id === watching);
  const now = videos[at];
  const money = all.due > 0 || all.had > 0;
  return (
    <div className="ld dl">
      <header className="ld-top">
        <Logo />
        <span className="sp" />
        {ask}
        <Languages />
      </header>
      <main>
        <h1 className="h1 big">
          <Said>{all.title || f.title}</Said>
        </h1>
        <p className="lead">
          <Said>{f.forYou(all.name)}</Said>
        </p>
        {!all.files.length && !all.broll && <p className="lead">{f.empty}</p>}

        {videos.length > 0 && (
          <section>
            <h2 className="h1">
              {f.videos} <span className="dl-n">{videos.length}</span>
            </h2>
            <ul className="dl-all">
              {videos.map((v) => (
                <li key={v.id}>
                  <button
                    type="button"
                    aria-label={f.watch(nameOf(v))}
                    onClick={() => setWatching(v.id)}
                  >
                    <span className="dl-pic">
                      {v.picture ? (
                        <img src={v.picture} alt="" loading="lazy" draggable={false} />
                      ) : null}
                      <span className="dl-play">
                        <Icon name="film" />
                      </span>
                    </span>
                    <Said>{nameOf(v)}</Said>
                  </button>
                </li>
              ))}
            </ul>
          </section>
        )}

        {ads.length > 0 && (
          <section>
            <h2 className="h1">{f.ad}</h2>
            {ads.map((v) => (
              <a
                key={v.id}
                className="dl-ad"
                href={v.url}
                target="_blank"
                rel="noreferrer"
                aria-label={f.adOpen}
              >
                <img
                  src={v.url}
                  alt={v.title || f.ad}
                  loading="lazy"
                  {...(v.w > 0 && { width: v.w, height: v.h })}
                />
              </a>
            ))}
          </section>
        )}

        <div className="dl-rest">
          {all.broll && (
            <section className="dl-card">
              <h2 className="h1">{f.broll}</h2>
              <p className="mt">{f.brollLead}</p>
              <a className="btn tall" href={all.broll} target="_blank" rel="noreferrer">
                {f.brollGo}
              </a>
            </section>
          )}
          {(invoice || money) && (
            <section className="dl-card">
              <h2 className="h1">{f.invoice}</h2>
              {money && (
                <dl>
                  {all.had > 0 && (
                    <div>
                      <dt>{f.had(all.had_on ? fullDay(all.had_on, lang) : "")}</dt>
                      <dd>{dinars(all.had, lang)}</dd>
                    </div>
                  )}
                  {all.due > 0 && !all.paid && (
                    <div className="now">
                      <dt>{f.due}</dt>
                      <dd>{dinars(all.due, lang)}</dd>
                    </div>
                  )}
                </dl>
              )}
              {all.paid && <p>{f.settled}</p>}
              {invoice && (
                <a className="btn tall" href={invoice.url} target="_blank" rel="noreferrer">
                  {f.invoiceGo}
                </a>
              )}
            </section>
          )}
          <section className={`dl-card${all.paid ? " open" : ""}`}>
            <h2 className="h1">{f.finals}</h2>
            {!all.paid ? (
              <p className="dl-shut">{f.finalsShut}</p>
            ) : all.finals ? (
              <a className="btn main tall" href={all.finals} target="_blank" rel="noreferrer">
                {f.finalsGo}
              </a>
            ) : (
              <p className="mt">{f.finalsSoon}</p>
            )}
          </section>
        </div>
      </main>
      {now && (
        <Window title={nameOf(now)} onClose={() => setWatching(null)}>
          {/* To watch: no button to keep it, no menu that offers one. */}
          <video
            key={now.id}
            className="dl-video"
            src={now.url}
            poster={now.picture}
            controls
            autoPlay
            playsInline
            disablePictureInPicture
            controlsList="nodownload noremoteplayback"
            onContextMenu={(e) => e.preventDefault()}
            {...(now.w > 0 && { style: { aspectRatio: `${now.w} / ${now.h}` } })}
          />
          <div className="dl-turn">
            <Button disabled={at === 0} onClick={() => setWatching(videos[at - 1]!.id)}>
              {f.before}
            </Button>
            <span className="mt">{f.nth(at + 1, videos.length)}</span>
            <Button
              disabled={at === videos.length - 1}
              onClick={() => setWatching(videos[at + 1]!.id)}
            >
              {f.after}
            </Button>
          </div>
        </Window>
      )}
    </div>
  );
}
