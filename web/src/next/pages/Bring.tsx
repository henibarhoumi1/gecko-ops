import { useEffect, useState, type FormEvent } from "react";
import { useNavigate } from "react-router-dom";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Waiting, Window } from "../base/pieces";
import { useWords } from "../words";
import { useNo } from "./no";

interface Old {
  workspace: string;
  client: string;
  project: string;
  brand: string;
  name: string;
  ideas: number;
  scripts: { id: string; title: string }[];
  videos: { id: string; title: string }[];
  people: number;
  brought: string | null;
}

/** A campaign of the app before this one, whole. It is copied: the old app keeps its own. */
export function Bring({ onClose, still }: { onClose: () => void; still?: boolean }) {
  const { store } = useApp();
  const w = useWords();
  const b = w.bring;
  const no = useNo();
  const go = useNavigate();
  const [all, setAll] = useState<Old[]>();
  const [at, setAt] = useState("");
  const [name, setName] = useState("");
  const [join, setJoin] = useState<Record<string, string>>({});
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const pick = (o?: Old) => {
    setAt(o?.project ?? "");
    setName(o?.name ?? "");
    setBad("");
    // A video with the name of a script is that script's.
    const same = o?.videos.flatMap((v) => {
      const s = o.scripts.find(
        (x) => x.title.trim().toLowerCase() === v.title.trim().toLowerCase(),
      );
      return s ? [[v.id, s.id]] : [];
    });
    setJoin(Object.fromEntries(same ?? []) as Record<string, string>);
  };
  useEffect(() => {
    let here = true;
    store.wire.call<Old[]>("next_old").then(
      (x) => {
        if (!here) return;
        setAll(x);
        pick(x.find((o) => !o.brought));
      },
      (e: unknown) => here && (setAll([]), setBad(no(e))),
    );
    return () => void (here = false);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- asked once, when the window opens
  }, [store]);
  const free = all?.filter((o) => !o.brought) ?? [];
  const old = free.find((o) => o.project === at);
  async function bring(e: FormEvent) {
    e.preventDefault();
    if (!old) return;
    if (!name.trim()) return setBad(b.needsName);
    setBusy(true);
    setBad("");
    const month = crypto.randomUUID();
    const { workspace, client, project } = old;
    const joined = Object.fromEntries(Object.entries(join).filter(([, s]) => s));
    const press = store.press("bring", month, {
      ...{ workspace, client, project, name: name.trim(), join: joined },
    });
    try {
      await press.answer;
      await store.refresh();
      onClose();
      void go(`/months/${month}`);
      store.say("brought", old.name, () => {
        store.press("undo", press.id, { month });
        void go("/months", { replace: true });
        store.say("undone");
      });
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  }
  return (
    <Window title={b.title} onClose={onClose} still={still}>
      {!all ? (
        <Waiting />
      ) : !free.length ? (
        <>
          <p className="lead">{bad ? b.cant : b.none}</p>
          {bad && <Bad>{bad}</Bad>}
        </>
      ) : (
        <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void bring(e)}>
          <Choice
            label={b.which}
            value={at}
            onPick={(p) => pick(free.find((o) => o.project === p))}
            options={free.map((o) => ({
              value: o.project,
              label: free.some((x) => x !== o && x.brand === o.brand)
                ? `${o.brand}, ${o.name}`
                : o.brand,
            }))}
          />
          {old && (
            <>
              <p className="lead">
                {b.what(old.ideas, old.scripts.length, old.videos.length, old.people)}
              </p>
              <Field
                label={b.name}
                value={name}
                maxLength={80}
                onChange={(e) => (setName(e.target.value), setBad(""))}
              />
              {old.videos.length > 0 && old.scripts.length > 0 && (
                <fieldset className="field">
                  <legend>{b.join}</legend>
                  <div className="bring">
                    {old.videos.map((v) => (
                      <label key={v.id}>
                        <b dir="auto">{v.title}</b>
                        <select
                          className="input"
                          value={join[v.id] ?? ""}
                          onChange={(e) => setJoin({ ...join, [v.id]: e.target.value })}
                        >
                          <option value="">{b.alone}</option>
                          {old.scripts
                            .filter(
                              (s) => join[v.id] === s.id || !Object.values(join).includes(s.id),
                            )
                            .map((s) => (
                              <option key={s.id} value={s.id}>
                                {s.title}
                              </option>
                            ))}
                        </select>
                      </label>
                    ))}
                  </div>
                  <span className="mt">{b.joinLead}</span>
                </fieldset>
              )}
              <p className="mt">{b.stays}</p>
            </>
          )}
          {bad && <Bad>{bad}</Bad>}
          <div className="win-end">
            <Button type="submit" look="main" disabled={busy}>
              {busy ? b.going : b.go}
            </Button>
          </div>
        </form>
      )}
    </Window>
  );
}
