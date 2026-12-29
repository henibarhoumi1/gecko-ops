import { useState, type ReactNode } from "react";
import { Link, NavLink } from "react-router-dom";
import type { Home, Me } from "../data/types";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { Icon, Languages, Logo, Menu } from "../base/pieces";
import { monthName, useLang, useWords } from "../words";
import { NewMonth } from "./NewMonth";
import { People } from "./People";
import { Photo } from "./Photo";
import { Problems } from "./Problems";

export const mayRun = (me: Me | null | undefined) =>
  me?.role === "founder" || me?.role === "producer";

/** The team's frame: where you can go, and the months that are running. */
export function Team({ home, me, children }: { home: Home; me: Me; children: ReactNode }) {
  const { store } = useApp();
  const w = useWords();
  const lang = useLang();
  const [win, setWin] = useState<{
    what: "month" | "broke" | "team" | "photo";
    still: boolean;
  } | null>(null);
  const brand = (id: string) => home.brands.find((b) => b.id === id)?.name ?? "";
  const yeses = home.offers?.filter((o) => o.yes_at && !o.paid_at).length ?? 0;
  const role = me.role ? w.me.role[me.role] : "";

  return (
    <div className="team">
      <aside className="nav">
        <div className="nav-in">
          <div className="nav-top">
            <Link to="/" aria-label={w.app}>
              <Logo />
            </Link>
          </div>
          <nav aria-label={w.nav.pages}>
            <NavLink to="/" end className="row">
              <Icon name="sun" />
              <span>{w.today.title}</span>
            </NavLink>
            <NavLink to="/calendar" className="row">
              <Icon name="months" />
              <span>{w.calendar.title}</span>
            </NavLink>
            {mayRun(me) && <h2 className="nav-h">{w.today.sales}</h2>}
            {mayRun(me) && (
              <NavLink to="/leads" className="row">
                <Icon name="lead" />
                <span>{w.leads.title}</span>
                {!!home.due && (
                  <span className="count">
                    {home.due}
                    <span className="sr"> {w.leads.today}</span>
                  </span>
                )}
              </NavLink>
            )}
            {mayRun(me) && (
              <NavLink to="/sell" className="row">
                <Icon name="page" />
                <span>{w.offer.sell}</span>
                {yeses > 0 && (
                  <span className="count">
                    {yeses}
                    <span className="sr"> {w.offer.yeses}</span>
                  </span>
                )}
              </NavLink>
            )}
            {mayRun(me) && (
              <NavLink to="/docs" className="row">
                <Icon name="docs" />
                <span>{w.shelf.title}</span>
              </NavLink>
            )}
            <h2 className="nav-h">{w.today.production}</h2>
            <NavLink to="/months" end className="row">
              <Icon name="reels" />
              <span>{w.nav.months}</span>
            </NavLink>
            {home.months.map((m) => (
              <NavLink key={m.id} to={`/months/${m.id}`} className="row sub">
                <span>
                  <bdi>{brand(m.brand)}</bdi>, {monthName(m.name, lang, true)}
                </span>
              </NavLink>
            ))}
            {mayRun(me) && (
              <button
                type="button"
                className="row add"
                onClick={(e) => setWin({ what: "month", still: e.detail === 0 })}
              >
                <Icon name="plus" />
                <span>{w.months.new}</span>
              </button>
            )}
            {mayRun(me) && (
              <NavLink to="/shoots" className="row">
                <Icon name="camera" />
                <span>{w.shoots.title}</span>
              </NavLink>
            )}
            {mayRun(me) && (
              <NavLink to="/book" className="row">
                <Icon name="who" />
                <span>{w.book.title}</span>
              </NavLink>
            )}
            <h2 className="nav-h">{w.post.title}</h2>
            <NavLink to="/post" className="row">
              <Icon name="film" />
              <span>{w.post.menu}</span>
            </NavLink>
            {mayRun(me) && <h2 className="nav-h">{w.finance.studio}</h2>}
            {mayRun(me) && (
              <NavLink to="/finance" className="row">
                <Icon name="money" />
                <span>{w.finance.title}</span>
              </NavLink>
            )}
          </nav>
        </div>
        <div className="nav-me">
          <Menu
            side="up"
            label={w.nav.you}
            button={
              <>
                <Face name={me.name} photo={me.photo} />
                <span>
                  <bdi>{me.name}</bdi>
                </span>
                {!!home.problems && <span className="count">{home.problems}</span>}
              </>
            }
          >
            <p className="mt" style={{ padding: "6px 10px 2px" }}>
              {role}
            </p>
            <div style={{ padding: "2px 2px 4px" }}>
              <Languages />
            </div>
            <hr />
            <button
              type="button"
              className="pick"
              data-close
              onClick={(e) => setWin({ what: "photo", still: e.detail === 0 })}
            >
              {w.face.yours}
            </button>
            {me.role === "founder" && (
              <button
                type="button"
                className="pick"
                data-close
                onClick={(e) => setWin({ what: "team", still: e.detail === 0 })}
              >
                {w.team.title}
              </button>
            )}
            {me.role === "founder" && (
              <button
                type="button"
                className="pick"
                data-close
                onClick={(e) => setWin({ what: "broke", still: e.detail === 0 })}
              >
                {w.me.broke}
                {!!home.problems && <span className="count">{home.problems}</span>}
              </button>
            )}
            <button type="button" className="pick" onClick={() => void store.leave()}>
              {w.me.out}
              <Icon name="out" />
            </button>
          </Menu>
        </div>
      </aside>
      {children}
      {win?.what === "month" && <NewMonth still={win.still} onClose={() => setWin(null)} />}
      {win?.what === "photo" && <Photo still={win.still} onClose={() => setWin(null)} />}
      {win?.what === "team" && <People still={win.still} onClose={() => setWin(null)} />}
      {win?.what === "broke" && <Problems still={win.still} onClose={() => setWin(null)} />}
    </div>
  );
}
