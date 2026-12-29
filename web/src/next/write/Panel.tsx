import { useState, type ReactNode } from "react";
import type { About } from "../data/types";
import { TextSelection } from "prosemirror-state";
import { Button, Icon, Ring, Said, stageOf } from "../base/pieces";
import { useLang, useWords } from "../words";
import { CAMERAS, LENSES, LIGHTS, SIZES, formatsOf } from "./formats";
import { Still } from "./Still";
import { cursorLine, cursorReel, setAbout, setReel, setWords, useDesk } from "./desk";
import { lasts, mmss, timeline, type PageLine } from "./page";
import { findLine, findReel, lineAttrs, pageOf, plain, reelAttrs } from "./schema";

export type Tab = "design" | "refs" | "day" | "month";

function Part({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="w-part" role="group" aria-label={label}>
      <span className="w-label">{label}</span>
      {children}
    </div>
  );
}
function One<T extends string | number>({
  label,
  of,
  value,
  name,
  set,
}: {
  label: string;
  of: readonly T[];
  value?: T;
  name: (x: T) => string;
  set: (x: T | undefined) => void;
}) {
  return (
    <Part label={label}>
      <div className="seg">
        {of.map((x) => (
          <button
            key={x}
            type="button"
            aria-pressed={x === value}
            onMouseDown={(e) => e.preventDefault()}
            onClick={() => set(x === value ? undefined : x)}
          >
            {name(x)}
          </button>
        ))}
      </div>
    </Part>
  );
}

/** Names on a line: a place, people, things. What was used elsewhere in the month is offered. */
function Names({
  label,
  now,
  known,
  set,
  single,
}: {
  label: string;
  now: string[];
  known: string[];
  set: (x: string[]) => void;
  single?: boolean;
}) {
  const w = useWords().write;
  const [text, setText] = useState("");
  const add = (x: string) => {
    const name = x.trim();
    if (name && !now.includes(name)) set(single ? [name] : [...now, name]);
    setText("");
  };
  const list = `known ${label}`.replace(/\W+/g, "-");
  return (
    <Part label={label}>
      {now.length > 0 && (
        <div className="w-names">
          {now.map((x) => (
            <span key={x}>
              <Said>{x}</Said>
              <button
                type="button"
                aria-label={w.removeIt(x)}
                onClick={() => set(now.filter((y) => y !== x))}
              >
                <Icon name="x" />
              </button>
            </span>
          ))}
        </div>
      )}
      <form
        onSubmit={(e) => {
          e.preventDefault();
          add(text);
        }}
      >
        <input
          className="input"
          dir="auto"
          list={list}
          value={text}
          placeholder={w.add}
          aria-label={`${w.add}, ${label}`}
          onChange={(e) =>
            known.includes(e.target.value) ? add(e.target.value) : setText(e.target.value)
          }
          onBlur={() => add(text)}
        />
        <datalist id={list}>
          {known
            .filter((x) => !now.includes(x))
            .map((x) => (
              <option key={x} value={x} />
            ))}
        </datalist>
      </form>
    </Part>
  );
}

