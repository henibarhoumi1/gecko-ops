import { useState } from "react";
import { Tick } from "../base/pieces";
import { ThingWindow, type F } from "../studio/Fields";
import { useWords } from "../words";
import { useDesk } from "./desk";
import { findReel, pageOf, reelAttrs } from "./schema";

/** A reel becomes a format of ours: the same lines and shots, with the words taken out or left in. */
export function OwnFormat({ reel, onClose }: { reel: string; onClose: () => void }) {
  const { view } = useDesk();
  const all = useWords();
  const w = all.take;
  const [keep, setKeep] = useState(false);
  const [{ name, line, a, page }] = useState(() => {
    const { node } = findReel(view.state.doc, reel)!;
    const page = pageOf(node);
    const idea = page.find((l) => l.kind === "idea")?.text.trim() ?? "";
    return { name: page[0]!.text.trim(), line: idea.slice(0, 600), a: reelAttrs(node), page };
  });
  const fields: F[] = [
    { k: "name", label: w.formatName, need: true, max: 120 },
    { k: "line", label: w.formatLine, type: "area", rows: 2, max: 600 },
    { k: "why", label: w.formatWhy, type: "area", rows: 2, max: 600 },
  ];
  // Private lines stay private, and so does who and where: a format is for any brand.
  const lines = page
    .filter((l) => l.kind !== "title" && l.kind !== "note")
    .map((l) => {
      const { beat, dir, size, lens, cam, light, sec, nice } = l.about;
      const about = { beat, dir, size, lens, cam, light, sec, nice };
      // Without its words, a line says what it was about.
      if (!keep && !dir && l.kind === "see" && l.text.trim()) about.dir = l.text.trim();
      return { kind: l.kind, ...(keep && l.text && { text: l.text }), about };
    });
  return (
    <ThingWindow
      title={w.formatWin}
      kind="format"
      start={{ name, line }}
      fields={fields}
      fixed={() => ({
        seconds: a.seconds,
        reel_kind: a.kind,
        lines: JSON.parse(JSON.stringify(lines)) as object[],
      })}
      onClose={onClose}
    >
      <Tick label={w.formatWords} on={keep} onSet={setKeep} />
    </ThingWindow>
  );
}
