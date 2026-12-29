import { useEffect, useMemo, useRef, useState, type KeyboardEvent } from "react";
import { useNavigate } from "react-router-dom";
import type { Paper } from "../data/types";
import { useApp } from "../base/context";
import { Said, Window } from "../base/pieces";
import { PAGES, isOn } from "../studio/cast";
import { useAsked, type Leads } from "../leads/leads";
import type { Tasks } from "../studio/tasks";
import { useList, type Book } from "../studio/things";
import { calendarDay, monthName, useLang, useWords } from "../words";
import { mayRun } from "./Team";

interface Way {
  key: string;
  group: string;
  name: string;
  about?: string;
  to: string;
}
const plain = (s: string) =>
  s
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase();

/** One box that knows where everything is. Everything it shows is a page you may open anyway. */
export function Box({ onClose }: { onClose: () => void }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.box;
  const lang = useLang();
  const go = useNavigate();
  const home = store.home()!;
  const boss = mayRun(home.me);
  const { value: leads } = useAsked<Leads>(boss ? "next_leads" : null);
  const { value: papers } = useAsked<Paper[]>(boss ? "next_papers" : null);
  const { list: tasks } = useList<Tasks>("tasks");
  const { list: book } = useList<Book>("book", boss);
  const [text, setText] = useState("");
  const [at, setAt] = useState(0);
  const list = useRef<HTMLUListElement>(null);

  const ways = useMemo<Way[]>(() => {
    const brand = (id: string | null) => home.brands.find((b) => b.id === id)?.name ?? "";
    const page = (to: string, name: string): Way => ({ key: to, group: w.pages, name, to });
    return [
      page("/", all.today.title),
      page("/calendar", all.calendar.title),
      page("/tasks", all.tasks.title),
      page("/months", all.nav.months),
      page("/post", all.post.menu),
      ...(boss
        ? [
            page("/brands", all.brands.title),
            page("/leads", all.leads.title),
            page("/sell", all.offer.sell),
            page("/docs", all.shelf.title),
            page("/shoots", all.shoots.title),
            ...PAGES.map((p) => page(`/book/${p}`, all.cast.pages[p])),
            page("/results", all.results.title),
            page("/finance", all.finance.title),
            page("/settings", all.set.title),
          ]
        : []),
      ...(boss ? home.brands : []).map((b) => ({
        ...{ key: `brand ${b.id}`, group: w.brands, name: b.name, to: `/brands/${b.id}` },
      })),
      ...home.months.map((m) => ({
        ...{ key: `month ${m.id}`, group: w.months, to: `/months/${m.id}` },
        name: `${brand(m.brand)}, ${monthName(m.name, lang, true)}`,
      })),
      ...home.months.flatMap((m) =>
        m.reels
          .filter((r) => r.title.trim())
          .map((r) => ({
            ...{ key: `reel ${r.id}`, group: w.reels, name: r.title.trim() },
            ...{ about: brand(m.brand), to: `/months/${m.id}` },
          })),
      ),
      ...(home.days ?? []).map((d) => ({
        ...{ key: `day ${d.id}`, group: w.shoots, to: `/shoots/${d.id}` },
        name: d.title || d.brands.map(brand).join(", ") || all.shoots.title,
        about: calendarDay(d.day, lang),
      })),
      ...(book?.items ?? []).map((x) => ({
        ...{ key: `book ${x.id}`, group: w.people, name: x.name, about: x.role ?? x.city },
        to: `/book/${PAGES.find((p) => isOn(p, x))!}?id=${x.id}`,
      })),
      ...(leads?.leads ?? []).map((l) => ({
        ...{ key: `lead ${l.id}`, group: w.leads, name: l.name, to: `/leads?l=${l.id}` },
        about: [l.niche, l.area].filter(Boolean).join(", "),
      })),
      ...(tasks?.items ?? [])
        .filter((t) => !t.done)
        .map((t) => ({
          ...{ key: `task ${t.id}`, group: w.tasks, name: t.title, to: `/tasks?id=${t.id}` },
          about: brand(t.brand),
        })),
      ...(papers ?? [])
        .filter((p) => p.kind === "text" || p.kind === "strategy")
        .map((p) => ({
          ...{ key: `paper ${p.id}`, group: w.papers, name: p.title, to: `/docs/${p.id}` },
          about: brand(p.brand),
        })),
    ];
  }, [home, all, w, lang, boss, book, leads, tasks, papers]);

  const words = plain(text).trim().split(/\s+/).filter(Boolean);
  const found = words.length
    ? ways
        .filter((x) => {
          const it = plain(`${x.name} ${x.about ?? ""}`);
          return words.every((y) => it.includes(y));
        })
        // What begins with the word comes before what only holds it.
        .map((x, i) => ({ x, by: (plain(x.name).startsWith(words[0]!) ? 0 : 1e6) + i }))
        .sort((a, b) => a.by - b.by)
        .slice(0, 40)
        .map(({ x }) => x)
    : ways.filter((x) => x.group === w.pages);
  const here = Math.min(at, found.length - 1);
  const open = (x: Way) => {
    onClose();
    void go(x.to);
  };
  useEffect(() => {
    list.current?.querySelector("[aria-selected=true]")?.scrollIntoView({ block: "nearest" });
  }, [here]);
  const key = (e: KeyboardEvent) => {
    const by = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (by) {
      e.preventDefault();
      setAt((here + by + found.length) % Math.max(found.length, 1));
    } else if (e.key === "Enter" && found[here]) {
      e.preventDefault();
      open(found[here]);
    }
  };
  return (
    <Window title={w.open} onClose={onClose} still>
      <div className="box">
        <input
          className="input"
          dir="auto"
          role="combobox"
          aria-expanded="true"
          aria-controls="box-list"
          aria-activedescendant={found[here] ? `box-${here}` : undefined}
          aria-label={w.open}
          placeholder={w.hint}
          data-first
          value={text}
          onChange={(e) => (setText(e.target.value), setAt(0))}
          onKeyDown={key}
        />
        {!found.length && <p className="mt">{w.none}</p>}
        <ul ref={list} id="box-list" role="listbox" aria-label={w.open}>
          {found.map((x, i) => (
            <li
              key={x.key}
              id={`box-${i}`}
              role="option"
              aria-selected={i === here}
              onPointerMove={() => i !== here && setAt(i)}
              onClick={() => open(x)}
            >
              <span>
                <Said>{x.name}</Said>
                {x.about && (
                  <span className="mt">
                    <Said>{x.about}</Said>
                  </span>
                )}
              </span>
              {words.length > 0 && <span className="mt">{x.group}</span>}
            </li>
          ))}
        </ul>
      </div>
    </Window>
  );
}
