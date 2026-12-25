import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Button, Field } from "../base/pieces";
import { useWords } from "../words";
import { Alone } from "./App";
import { useNo } from "./no";
import { useTitle } from "./title";

/** The team's way in: an email with a link. */
export function SignIn({ tryIt }: { tryIt?: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const no = useNo();
  const [sent, setSent] = useState("");
  const [busy, setBusy] = useState(false);
  const [bad, setBad] = useState("");
  useTitle(w.signIn.title);

  async function send(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const email = String(new FormData(e.currentTarget).get("email") ?? "").trim();
    if (!/^\S+@\S+\.\S+$/.test(email)) return setBad(w.signIn.needsEmail);
    setBusy(true);
    setBad("");
    try {
      await store.wire.askLink(email);
      setSent(email);
    } catch (error) {
      setBad(no(error));
    } finally {
      setBusy(false);
    }
  }

  if (sent)
    return (
      <Alone>
        <h1 className="h1">{w.signIn.sentTitle}</h1>
        <p className="lead">{w.signIn.sent(sent)}</p>
        <div className="acts">
          <Button onClick={() => setSent("")}>{w.signIn.other}</Button>
        </div>
      </Alone>
    );
  return (
    <Alone>
      <h1 className="h1">{w.signIn.title}</h1>
      <p className="lead">{w.signIn.lead}</p>
      <form onSubmit={(e) => void send(e)} noValidate>
        <Field
          label={w.signIn.email}
          name="email"
          type="email"
          autoComplete="email"
          inputMode="email"
          tall
          autoFocus
          bad={bad}
        />
        <Button type="submit" look="main" tall disabled={busy}>
          {busy ? w.signIn.sending : w.signIn.send}
        </Button>
      </form>
      {tryIt && (
        <div className="acts">
          <Button look="quiet" onClick={tryIt}>
            {w.signIn.tryIt}
          </Button>
        </div>
      )}
    </Alone>
  );
}