export function Design() {
  const lang = useLang();
  const { store, state, view, still } = useDesk();
  const all = useWords();
  const w = all.write;
  const id = cursorLine(state);
  const reel = findReel(state.doc, cursorReel(state));
  if (!reel) return null;
  const f = findLine(state.doc, id);
  const page = pageOf(reel.node);
  const a = reelAttrs(reel.node);
  const format = formatsOf(lang).find((x) => x.id === a.format);
  if (!f)
    return (
      <>
        <h2 className="w-h">
          <Said>{page[0]!.text.trim() || w.untitled}</Said>
        </h2>
        <p className="mt">{format ? format.why : w.pick}</p>
        {format && (
          <>
            <Part label={w.kind.sound}>{format.sound}</Part>
            <Part label={w.kills}>{format.kills}</Part>
            <Part label={w.onSet}>{format.set}</Part>
          </>
        )}
        <Part label={w.code}>
          <input
            className="input"
            aria-label={w.code}
            maxLength={14}
            disabled={still}
            value={a.code ?? ""}
            onChange={(e) => setReel(view, a.id, { code: e.target.value.toUpperCase() || null })}
          />
        </Part>
      </>
    );
  const { kind, about } = lineAttrs(f.node);
  const line = id!;
  const text = plain(f.node);
  const set = (part: Partial<About>) => setAbout(view, line, part);
  const book = (kind: string) =>
    (store.home()?.book ?? []).filter((x) => x.kind === kind).map((x) => x.name);
  const everywhere = (pick: (a: About) => string[], kind: string) => {
    const out = new Set<string>(book(kind));
    state.doc.forEach((r) =>
      pageOf(r).forEach((l: PageLine) => pick(l.about).forEach((x) => out.add(x))),
    );
    return [...out].sort();
  };
  const block = timeline(page).blocks.find((b) => b.see === line);
  const timed = kind === "see" && a.kind === "reel" && block;
  const lead = (() => {
    if (timed)
      return `${mmss(block.start)}, ${w.seconds(Math.round(block.sec * 10) / 10)}${block.short ? `. ${w.tooLong(block.short)}` : ""}`;
    if (!text.trim()) return w.nothing;
    if (kind === "say" || kind === "hook") {
      const said = text.match(/[\p{L}\p{M}\p{N}’']+/gu)?.length ?? 0;
      return w.saidIn(
        said,
        w.seconds(Math.round(lasts({ id: line, kind, text, about }) * 10) / 10),
      );
    }
    if (kind === "idea") return w.ideaTip;
    if (kind === "note") return w.noteTip;
    return `${w.letters(text.length)}.${kind === "screen" && text.length > 32 ? ` ${w.letterLong}` : ""}`;
  })();
  return (
    <fieldset disabled={still} className="w-design">
      <h2 className="w-h">{(kind === "see" && about.beat) || w.kind[kind]}</h2>
      <p className="mt">{lead}</p>
      {about.dir && <p className="w-dir">{about.dir}</p>}
      {kind === "see" && (
        <>
          <One
            label={w.size.label}
            of={SIZES}
            value={about.size as "wide"}
            name={(x) => w.size[x]}
            set={(size) => set({ size })}
          />
          <One
            label={w.lens}
            of={LENSES}
            value={about.lens as 24}
            name={String}
            set={(lens) => set({ lens })}
          />
          <One
            label={w.cam.label}
            of={CAMERAS}
            value={about.cam as "locked"}
            name={(x) => w.cam[x]}
            set={(cam) => set({ cam })}
          />
          <One
            label={w.light.label}
            of={LIGHTS}
            value={about.light as "lamp"}
            name={(x) => w.light[x]}
            set={(light) => set({ light })}
          />
          {timed && (
            <Part label={w.length}>
              <div className="w-row">
                <Button
                  aria-label={w.shorter}
                  onClick={() => set({ sec: Math.max(0.5, half(block.sec) - 0.5) })}
                >
                  –
                </Button>
                <b className="w-sec">{w.seconds(half(block.sec))}</b>
                <Button aria-label={w.longer} onClick={() => set({ sec: half(block.sec) + 0.5 })}>
                  +
                </Button>
                {about.sec && (
                  <Button look="quiet" onClick={() => set({ sec: undefined })}>
                    {w.byWords}
                  </Button>
                )}
              </div>
            </Part>
          )}
          <Names
            key={`${line} where`}
            label={w.where}
            single
            now={about.where ? [about.where] : []}
            known={everywhere((x) => (x.where ? [x.where] : []), "place")}
            set={([where]) => set({ where })}
          />
          <Names
            key={`${line} who`}
            label={w.who}
            now={about.who ?? []}
            known={everywhere((x) => x.who ?? [], "person")}
            set={(who) => set({ who })}
          />
          <Names
            key={`${line} bring`}
            label={w.bring}
            now={about.bring ?? []}
            known={everywhere((x) => x.bring ?? [], "gear")}
            set={(bring) => set({ bring })}
          />
          <Part label={all.take.still}>
            <Still
              key={line}
              reel={a.id}
              file={about.still}
              name={text.trim().slice(0, 60) || w.kind.see}
              still={still}
              set={(file) => set({ still: file })}
            />
          </Part>
          <One
            label={w.onDay}
            of={["must", "nice"] as const}
            value={about.nice ? "nice" : "must"}
            name={(x) => w[x]}
            set={(x) => set({ nice: x === "nice" || (x === undefined && !about.nice) })}
          />
        </>
      )}
      {kind !== "see" && kind !== "note" && (
        <Part label={w.versions}>
          {about.alts?.map((x, i) => (
            <button
              key={i}
              type="button"
              className="w-alt"
              title={w.useThis}
              onClick={() => {
                const rest = about
                  .alts!.map((y, k) => (k === i ? text : y))
                  .filter((y) => y.trim());
                setWords(view, line, x, { alts: rest.length ? rest : undefined });
              }}
            >
              <Said>{x}</Said>
            </button>
          ))}
          <Button
            disabled={!text.trim()}
            onClick={() => setWords(view, line, "", { alts: [text, ...(about.alts ?? [])] })}
          >
            {w.another}
          </Button>
          <p className="mt">{w.versionsLead}</p>
        </Part>
      )}
    </fieldset>
  );
}
const half = (n: number) => Math.round(n * 2) / 2;

/** The day, from the lines: by place, then by light and lens, so the set-up changes as few times as possible. */
export function Day() {
  const { state, month } = useDesk();
  const w = useWords().write;
  const [late, setLate] = useState(false);
  interface Shot {
    id: string;
    see: string;
    say: string[];
    about: About;
    reel: string;
    yes: boolean;
  }
  const places = new Map<string, Map<string, Shot[]>>();
  let nice = 0;
  state.doc.forEach((r) => {
    const { id, kind } = reelAttrs(r);
    if (kind === "carousel") return;
    const page = pageOf(r);
    const now = month.reels.find((x) => x.id === id);
    let where = "";
    page.forEach((l, i) => {
      if (l.kind !== "see") return;
      where = l.about.where ?? where;
      if (!l.text.trim()) return;
      if (l.about.nice) nice++;
      if (late && l.about.nice) return;
      const next = page.findIndex((x, k) => k > i && x.kind === "see");
      const say = page
        .slice(i + 1, next < 0 ? undefined : next)
        .filter((x) => x.kind === "say" && x.text.trim());
      const set = [
        l.about.light ? w.light[l.about.light as "lamp"] : w.day.anyLight,
        l.about.lens ? w.mm(l.about.lens) : w.day.anyLens,
      ].join(", ");
      const sets = places.get(where) ?? new Map<string, Shot[]>();
      places.set(
        where,
        sets.set(set, [
          ...(sets.get(set) ?? []),
          {
            id: l.id,
            see: l.text,
            say: say.map((x) => x.text),
            about: l.about,
            reel: page[0]!.text.trim() || w.untitled,
            yes: !!now && now.step !== "idea" && now.step !== "script",
          },
        ]),
      );
    });
  });
  const all = [...places.values()].flatMap((s) => [...s.values()]);
  const shots = all.reduce((a, s) => a + s.length, 0);
  if (!shots && !nice) return <p className="mt">{w.day.empty}</p>;
  const min = shots * 4 + all.length * 8 + places.size * 15;
  const time =
    min < 60 ? `${min} min` : `${Math.floor(min / 60)} h ${String(min % 60).padStart(2, "0")}`;
  return (
    <>
      <h2 className="w-h">{w.tabs.day}</h2>
      <p className="mt">{w.day.lead(shots, all.length, time)}</p>
      {nice > 0 && (
        <Button className="w-late" look={late ? "main" : "plain"} onClick={() => setLate(!late)}>
          {late ? w.day.full : w.day.late}
        </Button>
      )}
      {[...places].map(([where, sets]) => {
        const lines = [...sets.values()].flat();
        const who = [...new Set(lines.flatMap((x) => x.about.who ?? []))];
        const bring = [...new Set(lines.flatMap((x) => x.about.bring ?? []))];
        return (
          <section key={where}>
            <h3 className="h2">
              <Said>{where || w.day.noPlace}</Said>
            </h3>
            {who.length > 0 && <p className="mt">{w.day.with(who.join(", "))}</p>}
            {bring.length > 0 && <p className="mt">{w.day.bring(bring.join(", "))}</p>}
            {[...sets].map(([set, list]) => (
              <div key={set}>
                <p className="w-set">{set}</p>
                {list.map((x) => (
                  <div className="w-shot" key={x.id}>
                    <b>
                      <Said>{x.see}</Said>
                    </b>
                    {x.say.map((t, i) => (
                      <Said key={i}>{t}</Said>
                    ))}
                    <span className="mt">
                      {[
                        x.reel,
                        x.about.size && w.size[x.about.size as "wide"],
                        x.about.nice && w.nice.toLowerCase(),
                        !x.yes && w.day.noYes,
                      ]
                        .filter(Boolean)
                        .join(", ")}
                    </span>
                  </div>
                ))}
              </div>
            ))}
          </section>
        );
      })}
      <p className="mt">{w.day.guess}</p>
    </>
  );
}

/** Every reel of the month in one look, and a way to each. */
export function Reels() {
  const { state, view, month } = useDesk();
  const w = useWords().write;
  const known = new Map(month.reels.map((r) => [r.id, r]));
  const list: ReactNode[] = [];
  state.doc.forEach((node, pos, i) => {
    const { id } = reelAttrs(node);
    const r = known.get(id);
    const go = () => {
      const title = pos + 2 + node.child(0).content.size;
      view.dispatch(view.state.tr.setSelection(TextSelection.create(view.state.doc, title)));
      view.focus();
      (view.nodeDOM(pos) as HTMLElement | null)?.scrollIntoView({ block: "start" });
    };
    list.push(
      <li key={id}>
        <button type="button" onClick={go}>
          <Ring stage={r ? stageOf(r) : "draft"} />
          <Said>{node.child(0).textContent.trim() || `${w.untitled} ${i + 1}`}</Said>
        </button>
      </li>,
    );
  });
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.reels}</h2>
      </div>
      <ul className="w-list">{list}</ul>
    </section>
  );
}
