import { useCallback, useMemo, useState } from "react";
import { Button } from "./Button";

/**
 * Picking several things at once, then deciding what to do with them: one pattern for every list
 * (scripts, ideas, tasks, blocks of the day, payments). Ids that leave the list drop out on their own.
 */
export function useSelection(ids: readonly string[]) {
  const [picked, setPicked] = useState<ReadonlySet<string>>(new Set());
  const present = useMemo(() => new Set(ids), [ids]);
  const selected = useMemo(() => [...picked].filter((id) => present.has(id)), [picked, present]);
  const toggle = useCallback(
    (id: string, on?: boolean) =>
      setPicked((old) => {
        const next = new Set(old);
        if (on ?? !next.has(id)) next.add(id);
        else next.delete(id);
        return next;
      }),
    [],
  );
  const clear = useCallback(() => setPicked(new Set()), []);
  const all = useCallback(() => setPicked(new Set(ids)), [ids]);
  return {
    selected,
    count: selected.length,
    has: (id: string) => picked.has(id) && present.has(id),
    toggle,
    clear,
    all,
    allOn: ids.length > 0 && selected.length === ids.length,
  };
}

export type Selection = ReturnType<typeof useSelection>;

export interface BulkAction {
  label: string;
  run: (ids: string[]) => unknown;
  /** Asks once more before running: for anything that deletes. */
  confirm?: string;
}

/** The bar that appears once something is picked: how many, the actions, select all, clear. */
export function BulkBar({
  selection,
  total,
  actions,
  noun = ["item", "items"],
}: {
  selection: Selection;
  total: number;
  actions: BulkAction[];
  noun?: [string, string];
}) {
  const [asking, setAsking] = useState<BulkAction | null>(null);
  const [busy, setBusy] = useState(false);
  if (selection.count === 0) return null;
  const run = async (action: BulkAction) => {
    setBusy(true);
    try {
      await action.run(selection.selected);
      selection.clear();
    } finally {
      setBusy(false);
      setAsking(null);
    }
  };
  return (
    <div className="bulk-bar" role="region" aria-label="Selected">
      <strong>
        {selection.count} {selection.count === 1 ? noun[0] : noun[1]}
      </strong>
      {asking ? (
        <>
          <span className="small">{asking.confirm}</span>
          <Button disabled={busy} onClick={() => void run(asking)}>
            {asking.label}
          </Button>
          <Button variant="secondary" disabled={busy} onClick={() => setAsking(null)}>
            Keep them
          </Button>
        </>
      ) : (
        <>
          {actions.map((a) => (
            <Button
              key={a.label}
              variant="secondary"
              className="btn-small"
              disabled={busy}
              onClick={() => (a.confirm ? setAsking(a) : void run(a))}
            >
              {a.label}
            </Button>
          ))}
          {!selection.allOn && total > selection.count && (
            <Button variant="link" onClick={selection.all}>
              Select all {total}
            </Button>
          )}
          <Button variant="link" onClick={selection.clear}>
            Clear
          </Button>
        </>
      )}
    </div>
  );
}

/** The round tick on a card or a row. */
export function PickBox({
  on,
  onChange,
  label,
}: {
  on: boolean;
  onChange: (on: boolean) => void;
  label: string;
}) {
  return (
    <label className="pick-box" onClick={(e) => e.stopPropagation()}>
      <input type="checkbox" checked={on} onChange={(e) => onChange(e.target.checked)} />
      <span className="visually-hidden">{label}</span>
    </label>
  );
}
