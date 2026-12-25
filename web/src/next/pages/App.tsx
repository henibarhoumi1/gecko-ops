import { useEffect, type ReactNode } from "react";
import { BrowserRouter, Navigate, Route, Routes, useLocation } from "react-router-dom";
import type { Store } from "../data/store";
import { StoreContext, useApp } from "../base/context";
import { Button, Languages, Logo, Stateful } from "../base/pieces";
import { NoCopy } from "../base/Trouble";
import { Notes } from "../base/Notes";
import { Safe } from "../base/Safe";
import { useWords } from "../words";
import { Begin } from "./Begin";
import { ClientMonth } from "./ClientMonth";
import { MonthPage } from "./MonthPage";
import { Months } from "./Months";
import { OpenLink } from "./OpenLink";
import { SignIn } from "./SignIn";
import { Team } from "./Team";

export function App({ store, tryIt }: { store: Store; tryIt?: () => void }) {
  useEffect(() => store.start(), [store]);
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
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </Safe>
    );
  return (
    <Team home={home} me={home.me}>
      <Safe store={store} at={pathname}>
        <Routes>
          <Route path="/" element={<Months />} />
          <Route path="/months/:id" element={<MonthPage />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </Safe>
    </Team>
  );
}
