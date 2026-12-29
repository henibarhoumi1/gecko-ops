/** A piece of a page written in the old app, as it was kept there. */
export interface Block {
  type: string;
  text?: string;
  checked?: boolean;
  label?: string;
  rows?: string[][];
  url?: string;
  body?: string;
}
const word = (x: unknown) => (typeof x === "string" ? x : undefined);
/** What was kept, read with care: a piece that makes no sense is left out, and the rest stays. */
export const readBlocks = (from: unknown): Block[] =>
  (Array.isArray(from) ? (from as Record<string, unknown>[]) : []).flatMap((b) => {
    if (!b || typeof b !== "object" || typeof b.type !== "string") return [];
    const rows = Array.isArray(b.rows)
      ? b.rows.map((r) => (Array.isArray(r) ? r.map((c) => word(c) ?? "") : []))
      : undefined;
    return [
      {
        ...{ type: b.type, text: word(b.text), label: word(b.label) },
        ...{ url: word(b.url), body: word(b.body), checked: b.checked === true, rows },
      },
    ];
  });
