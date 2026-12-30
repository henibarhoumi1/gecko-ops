import { useEffect, useState, type ReactNode } from "react";
import { Link, NavLink, useLocation } from "react-router-dom";
import type { Home, Me } from "../data/types";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { useNarrow } from "../base/narrow";
import { usePlace } from "../base/place";
import { Icon, Languages, Logo, Menu } from "../base/pieces";
import { PAGES } from "../studio/cast";
import { monthName, useLang, useWords } from "../words";
import { Box } from "./Box";
import { NewMonth } from "./NewMonth";
import { People } from "./People";
import { Photo } from "./Photo";
import { Problems } from "./Problems";

const BOOK_ICONS = {
  models: "who",
  ugc: "phone",
  crew: "team",
  studios: "lamp",
  locations: "pin",
  gear: "box",
} as const;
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
  const [box, setBox] = useState(false);
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if (e.key.toLowerCase() !== "k" || !(e.metaKey || e.ctrlKey) || e.altKey || e.shiftKey)
        return;
      // One window at a time: a box over a form would lose what is in it.
      if (document.querySelector("dialog[open]")) return;
      e.preventDefault();
      setBox(true);
    };
    document.addEventListener("keydown", key);
    return () => document.removeEventListener("keydown", key);
  }, []);
  // This browser is one of ours: a client's page opened in it, on whatever address, isn't a client's visit.
  useEffect(() => void store.wire.ours().catch(() => {}), [store]);
  const narrow = useNarrow();
  const [open, setOpen] = useState(false);
  const { key } = useLocation();
  usePlace();
  // On a phone the menu covers the page, so choosing one closes it.
  useEffect(() => setOpen(false), [key]);
  // The menu is longer than a laptop: the page you are on stays in sight.
  useEffect(() => {
    document.querySelector(".nav-in [aria-current=page]")?.scrollIntoView?.({ block: "nearest" });
  }, [key, open]);
  const brand = (id: string) => home.brands.find((b) => b.id === id)?.name ?? "";
  const yeses = home.offers?.filter((o) => o.yes_at && !o.paid_at).length ?? 0;
  const role = me.role ? w.me.role[me.role] : "";

  return (
    <div className="team">
      <aside className="nav" hidden={narrow && !open}>
        <div className="nav-in">
          <div className="nav-top">
            <Link to="/" aria-label={w.app}>
              <Logo />
            </Link>
          </div>
          <button type="button" className="row find" onClick={() => setBox(true)}>
            <Icon name="search" />
            <span>{w.box.open}</span>
            <kbd aria-hidden="true">{/Mac|iP/.test(navigator.platform) ? "⌘K" : "Ctrl K"}</kbd>
          </button>
          <nav aria-label={w.nav.pages}>
            <NavLink to="/" end className="row">
              <Icon name="sun" />
              <span>{w.today.title}</span>
            </NavLink>
            <NavLink to="/calendar" className="row">
              <Icon name="months" />
              <span>{w.calendar.title}</span>
            </NavLink>
            <NavLink to="/tasks" className="row">
              <Icon name="check" />
              <span>{w.tasks.title}</span>
            </NavLink>
            {mayRun(me) && <h2 className="nav-h">{w.space.menu}</h2>}
            {mayRun(me) && (
              <NavLink to="/brands" end className="row">
                <Icon name="two" />
                <span>{w.space.all}</span>
              </NavLink>
            )}
            {mayRun(me) &&
              home.brands
                .filter((b) => home.months.some((m) => m.brand === b.id))
                .map((b) => (
                  <NavLink key={b.id} to={`/brands/${b.id}`} className="row sub">
                    <span>
                      <bdi>{b.name}</bdi>
                    </span>
                  </NavLink>
                ))}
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
            {mayRun(me) && <h2 className="nav-h">{w.cast.menu}</h2>}
            {mayRun(me) &&
              PAGES.map((p) => (
                <NavLink key={p} to={`/book/${p}`} className="row">
                  <Icon name={BOOK_ICONS[p]} />
                  <span>{w.cast.pages[p]}</span>
                </NavLink>
              ))}
            <h2 className="nav-h">{w.post.title}</h2>
            <NavLink to="/post" className="row">
              <Icon name="film" />
              <span>{w.post.menu}</span>
            </NavLink>
            {me.role === "founder" && (
              <NavLink to="/deliveries" className="row">
                <Icon name="check" />
                <span>{w.delivery.title}</span>
              </NavLink>
            )}
            {mayRun(me) && (
              <NavLink to="/results" className="row">
                <Icon name="chart" />
                <span>{w.results.title}</span>
              </NavLink>
            )}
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
            {mayRun(me) && (
              <Link to="/settings" className="pick" data-close>
                {w.set.title}
              </Link>
            )}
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
      {narrow && (
        <Tabs boss={mayRun(me)} due={home.due} open={open} onMenu={() => setOpen(!open)} />
      )}
      {box && <Box onClose={() => setBox(false)} />}
      {win?.what === "month" && <NewMonth still={win.still} onClose={() => setWin(null)} />}
      {win?.what === "photo" && <Photo still={win.still} onClose={() => setWin(null)} />}
      {win?.what === "team" && <People still={win.still} onClose={() => setWin(null)} />}
      {win?.what === "broke" && <Problems still={win.still} onClose={() => setWin(null)} />}
    </div>
  );
}

/** A phone: the pages of every day under the thumb, and the rest behind one press. */
function Tabs({
  boss,
  due,
  open,
  onMenu,
}: {
  boss: boolean;
  due?: number;
  open: boolean;
  onMenu: () => void;
}) {
  const w = useWords();
  const pages = [
    { to: "/", icon: "sun", name: w.today.title },
    { to: "/calendar", icon: "months", name: w.calendar.title },
    ...(boss
      ? ([
          { to: "/leads", icon: "lead", name: w.leads.title },
          { to: "/shoots", icon: "camera", name: w.shoots.title },
        ] as const)
      : ([
          { to: "/months", icon: "reels", name: w.nav.months },
          { to: "/post", icon: "film", name: w.post.menu },
        ] as const)),
  ] as const;
  return (
    <nav className="tabs" aria-label={w.nav.quick}>
      {pages.map((p) => (
        <NavLink key={p.to} to={p.to} end={p.to === "/"}>
          <Icon name={p.icon} />
          <span>{p.name}</span>
          {p.to === "/leads" && !!due && <i>{due}</i>}
        </NavLink>
      ))}
      <button type="button" aria-expanded={open} onClick={onMenu}>
        <Icon name={open ? "x" : "page"} />
        <span>{w.nav.menu}</span>
      </button>
    </nav>
  );
}
