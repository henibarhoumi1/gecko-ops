import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Field, Window } from "../base/pieces";
import type { Lead } from "../leads/leads";
import { useWords } from "../words";
import { useNo } from "./no";

const SHORT = ["name", "niche", "area", "phone", "email", "ig", "who"] as const;
const LONG = ["offer", "idea", "care"] as const;

/** What we know about a lead, by hand. A name or a number that is there already opens that one. */
export function EditLead({
  lead,
  onClose,
  onSaved,
  onDropped,
}: {
  lead?: Lead;
  onClose: () => void;
  onSaved: (id: string) => void;
  onDropped?: () => void;
}) {
  const { store } = useApp();
  const l = useWords().leads;
  const no = useNo();
  const [d, setD] = useState<Record<string, string>>(() =>
    Object.fromEntries([...SHORT, ...LONG].map((k) => [k, lead?.[k] ?? ""])),
  );
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (!d.name!.trim()) return setBad(l.needsName);
    setBusy(true);
    try {
      const at = lead?.id ?? crypto.randomUUID();
      const said = (await store.press("lead_save", at, d).answer) as { ids?: string[] } | null;
      onClose();
      onSaved(said?.ids?.[0] ?? at);
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  };
  return (
    <Window title={lead?.name ?? l.add} onClose={onClose}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void save(e)}>
        {SHORT.map((k) => (
          <Field
            key={k}
            label={l[k]}
            value={d[k]}
            maxLength={k === "name" ? 160 : 300}
            autoComplete="off"
            {...(k === "name" && { "data-first": true })}
            onChange={(e) => (setD({ ...d, [k]: e.target.value }), setBad(""))}
          />
        ))}
        {LONG.map((k) => (
          <label key={k} className="field">
            <span>{l[k]}</span>
            <textarea
              className="input"
              dir="auto"
              rows={2}
              value={d[k]}
              onChange={(e) => setD({ ...d, [k]: e.target.value })}
            />
          </label>
        ))}
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          {lead && (
            <Button
              look="quiet"
              onClick={() => {
                const press = store.press("lead_drop", lead.id);
                void press.answer.then(
                  () => {
                    onClose();
                    onDropped?.();
                    store.say("lead_dropped", lead.name, () => void store.press("undo", press.id));
                  },
                  (e: unknown) => setBad(no(e)),
                );
              }}
            >
              {l.drop}
            </Button>
          )}
          <span className="sp" />
          <Button look="main" type="submit" disabled={busy}>
            {l.save}
          </Button>
        </div>
      </form>
    </Window>
  );
}
