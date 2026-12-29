// A document as people write it (#, -, **, tables), drawn as a page. It makes elements and never HTML, so nothing written can run.
import { Fragment, type ReactNode } from "react";
import { isArabic } from "./pieces";

const BIT =
  /(`[^`\n]+`)|\*\*([^*\n]+)\*\*|\[([^\]\n]+)\]\(([^)\s]+)\)|(https?:\/\/[^\s<>()"]+[^\s<>()".,;:!?])|(?<![\w*])\*([^*\s][^*\n]*)\*(?!\w)/g;
const safe = (url: string) => /^(https?:|mailto:|tel:)/i.test(url);

function bits(text: string): ReactNode[] {
  const out: ReactNode[] = [];
  let at = 0;
  for (const m of text.matchAll(BIT)) {
    const i = m.index;
    if (i > at) out.push(text.slice(at, i));
    const [all, code, bold, name, to, bare, soft] = m;
    const url = to ?? bare;
    out.push(
      code ? (
        <code key={i}>{code.slice(1, -1)}</code>
      ) : bold ? (
        <strong key={i}>{bits(bold)}</strong>
      ) : soft ? (
        <em key={i}>{bits(soft)}</em>
      ) : url && safe(url) ? (
        <a key={i} href={url} target="_blank" rel="noreferrer">
          {name ?? bare}
        </a>
      ) : (
        all
      ),
    );
    at = i + all.length;
  }
  if (at < text.length) out.push(text.slice(at));
  return out;
}
const cells = (row: string) =>
  row
    .trim()
    .replace(/^\||\|$/g, "")
    .split(/(?<!\\)\|/)
    .map((c) => c.trim().replace(/\\\|/g, "|"));
const ITEM = /^(\s*)([-*+]|\d+[.)])\s+(?:\[([ xX])\]\s+)?(.*)$/;
const own = (text: string) =>
  ({ dir: "auto", className: isArabic(text) ? "ar" : undefined }) as const;

export function Text({ children }: { children: string }) {
  const lines = children.replace(/\r\n?/g, "\n").split("\n");
  const out: ReactNode[] = [];
  let i = 0;
  while (i < lines.length) {
    const line = lines[i]!;
    const key = i;
    if (!line.trim()) {
      i++;
      continue;
    }
    const head = /^(#{1,6})\s+(.*?)\s*#*$/.exec(line);
    if (head) {
      const H = (["h1", "h2", "h3"] as const)[Math.min(head[1]!.length, 3) - 1]!;
      out.push(
        <H key={key} {...own(head[2]!)}>
          {bits(head[2]!)}
        </H>,
      );
      i++;
      continue;
    }
    if (/^\s*```/.test(line)) {
      const code: string[] = [];
      for (i++; i < lines.length && !/^\s*```/.test(lines[i]!); i++) code.push(lines[i]!);
      i++;
      out.push(<pre key={key}>{code.join("\n")}</pre>);
      continue;
    }
    if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(line)) {
      out.push(<hr key={key} />);
      i++;
      continue;
    }
    if (line.includes("|") && /^[\s|:-]*-[\s|:-]*$/.test(lines[i + 1] ?? "")) {
      const top = cells(line);
      const rows: string[][] = [];
      for (i += 2; i < lines.length && lines[i]!.includes("|"); i++) rows.push(cells(lines[i]!));
      out.push(
        <div className="tx-t" key={key} tabIndex={0}>
          <table>
            <thead>
              <tr>
                {top.map((c, k) => (
                  <th key={k} dir="auto">
                    {bits(c)}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {rows.map((r, n) => (
                <tr key={n}>
                  {top.map((_, k) => (
                    <td key={k} dir="auto">
                      {bits(r[k] ?? "")}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>,
      );
      continue;
    }
    if (ITEM.test(line)) {
      const items: { deep: number; mark: string; tick?: string; text: string }[] = [];
      for (; i < lines.length; i++) {
        const m = ITEM.exec(lines[i]!);
        if (m)
          items.push({ deep: Math.floor(m[1]!.length / 2), mark: m[2]!, tick: m[3], text: m[4]! });
        else if (/^\s+\S/.test(lines[i]!)) items[items.length - 1]!.text += ` ${lines[i]!.trim()}`;
        else break;
      }
      const many = /\d/.test(items[0]!.mark);
      const L = many ? "ol" : "ul";
      out.push(
        <L key={key}>
          {items.map((x, k) => (
            <li
              key={k}
              {...own(x.text)}
              style={x.deep ? { marginInlineStart: `${Math.min(x.deep, 4) * 20}px` } : undefined}
              data-tick={x.tick === undefined ? undefined : x.tick === " " ? "no" : "yes"}
            >
              <span className="tx-m" aria-hidden="true">
                {x.tick !== undefined ? (x.tick === " " ? "☐" : "☑") : many ? x.mark : "•"}
              </span>
              <span>{bits(x.text)}</span>
            </li>
          ))}
        </L>,
      );
      continue;
    }
    if (/^\s*>/.test(line)) {
      const said: string[] = [];
      for (; i < lines.length && /^\s*>/.test(lines[i]!); i++)
        said.push(lines[i]!.replace(/^\s*>\s?/, ""));
      out.push(<blockquote key={key}>{bits(said.join(" "))}</blockquote>);
      continue;
    }
    const para: string[] = [];
    for (
      ;
      i < lines.length &&
      lines[i]!.trim() &&
      (para.length === 0 || !/^(#{1,6}\s|\s*```|\s*>)/.test(lines[i]!)) &&
      (para.length === 0 || !ITEM.test(lines[i]!));
      i++
    )
      para.push(lines[i]!.trim());
    out.push(
      <p key={key} {...own(para.join(" "))}>
        {para.map((x, k) => (
          <Fragment key={k}>
            {k > 0 && <br />}
            {bits(x)}
          </Fragment>
        ))}
      </p>,
    );
  }
  return <div className="tx">{out}</div>;
}
