import { diffWords } from "./page";

/** Two versions of a line in one: what went, and what came. */
export function Diff({ from, to }: { from: string; to: string }) {
  return diffWords(from, to).map(([how, text], i) => {
    const gap = i ? " " : "";
    if (how === "same") return gap + text;
    return (
      <span key={i}>
        {gap}
        {how === "in" ? <ins>{text}</ins> : <del>{text}</del>}
      </span>
    );
  });
}
