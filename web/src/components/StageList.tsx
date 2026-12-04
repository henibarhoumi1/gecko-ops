import { Fragment, useMemo, useState, type ReactNode } from "react";
import { BulkBar, PickBox, useSelection, type BulkAction } from "./Selection";
import { Sheet } from "./Sheet";

export interface StageGroup<T> {
  key: string;
  title: string;
  items: T[];
}

/** What a list shows of one item in its compact views. */
export interface ItemSummary {
  title: string;
  sub?: string;
  body?: string;
  chips?: string[];
}

export type StageView = "cards" | "rows" | "grid";

function readView(id: string): StageView {
  try {
    const v = localStorage.getItem(`gecko.view.${id}`);
    return v === "rows" || v === "grid" ? v : "cards";
  } catch {
    return "cards";
  }
}

function keepView(id: string, view: StageView) {
  try {
    localStorage.setItem(`gecko.view.${id}`, view);
  } catch {
    // Not kept on this device.
  }
}

/**
 * One layout for every list that moves through stages (ideas, scripts, cuts), the same for the team
 * and the client: what this page is for and the add button, the form when adding, then each stage
 * with its count. Only the words, the actions and who can add differ between the two sides.
 *
 * With `summary`, the list can also show as rows or a grid of small cards (kept per list on this
 * device); a tap opens the full card in a side sheet. With `bulk`, items can be picked several at a
 * time and acted on together.
 */
export function StageList<T>({
  lede,
  action,
  form,
  empty,
  groups,
  layout = "cards",
  itemKey,
  renderItem,
  viewId,
  summary,
  bulk,
  noun,
}: {
  lede: ReactNode;
  /** The add button, when the reader can add. */
  action?: ReactNode;
  /** The add form, while it's open. */
  form?: ReactNode;
  empty: ReactNode;
  groups: StageGroup<T>[];
  /** Cards side by side (ideas, scripts) or rows in a list (cuts: each item renders its own <li>). */
  layout?: "cards" | "rows";
  itemKey: (item: T) => string;
  renderItem: (item: T) => ReactNode;
  /** Where the chosen view is kept: one name per list ("team-scripts"). */
  viewId?: string;
  /** The compact views: what a row or a small card shows. */
  summary?: (item: T) => ItemSummary;
  /** Actions on several items at once. */
  bulk?: BulkAction[];
  noun?: [string, string];
}) {
  const [view, setViewState] = useState<StageView>(() =>
    summary && viewId ? readView(viewId) : "cards",
  );
  const setView = (v: StageView) => {
    setViewState(v);
    if (viewId) keepView(viewId, v);
  };
  const all = useMemo(() => groups.flatMap((g) => g.items), [groups]);
  const ids = useMemo(() => all.map(itemKey), [all, itemKey]);
  const selection = useSelection(ids);
  const [open, setOpen] = useState<string | null>(null);
  const opened = open ? all.find((item) => itemKey(item) === open) : undefined;
  const picking = Boolean(bulk?.length);
  const compact = summary && view !== "cards" && layout === "cards";

  const pick = (item: T, label: string) =>
    picking ? (
      <PickBox
        on={selection.has(itemKey(item))}
        onChange={(on) => selection.toggle(itemKey(item), on)}
        label={label}
      />
    ) : null;

  return (
    <section className="tab-body">
      <div className="page-head">
        <p className="lede">{lede}</p>
        {!form && action}
      </div>
      {form}
      {(summary || picking) && all.length > 0 && (
        <div className="stage-tools">
          {picking && selection.count === 0 && (
            <button type="button" className="chip-toggle" onClick={selection.all}>
              Select…
            </button>
          )}
          {summary && layout === "cards" && (
            <div className="seg-row view-switch" role="group" aria-label="View">
              {(
                [
                  ["cards", "Full"],
                  ["rows", "List"],
                  ["grid", "Grid"],
                ] as const
              ).map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  aria-pressed={view === id}
                  onClick={() => setView(id)}
                >
                  {label}
                </button>
              ))}
            </div>
          )}
        </div>
      )}
      {bulk && <BulkBar selection={selection} total={all.length} actions={bulk} noun={noun} />}
      {groups.length === 0 && !form && <p className="muted empty-state">{empty}</p>}
      {groups.map((group) => (
        <div key={group.key} className="group">
          <h2>
            {group.title} <span className="count">{group.items.length}</span>
          </h2>
          {layout === "rows" ? (
            <ul className="cut-list">
              {group.items.map((item) => (
                <Fragment key={itemKey(item)}>{renderItem(item)}</Fragment>
              ))}
            </ul>
          ) : compact ? (
            <ul className={view === "rows" ? "stage-rows" : "stage-grid"}>
              {group.items.map((item) => {
                const s = summary(item);
                const id = itemKey(item);
                const on = selection.has(id);
                return (
                  <li
                    key={id}
                    className={`${view === "rows" ? "stage-row" : "stage-tile"}${on ? " is-picked" : ""}`}
                  >
                    {pick(item, s.title) ?? <span />}
                    <button type="button" className="stage-row-main" onClick={() => setOpen(id)}>
                      <strong dir="auto">{s.title}</strong>
                      {s.sub && (
                        <span className="small" dir="auto">
                          {s.sub}
                        </span>
                      )}
                      {view === "grid" && s.body && (
                        <span className="stage-tile-body" dir="auto">
                          {s.body}
                        </span>
                      )}
                    </button>
                    {s.chips && s.chips.length > 0 && (
                      <span className="stage-chips">
                        {s.chips.map((c) => (
                          <span key={c} className="stage-chip">
                            {c}
                          </span>
                        ))}
                      </span>
                    )}
                  </li>
                );
              })}
            </ul>
          ) : (
            <div className={`concepts${picking ? " cards-pickable" : ""}`}>
              {group.items.map((item) =>
                picking ? (
                  <div
                    key={itemKey(item)}
                    className={`stage-item${selection.has(itemKey(item)) ? " is-picked" : ""}`}
                  >
                    {pick(item, summary?.(item).title ?? "")}
                    {renderItem(item)}
                  </div>
                ) : (
                  <Fragment key={itemKey(item)}>{renderItem(item)}</Fragment>
                ),
              )}
            </div>
          )}
        </div>
      ))}
      {opened !== undefined && summary && (
        <Sheet title={summary(opened).title} onClose={() => setOpen(null)} wide>
          {renderItem(opened)}
        </Sheet>
      )}
    </section>
  );
}
