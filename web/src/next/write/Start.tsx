import { useState } from "react";
import type { Node } from "prosemirror-model";
import { Button, Said, Window } from "../base/pieces";
import { useLang, useWords } from "../words";
import { useApp } from "../base/context";
import type { Formats, OwnFormat } from "../studio/formats";
import { typical } from "../studio/results";
import { dropThing, useList } from "../studio/things";
import { FACELESS, FITS, formatsOf, lay, lengthOf, type Format } from "./formats";
import { mmss, type ReelKind } from "./page";
import { lineNode, reelNode, titleNode } from "./schema";

const fromFormat = (f: Format, full: boolean): Node =>
  reelNode(
    { format: f.id, seconds: lengthOf(f) },
    titleNode(full ? f.of : ""),
    lay(f, full).map(([kind, text, about]) => lineNode(kind, text, about)),
  );

const fromOwn = (f: OwnFormat): Node =>
  reelNode(
    { format: f.id, seconds: f.seconds ?? null, kind: f.reel_kind ?? "reel" },
    titleNode(),
    f.lines.map((l) => lineNode(l.kind, l.text ?? "", l.about ?? {})),
  );

/** Two ways to begin: an empty page, or one of our formats with its directions waiting for words. */
export function Start({
  onClose,
  onStart,
  still,
}: {
  onClose: () => void;
  onStart: (reel: Node) => void;
  still: boolean;
}) {
  const w = useWords().write;
  const all = useWords();
  const [at, setAt] = useState<string>("reel");
  const [fit, setFit] = useState<string>("all");
  const [faceless, setFaceless] = useState(false);
  const lang = useLang();
  const { store } = useApp();
  const { list: ours } = useList<Formats>("formats");
  const twelve = formatsOf(lang);
  const format = twelve.find((f) => f.id === at);
  const own = ours?.items.find((f) => f.id === at);
  const list = twelve.filter(
    (f) => (fit === "all" || f.fits.includes(fit)) && (!faceless || FACELESS.has(f.id)),
  );
  // What it did for the reels that used it, and always how many they were.
  const did = (id: string) => {
    const views = ours?.did[id];
    if (!views?.length) return null;
    const n = typical(views).toLocaleString(lang === "fr" ? "fr-FR" : "en-GB");
    return <span className="mt">{all.take.did(n, views.length)}</span>;
  };
  const scratch: [ReelKind, string, string][] = [
    ["reel", w.scratch, w.scratchLead],
    ["carousel", w.carousel, w.carouselLead],
    ["photos", w.photos, w.photosLead],
  ];
  const plain = (kind: ReelKind) =>
    onStart(
      kind === "carousel"
        ? reelNode({ kind }, titleNode(), [
            lineNode("idea", "", { dir: w.ideaTip }),
            ...w.slides.map((dir) => lineNode("slide", "", { dir })),
            lineNode("caption", "", { dir: w.about.caption }),
          ])
        : reelNode({ kind }, titleNode()),
    );
  return (
    <Window title={w.start} onClose={onClose} still={still} wide>
      <div className="lib">
        <div className="lib-l">
          {scratch.map(([kind, name, lead], i) => (
            <button
              key={kind}
              type="button"
              className="lib-i"
              onClick={() => plain(kind)}
              data-first={i ? undefined : ""}
            >
              <b>{name}</b>
              <span>{lead}</span>
            </button>
          ))}
          <h3 className="h2">{w.format}</h3>
          <div className="seg">
            {["all", ...FITS].map((x) => (
              <button key={x} type="button" aria-pressed={x === fit} onClick={() => setFit(x)}>
                {x === "all" ? w.all : w.fits[x as "food"]}
              </button>
            ))}
            <button type="button" aria-pressed={faceless} onClick={() => setFaceless(!faceless)}>
              {w.noFaces}
            </button>
          </div>
          {list.map((f) => (
            <button
              key={f.id}
              type="button"
              className="lib-i"
              aria-pressed={f.id === at}
              onClick={() => setAt(f.id)}
              onDoubleClick={() => onStart(fromFormat(f, false))}
            >
              <b>{f.name}</b>
              <em>{w.seconds(lengthOf(f))}</em>
              <span>{f.line}</span>
              {did(f.id)}
            </button>
          ))}
          {!!ours?.items.length && <h3 className="h2">{all.take.own}</h3>}
          {ours?.items.map((f) => (
            <button
              key={f.id}
              type="button"
              className="lib-i"
              aria-pressed={f.id === at}
              onClick={() => setAt(f.id)}
              onDoubleClick={() => onStart(fromOwn(f))}
            >
              <b>
                <Said>{f.name}</Said>
              </b>
              {f.seconds && <em>{w.seconds(f.seconds)}</em>}
              {f.line && <Said>{f.line}</Said>}
              {did(f.id)}
            </button>
          ))}
        </div>
        {format ? (
          <div className="lib-r">
            <div className="lib-b">
              <h3 className="h1">{format.name}</h3>
              <p className="lead">{format.line}</p>
              <p className="mt">{format.why}</p>
              <div className="w-time" aria-hidden="true">
                {format.beats.map((b) => (
                  <span key={b.name} style={{ flexGrow: b.sec }}>
                    <span>{b.name}</span>
                  </span>
                ))}
              </div>
              <dl>
                {(
                  [
                    [w.waysIn, format.hooks.join(" ")],
                    [w.kind.sound, format.sound],
                    [w.onSet, format.set],
                    [w.kills, format.kills],
                  ] as const
                ).map(([k, v]) => (
                  <div key={k}>
                    <dt>{k}</dt>
                    <dd>{v}</dd>
                  </div>
                ))}
              </dl>
              <div className="lib-t">
                <span />
                <span>{w.direction}</span>
                <span>{w.writtenFor(format.of)}</span>
              </div>
              {format.beats.map((b, i) => (
                <div className="lib-t" key={b.name}>
                  <span>{mmss(format.beats.slice(0, i).reduce((a, x) => a + x.sec, 0))}</span>
                  <div>
                    <b>{b.name}</b>
                    <p>{b.see}</p>
                    {b.say && <p className="mt">{w.voiceIs(b.say)}</p>}
                    {b.text && <p className="mt">{w.screenIs(b.text)}</p>}
                    <p className="mt">
                      {[
                        w.size[b.shot.size as "wide"],
                        w.mm(b.shot.lens!),
                        w.cam[b.shot.cam as "locked"],
                        w.light[b.shot.light as "lamp"],
                      ].join(", ")}
                    </p>
                  </div>
                  <div>
                    <p>{b.ex.see}</p>
                    {b.ex.say && (
                      <p>
                        <Said>{b.ex.say}</Said>
                      </p>
                    )}
                    {b.ex.text && (
                      <p>
                        <b>
                          <Said>{b.ex.text}</Said>
                        </b>
                      </p>
                    )}
                  </div>
                </div>
              ))}
            </div>
            <div className="lib-e">
              <Button look="main" onClick={() => onStart(fromFormat(format, false))}>
                {w.use}
              </Button>
              <Button onClick={() => onStart(fromFormat(format, true))}>{w.example}</Button>
              <span className="mt">{w.free}</span>
            </div>
          </div>
        ) : own ? (
          <div className="lib-r">
            <div className="lib-b">
              <h3 className="h1">
                <Said>{own.name}</Said>
              </h3>
              {own.line && (
                <p className="lead">
                  <Said>{own.line}</Said>
                </p>
              )}
              {own.why && (
                <p className="mt">
                  <Said>{own.why}</Said>
                </p>
              )}
              {own.lines.map((l, i) => (
                <div className="lib-t" key={i}>
                  <span>{w.kind[l.kind]}</span>
                  <div>
                    <Said>{l.about?.dir ?? l.about?.beat ?? ""}</Said>
                  </div>
                  <div>
                    <Said>{l.text ?? ""}</Said>
                  </div>
                </div>
              ))}
            </div>
            <div className="lib-e">
              <Button look="main" onClick={() => onStart(fromOwn(own))}>
                {w.use}
              </Button>
              <Button look="quiet" onClick={() => (dropThing(store, own, own.name), setAt("reel"))}>
                {all.take.ownDrop}
              </Button>
              <span className="mt">{w.free}</span>
            </div>
          </div>
        ) : (
          <div className="lib-r lib-0">
            <p className="lead">{w.formatLead}</p>
            <p className="mt">{all.write.free}</p>
          </div>
        )}
      </div>
    </Window>
  );
}
