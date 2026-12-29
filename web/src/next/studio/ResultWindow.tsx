import { useState } from "react";
import { Button } from "../base/pieces";
import { useWords } from "../words";
import { ThingWindow, type F, type Values } from "./Fields";
import {
  NUMBERS,
  WHERE,
  numbersOf,
  readNumbers,
  type OnlineReel,
  type ResultThing,
  type Results,
} from "./results";

/** The numbers of one reel at one age: typed, or pasted from where it was posted. */
export function ResultWindow({
  list,
  reel,
  at,
  thing,
  onOpen,
  onClose,
}: {
  list: Results;
  reel: OnlineReel;
  at: "7" | "30";
  thing?: ResultThing;
  onOpen: (x: ResultThing) => void;
  onClose: () => void;
}) {
  const w = useWords().results;
  const f = w.field;
  const [found, setFound] = useState<number | null>(null);
  const fields: F[] = [
    {
      ...{ k: "at", label: f.at, type: "choice" },
      of: (["7", "30"] as const).map((x) => ({ value: x, label: w.atBig[x] })),
    },
    ...(reel.two
      ? [
          {
            ...{ k: "hook", label: f.hook, type: "choice" as const },
            of: (["a", "b"] as const).map((x) => ({ value: x, label: w.hook[x] })),
          },
        ]
      : []),
    ...NUMBERS.map((k): F => ({ k, label: w.metric[k], type: "int", half: true })),
    { k: "watch", label: f.watch, type: "num", half: true },
    {
      ...{ k: "where", label: f.where, type: "pick", none: f.anywhere },
      of: WHERE.map((x) => ({ value: x, label: w.where[x] })),
    },
    { k: "day", label: f.day, type: "date" },
    { k: "link", label: f.link, type: "link" },
    { k: "note", label: f.note, type: "area", max: 1000, rows: 2 },
  ];
  return (
    <ThingWindow
      title={w.of}
      kind="result"
      thing={thing}
      start={{ at, day: reel.day, ...(reel.two && { hook: "a" }) }}
      fields={fields}
      name="none"
      fixed={() => ({ reel: reel.id, month: reel.month })}
      onClose={onClose}
    >
      {(x, set) => {
        const same = numbersOf(list).find(
          (y) =>
            y.id !== thing?.id &&
            y.reel === reel.id &&
            y.at === x.at &&
            (y.hook ?? "") === ((x.hook as string | undefined) ?? "") &&
            (y.where ?? "") === ((x.where as string | undefined) ?? ""),
        );
        return (
          <>
            <label className="field">
              <span>{w.paste}</span>
              <textarea
                className="input"
                dir="auto"
                rows={3}
                placeholder={w.pasteHint}
                onChange={(e) => {
                  const got = readNumbers(e.target.value) as Values;
                  setFound(e.target.value.trim() ? Object.keys(got).length : null);
                  set(got);
                }}
              />
              {found !== null && (
                <span className="mt" role="status">
                  {found ? w.pasted(found) : w.pasteNone}
                </span>
              )}
            </label>
            {same && (
              <p className="bk-twin" role="status">
                {w.twice} <Button onClick={() => onOpen(same)}>{w.twiceOpen}</Button>
              </p>
            )}
          </>
        );
      }}
    </ThingWindow>
  );
}
