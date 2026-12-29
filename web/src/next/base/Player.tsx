import { useState } from "react";
import { Icon } from "./pieces";
import { goesTo, plays } from "./plays";
import { useWords } from "../words";

/** A reference that plays where you are. A site that only plays at home gets a plain link. */
export function Player({ url, open }: { url: string; open?: boolean }) {
  const w = useWords().shelf;
  const p = plays(url);
  const [on, setOn] = useState(!!open);
  const [bad, setBad] = useState(false);
  const at = goesTo(url);
  const link = (
    <a className="pl-a" href={url} target="_blank" rel="noreferrer">
      <bdi>{p && !bad ? w.openAt(at) : at}</bdi>
      <Icon name="right" />
    </a>
  );
  if (!p || bad) return <div className="pl">{link}</div>;
  const shape = `pl-f pl-${p.by}${p.wide ? " wide" : ""}`;
  return (
    <div className="pl">
      {!on ? (
        <button type="button" className="pl-go" onClick={() => setOn(true)}>
          <Icon name="film" />
          <span>{w.play}</span>
          <bdi className="mt">{at}</bdi>
        </button>
      ) : p.how === "video" ? (
        <video
          className={shape}
          src={p.src}
          controls
          playsInline
          preload="metadata"
          onError={() => setBad(true)}
        />
      ) : (
        <div className={shape}>
          <iframe
            src={p.src}
            title={w.playerOf(at)}
            loading="lazy"
            allow="autoplay; encrypted-media; fullscreen; picture-in-picture"
            allowFullScreen
            referrerPolicy="strict-origin-when-cross-origin"
            // Their player runs, and may open their own site in a new tab. It never moves this page.
            sandbox="allow-scripts allow-same-origin allow-popups allow-popups-to-escape-sandbox allow-presentation"
          />
        </div>
      )}
      {on && link}
    </div>
  );
}
