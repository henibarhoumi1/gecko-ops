import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { Said } from "../base/pieces";
import { calendarDay, monthName, useLang, useWords } from "../words";
import { ThingWindow, type F, type Values } from "./Fields";
import { EVERY, isLateTask, tick, type Task, type Tasks } from "./tasks";

/** One task on a line: done with one press, opened with another. */
export function TaskRow({
  t,
  list,
  onOpen,
  dayless,
}: {
  t: Task;
  list: Tasks;
  onOpen: () => void;
  /** The page already says which day. */
  dayless?: boolean;
}) {
  const { store } = useApp();
  const w = useWords().tasks;
  const lang = useLang();
  const who = list.people.find((p) => p.id === t.who);
  const brand = store.home()?.brands.find((b) => b.id === t.brand)?.name;
  const under = [
    !dayless && t.day && calendarDay(t.day, lang),
    ...[t.at, brand, t.title_of],
    t.every && w.every[t.every],
  ].filter(Boolean);
  return (
    <li className={`ta${t.done ? " off" : ""}`}>
      <input
        type="checkbox"
        checked={!!t.done}
        aria-label={(t.done ? w.redo : w.do)(t.title)}
        onChange={() => tick(store, t, list.today)}
      />
      <button type="button" onClick={onOpen}>
        <span>
          <Said>{t.title}</Said>
          {under.length > 0 && (
            <span className={isLateTask(t, list.today) ? "late" : "mt"}>
              <Said>{under.join(", ")}</Said>
            </span>
          )}
        </span>
        {who && who.id !== list.me && (
          <span className="ta-who mt">
            <Face name={who.name} photo={who.photo} />
            <bdi>{who.name}</bdi>
          </span>
        )}
      </button>
    </li>
  );
}

export function TaskWindow({
  list,
  task,
  start,
  boss,
  onClose,
}: {
  list: Tasks;
  task?: Task;
  start?: Partial<Task>;
  /** Whoever runs the studio gives tasks to anybody. An editor keeps their own. */
  boss: boolean;
  onClose: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const t = w.tasks;
  const f = t.field;
  const lang = useLang();
  const home = store.home()!;
  const reels = (brand: unknown) =>
    home.months
      .filter((m) => m.brand === brand)
      .flatMap((m) => m.reels.map((r) => ({ id: r.id, title: r.title, month: m })));
  const fields = (x: Values): F[] => {
    const about = reels(x.brand);
    return [
      { k: "title", label: f.title, need: true, max: 200 },
      ...(boss
        ? [
            {
              ...{ k: "who", label: f.who, type: "pick" as const, none: t.nobody },
              of: list.people.map((p) => ({ value: p.id, label: p.name })),
            },
          ]
        : []),
      { k: "day", label: f.day, type: "date", half: true },
      { k: "at", label: f.at, type: "time", half: true },
      {
        ...{ k: "brand", label: f.brand, type: "pick", none: f.noBrand },
        of: home.brands.map((b) => ({ value: b.id, label: b.name })),
      },
      ...(about.length
        ? [
            {
              ...{ k: "reel", label: f.reel, type: "pick" as const, none: f.noReel },
              of: about.map((r) => ({
                value: r.id,
                label: `${r.title.trim() || w.month.untitled}, ${monthName(r.month.name, lang, true)}`,
              })),
            },
          ]
        : []),
      {
        ...{ k: "every", label: f.every, type: "pick", none: f.never },
        of: EVERY.map((e) => ({ value: e, label: t.every[e] })),
      },
      { k: "note", label: f.note, type: "area", max: 2000 },
    ];
  };
  return (
    <ThingWindow
      title={task ? t.edit : t.add}
      kind="task"
      thing={task}
      start={{ who: list.me, ...start }}
      fields={fields}
      name="title"
      fixed={(x) => {
        // A video belongs to its month and its brand. Without one, the task isn't of a month.
        const reel = reels(x.brand).find((r) => r.id === x.reel);
        return {
          ...{ reel: reel?.id ?? null, month: reel?.month.id ?? null },
          ...(!boss && { who: list.me }),
        };
      }}
      onClose={onClose}
    />
  );
}
