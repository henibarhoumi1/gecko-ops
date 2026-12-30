import { useState, type FormEvent } from "react";
import { useSearchParams } from "react-router-dom";
import { Button, Icon, Stateful } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { TaskRow, TaskWindow } from "../studio/TaskPart";
import { GROUPS, byDay, groupOf, type Task, type Tasks as All } from "../studio/tasks";
import { putThing, useList } from "../studio/things";
import { useWords } from "../words";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** What has to be done, by whom and by when. */
export function Tasks() {
  const { store, list, copy } = useList<All>("tasks");
  const w = useWords().tasks;
  const [at, setAt] = useSearchParams();
  const [adding, setAdding] = useState(false);
  useTitle(w.title);
  const boss = mayRun(store.home()?.me);
  const put = (k: string, v: string) => {
    const next = new URLSearchParams(at);
    if (v) next.set(k, v);
    else next.delete(k);
    setAt(next, { replace: true });
  };
  const who = at.get("who") ?? "";
  const items = (list?.items ?? []).filter((t) => !who || t.who === who);
  const open = items.filter((t) => !t.done).sort(byDay);
  const done = items.filter((t) => t.done).sort((a, b) => b.done!.localeCompare(a.done!));
  const one = list?.items.find((t) => t.id === at.get("id"));
  const row = (t: Task) => <TaskRow key={t.id} t={t} list={list!} onOpen={() => put("id", t.id)} />;
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {list && (
          <Button onClick={() => setAdding(true)}>
            <Icon name="plus" />
            {w.add}
          </Button>
        )}
      </header>
      <main className="page">
        <div className="page-in">
          {!list ? (
            <NoCopy copy={copy} />
          ) : (
            <>
              <OldCopy copy={copy} />
              <Quick key={who} list={list} who={who || list.me} />
              {boss && list.people.length > 1 && (
                <div className="seg ta-of" role="group" aria-label={w.showOf}>
                  {[{ id: "", name: w.everybody }, ...list.people].map((p) => (
                    <button
                      key={p.id}
                      type="button"
                      aria-pressed={who === p.id}
                      onClick={() => put("who", p.id)}
                    >
                      <bdi>{p.name}</bdi>
                    </button>
                  ))}
                </div>
              )}
              {!list.items.length ? (
                <Stateful title={w.empty}>{w.lead}</Stateful>
              ) : (
                !open.length && <p className="mt ta-no">{w.noneHere}</p>
              )}
              {GROUPS.map((g) => {
                const these = open.filter((t) => groupOf(t, list.today) === g);
                return (
                  these.length > 0 && (
                    <section key={g} className="ta-g">
                      <h2 className="h2">{w.group[g]}</h2>
                      <ul>{these.map(row)}</ul>
                    </section>
                  )
                );
              })}
              {done.length > 0 && (
                <details className="ta-g">
                  <summary>{w.done(done.length)}</summary>
                  <ul>{done.map(row)}</ul>
                </details>
              )}
            </>
          )}
        </div>
      </main>
      {list && (adding || one) && (
        <TaskWindow
          key={one?.id ?? "new"}
          list={list}
          task={adding ? undefined : one}
          start={{ who: who || list.me }}
          boss={boss}
          onClose={() => {
            setAdding(false);
            put("id", "");
          }}
        />
      )}
    </div>
  );
}

/** A line to write in: what, then Enter. The day stands beside it, for whoever has one. */
function Quick({ list, who }: { list: All; who: string }) {
  const { store } = useList<All>("tasks");
  const w = useWords().tasks;
  const [title, setTitle] = useState("");
  const [day, setDay] = useState("");
  const add = (e: FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;
    const mine = list.people.some((p) => p.id === who) ? who : list.me;
    putThing(
      store,
      { kind: "task", data: { title: title.trim(), who: mine, day } },
      "saved",
      title,
    );
    setTitle("");
  };
  return (
    <form className="ta-quick" onSubmit={add}>
      <input
        className="input"
        dir="auto"
        aria-label={w.quick}
        placeholder={w.quick}
        maxLength={200}
        value={title}
        onChange={(e) => setTitle(e.target.value)}
      />
      <input
        className="input"
        type="date"
        aria-label={w.field.day}
        value={day}
        onChange={(e) => setDay(e.target.value)}
      />
      <Button look="main" type="submit">
        {w.put}
      </Button>
    </form>
  );
}
