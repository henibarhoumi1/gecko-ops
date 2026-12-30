import { Suspense, lazy, useEffect, type ReactNode } from "react";
import { BrowserRouter, Navigate, Route, Routes, useLocation } from "react-router-dom";
import type { Store } from "../data/store";
import { StoreContext, useApp } from "../base/context";
import { Button, Languages, Logo, Stateful, Waiting } from "../base/pieces";
import { NoCopy } from "../base/Trouble";
import { Going } from "../base/Going";
import { Notes } from "../base/Notes";
import { Safe } from "../base/Safe";
import { got } from "../base/part";
import { useWords } from "../words";
import { Begin } from "./Begin";
import { ClientMonth } from "./ClientMonth";
import { Months } from "./Months";
import { MovingIn } from "./Moving";
import { Settings } from "./Settings";
import { OpenLink } from "./OpenLink";
import { SignIn } from "./SignIn";
import { Book } from "./Book";
import { Brands } from "./Brands";
import { ReportPage } from "./ReportPage";
import { Tasks } from "./Tasks";
import { Calendar } from "./Calendar";
import { Finance } from "./Finance";
import { Leads } from "./Leads";
import { Today } from "./Today";
import { Post } from "./Post";
import { Docs, DocPage } from "./Docs";
import { Deliveries, DeliveryDesk } from "./Deliveries";
import { Sell } from "./Sell";
import { Shoots } from "./Shoots";
import { DayPage } from "./DayPage";
import { PaperDesk } from "./PaperDesk";
import { Team } from "./Team";
import { codeIn, isDelivery } from "../offer/address";
import { crewIn } from "../shoot/address";
import { lookedAt } from "../data/look";
import { Look } from "./Look";

// The page to write on is heavy, and a client never needs it. Gecko gets it as soon as the first screen is there.
const write = () => import("./MonthPage");
const MonthPage = lazy(() => got(write).then((m) => ({ default: m.MonthPage })));
// A lead opens this and nothing else, on a phone. The rest of the app doesn't come with it.
const Results = lazy(() => got(() => import("./Results")).then((m) => ({ default: m.Results })));
const BrandPage = lazy(() =>
  got(() => import("./BrandPage")).then((m) => ({ default: m.BrandPage })),
);
const ScriptsPage = lazy(() =>
  got(() => import("./ScriptsPage")).then((m) => ({ default: m.ScriptsPage })),
);
const OfferPage = lazy(() =>
  got(() => import("./OfferPage")).then((m) => ({ default: m.OfferPage })),
);
const CrewPage = lazy(() => got(() => import("./CrewPage")).then((m) => ({ default: m.CrewPage })));

const DeliveryPage = lazy(() =>
  got(() => import("./DeliveryPage")).then((m) => ({ default: m.DeliveryPage })),
);

export function App({ store, tryIt }: { store: Store; tryIt?: () => void }) {
  const person = lookedAt(location.pathname);
  useEffect(() => (person ? undefined : store.start()), [store, person]);
  const code = codeIn(location.pathname);
  const crew = crewIn(location.pathname);
  if (person) return <Look store={store} person={person} />;
  if (code || crew)
    return (
      <StoreContext.Provider value={store}>
        <Safe store={store}>
          <Suspense fallback={<Waiting />}>
            {code ? (
              isDelivery(code) ? (
                <DeliveryPage code={code} />
              ) : (
                <OfferPage code={code} />
              )
            ) : (
              <CrewPage code={crew!} />
            )}
          </Suspense>
        </Safe>
      </StoreContext.Provider>
    );
  return (
    <StoreContext.Provider value={store}>
      <BrowserRouter basename="/next">
        <Safe store={store}>
          <Routes>
            <Route path="/open" element={<OpenLink />} />
            <Route path="*" element={<Inside tryIt={tryIt} />} />
          </Routes>
        </Safe>
        <Notes />
        <Going />
      </BrowserRouter>
    </StoreContext.Provider>
  );
}

