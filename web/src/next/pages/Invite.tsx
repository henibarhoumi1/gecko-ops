import { useEffect, useRef, useState, type FormEvent } from "react";
import { originFor } from "@/lib/hosts";
import type { Person } from "../data/types";
import { fingerprint, linkFor, newSecret } from "../data/secret";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Tick, Window } from "../base/pieces";
import { dayName, inviteMessage, useLang, useWords, type Lang } from "../words";

interface Made {
  press: string;
  person: string;
  name: string;
  secret: string;
  /** Set once the server has it. Until then the link opens nothing. */
  until?: string;
}

/** A client's link. It is made on this device, shown once, and the server only ever gets its fingerprint. */
export function Invite({
  brand,
  person,
  onClose,
  still,
}: {
  brand: { id: string; name: string };
  person?: Person;
  onClose: () => void;
  still?: boolean;
}) {
  const w = useWords();
  const { store } = useApp();
  const [name, setName] = useState("");
  const [decides, setDecides] = useState(true);
  const [money, setMoney] = useState(true);
  const [lang, setLang] = useState<Lang>("fr");
  const [bad, setBad] = useState("");
  const [made, setMade] = useState<Made | null>(null);
  const shown = useRef(true);
  useEffect(() => {
    shown.current = true;
    return () => void (shown.current = false);
  }, []);

  async function make(e: FormEvent) {
    e.preventDefault();
    const who = person?.name ?? name.trim();
    if (!who) return setBad(w.invite.needsName);
    const secret = newSecret();
    const hash = await fingerprint(secret);
    const invite = crypto.randomUUID();
    const id = person?.id ?? crypto.randomUUID();
    const press = person
      ? store.press("link", id, { invite, hash })
      : store.press("invite", brand.id, { person: id, name: who, invite, hash, decides, money });
    setMade({ press: press.id, person: id, name: who, secret });
    press.answer.then(
      (x) => {
        const { until } = x as { until: string };
        if (shown.current) setMade((m) => m && { ...m, until });
      },
      () => shown.current && setMade(null), // the note says why
    );
  }

  if (made) return <Ready made={made} lang={lang} onClose={onClose} isNew={!person} />;
  return (
    <Window
      title={person ? w.person.newLinkFor(person.name) : w.invite.title}
      onClose={onClose}
      still={still}
    >
      <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void make(e)}>
        {!person && (
          <>
            <Field
              label={w.invite.name}
              placeholder={w.invite.namePlace}
              value={name}
              maxLength={120}
              autoComplete="off"
              data-first
              onChange={(e) => (setName(e.target.value), setBad(""))}
            />
            <fieldset className="field">
              <legend>{w.invite.may}</legend>
              <Tick label={w.invite.decides} on={decides} onSet={setDecides} />
              <Tick label={w.invite.money} on={money} onSet={setMoney} />
            </fieldset>
          </>
        )}
        <Choice
          label={w.invite.lang}
          value={lang}
          onPick={setLang}
          options={[
            { value: "fr", label: w.lang.fr },
            { value: "en", label: w.lang.en },
          ]}
        />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <Button type="submit" look="main">
            {w.invite.make}
          </Button>
        </div>
      </form>
    </Window>
  );
}

function Ready({
  made,
  lang,
  onClose,
  isNew,
}: {
  made: Made;
  lang: Lang;
  onClose: () => void;
  isNew: boolean;
}) {
  const { store, state } = useApp();
  const w = useWords();
  const mine = useLang();
  const link = linkFor(originFor("client"), made.secret, lang);
  const [text, setText] = useState(() => inviteMessage(lang, made.name, link));
  const [copied, setCopied] = useState(false);
  const box = useRef<HTMLTextAreaElement>(null);

  async function copy() {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      // The browser won't let a page copy: the words are selected, one key away.
      box.current?.select();
      return;
    }
    setCopied(true);
  }
  return (
    <Window title={w.invite.readyTitle(made.name)} onClose={onClose} still>
      {made.until ? (
        <>
          <p className="lead">{w.invite.ready(dayName(made.until, mine))}</p>
          <label className="field">
            <span>{w.invite.message}</span>
            <textarea
              ref={box}
              className="input"
              dir="auto"
              rows={7}
              value={text}
              onChange={(e) => (setText(e.target.value), setCopied(false))}
            />
          </label>
          <p className="mt">{w.invite.note}</p>
          <div className="win-end">
            <Button
              look="quiet"
              onClick={() => {
                store.press("undo", made.press, isNew ? { person: made.person } : {});
                store.say("undone");
                onClose();
              }}
            >
              {w.done.undo}
            </Button>
            <span className="sp" />
            <a
              className="btn"
              href={`https://wa.me/?text=${encodeURIComponent(text)}`}
              target="_blank"
              rel="noreferrer"
            >
              {w.invite.whatsapp}
            </a>
            <Button look="main" data-first onClick={() => void copy()}>
              {copied ? w.invite.copied : w.invite.copy}
            </Button>
          </div>
        </>
      ) : (
        <p className="lead" role="status">
          {state.silent ? w.invite.waiting : w.saved.saving}
        </p>
      )}
    </Window>
  );
}
