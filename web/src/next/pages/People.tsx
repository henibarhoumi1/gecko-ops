import { useState, type FormEvent } from "react";
import { originFor } from "@/lib/hosts";
import { fingerprint, linkFor, newSecret } from "../data/secret";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { Bad, Button, Choice, Field, Tick, Window } from "../base/pieces";
import { dayName, useLang, useWords } from "../words";
import { useNo } from "./no";

/** Who works here. One link lets somebody in, on the device they open it on. */
export function People({ onClose, still }: { onClose: () => void; still?: boolean }) {
  const { store } = useApp();
  const w = useWords();
  const t = w.team;
  const lang = useLang();
  const no = useNo();
  const home = store.home()!;
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState("");
  const [role, setRole] = useState<"producer" | "editor">("producer");
  const [brands, setBrands] = useState<string[]>([]);
  const [text, setText] = useState("");
  const [copied, setCopied] = useState(false);
  const [bad, setBad] = useState("");
  const invite = async (id: string, called: string, more: Record<string, unknown> = {}) => {
    const secret = newSecret();
    setBad("");
    try {
      const hash = await fingerprint(secret);
      await store.press("teammate", id, { invite: crypto.randomUUID(), hash, ...more }).answer;
      setText(t.message(called, linkFor(originFor("team"), secret, lang)));
      setCopied(false);
      setAdding(false);
      setName("");
      void store.refresh();
    } catch (e) {
      setBad(no(e));
    }
  };
  const add = (e: FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return setBad(w.invite.needsName);
    void invite(crypto.randomUUID(), name.trim(), {
      ...{ name: name.trim(), role },
      ...(role === "editor" && { brands }),
    });
  };
  return (
    <Window title={t.title} onClose={onClose} still={still}>
      <ul className="list">
        {home.team?.map((p) => (
          <li key={p.id} className="pe">
            <b dir="auto">
              <Face name={p.name} photo={p.photo} /> {p.name}
            </b>
            <span className="mt">
              {w.me.role[p.role]}
              {p.role !== "founder" &&
                `. ${p.link ? w.person.link(dayName(p.link.until, lang)) : p.in ? w.person.in : w.person.noLink}`}
            </span>
            {p.role !== "founder" && (
              <span className="w-row">
                <Button onClick={() => void invite(p.id, p.name)}>{t.link}</Button>
                <Button
                  look="quiet"
                  aria-label={`${t.out}, ${p.name}`}
                  onClick={() =>
                    void store.press("teammate_out", p.id).answer.then(
                      () => (store.say("team_out", p.name), void store.refresh()),
                      (e: unknown) => setBad(no(e)),
                    )
                  }
                >
                  {t.out}
                </Button>
              </span>
            )}
          </li>
        ))}
      </ul>
      {text ? (
        <>
          <label className="field">
            <span>{w.invite.message}</span>
            <textarea className="input" dir="auto" rows={5} readOnly value={text} />
          </label>
          <p className="mt">{w.invite.note}</p>
          <div className="win-end">
            <a
              className="btn"
              href={`https://wa.me/?text=${encodeURIComponent(text)}`}
              target="_blank"
              rel="noreferrer"
            >
              {w.invite.whatsapp}
            </a>
            <Button
              look="main"
              onClick={() =>
                void navigator.clipboard.writeText(text).then(
                  () => setCopied(true),
                  () => {},
                )
              }
            >
              {copied ? w.invite.copied : w.invite.copy}
            </Button>
          </div>
        </>
      ) : adding ? (
        <form className="win-in" style={{ padding: 0 }} onSubmit={add}>
          <Field label={t.name} value={name} autoFocus onChange={(e) => setName(e.target.value)} />
          <Choice
            label={t.role}
            value={role}
            onPick={setRole}
            options={[
              { value: "producer", label: w.me.role.producer },
              { value: "editor", label: w.me.role.editor },
            ]}
          />
          <p className="mt">{t.roles[role]}</p>
          {role === "editor" && (
            <fieldset className="field">
              <legend>{t.sees}</legend>
              {home.brands.map((b) => (
                <Tick
                  key={b.id}
                  label={b.name}
                  on={brands.includes(b.id)}
                  onSet={(on) =>
                    setBrands(on ? [...brands, b.id] : brands.filter((x) => x !== b.id))
                  }
                />
              ))}
            </fieldset>
          )}
          <div className="win-end">
            <Button type="submit" look="main">
              {t.make}
            </Button>
          </div>
        </form>
      ) : (
        <div className="win-end">
          <Button data-first onClick={() => setAdding(true)}>
            {t.add}
          </Button>
        </div>
      )}
      {bad && <Bad>{bad}</Bad>}
    </Window>
  );
}
