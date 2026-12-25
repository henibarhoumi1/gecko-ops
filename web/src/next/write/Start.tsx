import { useState } from "react";
import type { Node } from "prosemirror-model";
import { Button, Said, Window } from "../base/pieces";
import { useWords } from "../words";
import { FITS, FORMATS, lay, lengthOf, type Format } from "./formats";
import { mmss, type ReelKind } from "./page";
import { lineNode, reelNode, titleNode } from "./schema";

const fromFormat = (f: Format, full: boolean): Node =>
  reelNode(
    { format: f.id, seconds: lengthOf(f) },
    titleNode(full ? f.of : ""),
    lay(f, full).map(([kind, text, about]) => lineNode(kind, text, about)),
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
  const format = FORMATS.find((f) => f.id === at);
  const list = FORMATS.filter(
    (f) => (fit === "all" || f.fits.includes(fit)) && (!faceless || /none/i.test(f.faces)),
  );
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
