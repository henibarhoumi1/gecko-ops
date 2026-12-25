import { useRef, useState } from "react";
import { originFor } from "@/lib/hosts";
import type { Offer } from "../data/types";
import { Button, Window } from "../base/pieces";
import { offerMessage, useWords } from "../words";
import { offerPath } from "../offer/address";

export const offerLink = (offer: Pick<Offer, "code">) =>
  originFor("client") + offerPath(offer.code);

/** The link and the message around it. He can change every word before it goes. */
export function SendOffer({
  offer,
  onClose,
  undo,
}: {
  offer: Offer;
  onClose: () => void;
  /** Just made: it can be taken back. */
  undo?: () => void;
}) {
  const w = useWords();
  const link = offerLink(offer);
  const [text, setText] = useState(() => offerMessage(offer.lang, offer.name, link));
  const [copied, setCopied] = useState<"text" | "link" | null>(null);
  const box = useRef<HTMLTextAreaElement>(null);
  const copy = async (what: "text" | "link") => {
    try {
      await navigator.clipboard.writeText(what === "link" ? link : text);
      setCopied(what);
    } catch {
      box.current?.select();
    }
  };
  return (
    <Window
      title={undo ? w.offer.ready(offer.name) : w.offer.linkFor(offer.name)}
      onClose={onClose}
      still
    >
      <p className="offer-link">
        <a href={offerPath(offer.code)} target="_blank" rel="noreferrer" title={w.offer.see}>
          {link.replace(/^https?:\/\//, "")}
        </a>
        <Button onClick={() => void copy("link")}>
          {copied === "link" ? w.invite.copied : w.offer.copyLink}
        </Button>
      </p>
      <label className="field">
        <span>{w.invite.message}</span>
        <textarea
          ref={box}
          className="input"
          dir="auto"
          rows={5}
          value={text}
          onChange={(e) => (setText(e.target.value), setCopied(null))}
        />
      </label>
      <div className="win-end">
        {undo && (
          <Button look="quiet" onClick={undo}>
            {w.done.undo}
          </Button>
        )}
        <span className="sp" />
        <a
          className="btn"
          href={`https://wa.me/?text=${encodeURIComponent(text)}`}
          target="_blank"
          rel="noreferrer"
        >
          {w.invite.whatsapp}
        </a>
        <Button look="main" data-first onClick={() => void copy("text")}>
          {copied === "text" ? w.invite.copied : w.invite.copy}
        </Button>
      </div>
    </Window>
  );
}
