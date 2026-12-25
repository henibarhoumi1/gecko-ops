import { useState } from "react";
import { originFor } from "@/lib/hosts";
import { fingerprint, newSecret } from "../data/secret";
import { useApp } from "../base/context";
import { Bad, Button, Window } from "../base/pieces";
import type { Leads } from "../leads/leads";
import { dayName, useLang, useWords, when } from "../words";
import { useNo } from "./no";

/** The address Claude comes in by. It is made on this device, shown once, and only its fingerprint is kept. */
export function ClaudeKey({
  now,
  onClose,
  onChange,
}: {
  now: Leads["claude"];
  onClose: () => void;
  onChange: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const c = w.claude;
  const lang = useLang();
  const no = useNo();
  const [address, setAddress] = useState("");
  const [copied, setCopied] = useState(false);
  const [bad, setBad] = useState("");
  const make = async () => {
    const secret = newSecret();
    try {
      await store.press("key", crypto.randomUUID(), { hash: await fingerprint(secret) }).answer;
      setAddress(`${originFor("team")}/api/claude/${secret}`);
      onChange();
    } catch (e) {
      setBad(no(e));
    }
  };
  const off = async () => {
    try {
      await store.press("key_off", now!.id).answer;
      store.say("claude_off");
      onChange();
      onClose();
    } catch (e) {
      setBad(no(e));
    }
  };
  return (
    <Window title={c.title} onClose={onClose} still>
      <p className="lead">{c.lead}</p>
      {address ? (
        <>
          <p>{c.where}</p>
          <input
            className="input"
            readOnly
            dir="ltr"
            aria-label={c.copy}
            value={address}
            onFocus={(e) => e.target.select()}
          />
          <p className="mt">{c.once}</p>
          <div className="win-end">
            <Button
              look="main"
              onClick={() =>
                void navigator.clipboard.writeText(address).then(
                  () => setCopied(true),
                  () => {},
                )
              }
            >
              {copied ? w.invite.copied : c.copy}
            </Button>
          </div>
        </>
      ) : (
        <>
          {now && (
            <p className="mt">
              {c.on(dayName(now.at, lang))}{" "}
              {now.used_at ? c.used(when(now.used_at, lang)) : c.never}
            </p>
          )}
          <div className="win-end">
            {now && (
              <Button look="quiet" onClick={() => void off()}>
                {c.off}
              </Button>
            )}
            <Button look={now ? "plain" : "main"} data-first onClick={() => void make()}>
              {now ? c.again : c.make}
            </Button>
          </div>
        </>
      )}
      {bad && <Bad>{bad}</Bad>}
    </Window>
  );
}
