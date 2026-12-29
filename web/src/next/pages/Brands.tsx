import { useState } from "react";
import { Link, Navigate } from "react-router-dom";
import { Face } from "../base/Face";
import { Said, Stateful } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import type { BrandRow, Brands as All } from "../studio/brands";
import { useList } from "../studio/things";
import { useWords } from "../words";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** Every brand on one page: who is with us, and who has a proposal. */
export function Brands() {
  const { store, list, copy } = useList<All>("brands");
  const w = useWords().brands;
  const [find, setFind] = useState("");
  useTitle(w.title);
  if (!mayRun(store.home()?.me)) return <Navigate to="/" replace />;
  const all = (list?.items ?? []).filter((b) =>
    [b.name, b.who, b.city].join(" ").toLowerCase().includes(find.trim().toLowerCase()),
  );
  const [ours, not] = [all.filter((b) => b.months), all.filter((b) => !b.months)];
  const row = (b: BrandRow) => (
    <li key={b.id}>
      <Link to={`/brands/${b.id}`}>
        <Face name={b.name} photo={b.logo} />
        <span>
          <b>
            <Said>{b.name}</Said>
          </b>
          <span className="mt">
            <Said>{[b.who, b.city, b.offer && w.offered(b.offer)].filter(Boolean).join(", ")}</Said>
          </span>
        </span>
        <span className="mt">
          {[b.months > 0 && w.months(b.months), b.live > 0 && w.live(b.live)]
            .filter(Boolean)
            .join(", ")}
        </span>
      </Link>
    </li>
  );
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
      </header>
      <main className="page">
        <div className="page-in">
          {!list ? (
            <NoCopy copy={copy} />
          ) : !list.items.length ? (
            <Stateful title={w.empty}>{w.lead}</Stateful>
          ) : (
            <>
              <OldCopy copy={copy} />
              <input
                className="input br-find"
                type="search"
                aria-label={w.find}
                placeholder={w.find}
                value={find}
                onChange={(e) => setFind(e.target.value)}
              />
              {!all.length && <p className="mt">{w.none}</p>}
              {ours.length > 0 && (
                <section className="ta-g">
                  <h2 className="h2">{w.with}</h2>
                  <ul className="to-list br">{ours.map(row)}</ul>
                </section>
              )}
              {not.length > 0 && (
                <section className="ta-g">
                  <h2 className="h2">{w.before}</h2>
                  <ul className="to-list br">{not.map(row)}</ul>
                </section>
              )}
            </>
          )}
        </div>
      </main>
    </div>
  );
}
