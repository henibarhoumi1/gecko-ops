import { useState, type FormEvent } from "react";
import { Link } from "react-router-dom";
import { Button } from "@/components/Button";
import { friendlyError } from "@/lib/errors";
import { tidyUrl, useScriptLinkActions, type ScriptLink } from "./linksApi";

/**
 * The documents of one reel, for the team: its shot list, a moodboard, reference videos. Pages of the
 * app open inside it; anything else opens in a new tab.
 */
export function ScriptDocs({
  clientId,
  scriptId,
  links,
}: {
  clientId: string;
  scriptId: string;
  links: readonly ScriptLink[];
}) {
  const act = useScriptLinkActions(clientId);
  const [adding, setAdding] = useState(false);
  const [label, setLabel] = useState("");
  const [url, setUrl] = useState("");
  const [error, setError] = useState("");

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const clean = tidyUrl(url);
    if (!clean) return setError("Paste a web address (https://…) or a page of the app (/pages/…).");
    act.add
      .mutateAsync({ scriptId, label: label.trim() || "Document", url: clean })
      .then(() => {
        setLabel("");
        setUrl("");
        setError("");
        setAdding(false);
      })
      .catch((err: unknown) => setError(friendlyError(err)));
  };

  return (
    <div className="script-docs">
      {links.length > 0 && (
        <ul>
          {links.map((l) => (
            <li key={l.id} className="script-doc">
              {l.url.startsWith("/") ? (
                <Link to={l.url}>{l.label}</Link>
              ) : (
                <a href={l.url} target="_blank" rel="noreferrer noopener">
                  {l.label}
                </a>
              )}
              <button
                type="button"
                aria-label={`Remove ${l.label}`}
                onClick={() => act.remove.mutate(l.id)}
              >
                ×
              </button>
            </li>
          ))}
        </ul>
      )}
      {adding ? (
        <form className="script-doc-form" onSubmit={submit}>
          <input
            aria-label="Name"
            placeholder="Shot list, moodboard, reference…"
            value={label}
            maxLength={120}
            onChange={(e) => setLabel(e.target.value)}
            autoFocus
          />
          <input
            aria-label="Link"
            placeholder="https://… or /pages/…"
            value={url}
            maxLength={1000}
            onChange={(e) => setUrl(e.target.value)}
          />
          <Button type="submit" className="btn-small" disabled={act.add.isPending}>
            Add
          </Button>
          <Button variant="link" onClick={() => setAdding(false)}>
            Cancel
          </Button>
        </form>
      ) : (
        <Button variant="link" onClick={() => setAdding(true)}>
          {links.length ? "Add a document" : "Attach a document"}
        </Button>
      )}
      {error && <p className="small error-text">{error}</p>}
    </div>
  );
}