/** A page with nothing around it but the logo and the two languages. */
export function Alone({ children, wide }: { children: ReactNode; wide?: boolean }) {
  return (
    <div className="alone">
      <div className="alone-top">
        <Logo />
        <Languages />
      </div>
      <main className={wide ? "wide" : undefined}>{children}</main>
    </div>
  );
}

function Inside({ tryIt }: { tryIt?: () => void }) {
  const { store, state } = useApp();
  const w = useWords();
  const { pathname } = useLocation();
  const home = store.home();
  const gecko = home?.me?.side === "gecko";
  useEffect(() => {
    if (!gecko) return;
    void write().catch(() => {});
    // The pages behind the menu come in quietly, so opening one is at once.
    if (!import.meta.env.PROD) return;
    const wait = setTimeout(() => {
      void Promise.all([import("./BrandPage"), import("./Results"), import("./ScriptsPage")]).catch(
        () => {},
      );
    }, 2500);
    return () => clearTimeout(wait);
  }, [gecko]);

  if (state.phase === "starting") return null;
  if (state.phase === "out") return <SignIn tryIt={tryIt} />;
  if (!home)
    return (
      <Alone wide>
        <NoCopy copy={state.home} />
      </Alone>
    );
  if (!home.me)
    return (
      <Alone wide>
        {home.may_begin ? (
          <Begin />
        ) : (
          <Stateful
            title={w.nobody.title}
            act={<Button onClick={() => void store.leave()}>{w.me.out}</Button>}
          >
            {w.nobody.lead}
          </Stateful>
        )}
      </Alone>
    );
  if (home.me.side === "client")
    return (
      <Safe store={store} at={pathname}>
        <Routes>
          <Route path="/" element={<ClientMonth />} />
          <Route path="/months/:id" element={<ClientMonth />} />
          <Route path="/months/:id/:part" element={<ClientMonth />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </Safe>
    );
  return (
    <Team home={home} me={home.me}>
      <Safe store={store} at={pathname}>
        <Routes>
          <Route path="/" element={<Today />} />
          <Route path="/post" element={<Post />} />
          <Route path="/calendar" element={<Calendar />} />
          <Route path="/months" element={<Months />} />
          <Route
            path="/months/:id"
            element={
              <Suspense fallback={<PageWaiting />}>
                <MonthPage />
              </Suspense>
            }
          />
          <Route path="/shoots" element={<Shoots />} />
          <Route path="/shoots/:id" element={<DayPage />} />
          <Route
            path="/months/:id/scripts"
            element={
              <Suspense fallback={<PageWaiting />}>
                <ScriptsPage />
              </Suspense>
            }
          />
          <Route
            path="/results"
            element={
              <Suspense fallback={<PageWaiting />}>
                <Results />
              </Suspense>
            }
          />
          <Route path="/results/:month" element={<ReportPage />} />
          <Route path="/tasks" element={<Tasks />} />
          <Route path="/brands" element={<Brands />} />
          <Route
            path="/brands/:brand/:part?"
            element={
              <Suspense fallback={<PageWaiting />}>
                <BrandPage />
              </Suspense>
            }
          />
          <Route path="/book" element={<Book />} />
          <Route path="/book/:page" element={<Book />} />
          <Route path="/finance" element={<Finance />} />
          <Route path="/finance/:id" element={<PaperDesk />} />
          <Route path="/leads" element={<Leads />} />
          <Route path="/docs" element={<Docs />} />
          <Route path="/docs/:id" element={<DocPage />} />
          <Route path="/settings" element={<Settings />} />
          <Route path="/moving" element={<MovingIn />} />
          <Route path="/sell" element={<Sell />} />
          <Route path="/deliveries" element={<Deliveries />} />
          <Route path="/deliveries/:id" element={<DeliveryDesk />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </Safe>
    </Team>
  );
}

/** A page still on its way: the frame stands, and only its inside is awaited. */
function PageWaiting() {
  return (
    <div className="mid">
      <header className="top" />
      <main className="page">
        <div className="page-in">
          <Waiting />
        </div>
      </main>
    </div>
  );
}
