import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Button, Field } from "../base/pieces";
import { useWords } from "../words";
import { useNo } from "./no";
import { useTitle } from "./title";

/** The founder's first time. Once. */
export function Begin() {
  const { store } = useApp();
  const w = useWords();
  const no = useNo();
  const [busy, setBusy] = useState(false);
  const [bad, setBad] = useState("");
  useTitle();

  async function go(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const name = String(new FormData(e.currentTarget).get("name") ?? "").trim();
    if (!name) return setBad(w.no.needs_words);
    setBusy(true);
    setBad("");
    try {
      await store.begin(name);
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  }
  return (
    <>
      <h1 className="h1">{w.begin.title}</h1>
      <p className="lead">{w.begin.lead}</p>
      <form onSubmit={(e) => void go(e)} noValidate>
        <Field
          label={w.begin.name}
          name="name"
          autoComplete="given-name"
          maxLength={120}
          tall
          autoFocus
          bad={bad}
        />
        <Button type="submit" look="main" tall disabled={busy}>
          {w.begin.go}
        </Button>
      </form>
    </>
  );
}
