import { useEffect, useState } from "react";
import { BrowserRouter, Navigate, Route, Routes, useLocation } from "react-router-dom";
import type { Store } from "../data/store";
import { lookStore } from "../data/look";
import { StoreContext, useApp } from "../base/context";
import { Said, Stateful } from "../base/pieces";
import { Notes } from "../base/Notes";
import { Safe } from "../base/Safe";
import { NoCopy } from "../base/Trouble";
import { useWords } from "../words";
import { ClientMonth } from "./ClientMonth";

/** The client's own screens, on what the client would get, opened by Gecko. A page of its own, so every link inside stays inside. */
export function Look({ store: mine, person }: { store: Store; person: string }) {
  const [store] = useState(() => lookStore(mine.wire, person));
  useEffect(() => store.start(), [store]);
  return (
    <StoreContext.Provider value={store}>
      <BrowserRouter basename={`/next/as/${person}`}>
        <Safe store={store}>
          <Seen store={store} />
        </Safe>
        <Notes />
      </BrowserRouter>
    </StoreContext.Provider>
  );
}

function Seen({ store }: { store: Store }) {
  const { state } = useApp();
  const w = useWords();
  const { pathname } = useLocation();
  const home = store.home();
  const back = (
    <a className="btn" href="/next/">
      {w.look.back}
    </a>
  );
  if (state.phase === "starting") return null;
  if (state.phase === "out" || (!home && state.home.trouble && state.home.trouble !== "offline"))
    return (
      <main className="cl-page">
        <Stateful title={w.look.noTitle} act={back}>
          {w.look.no}
        </Stateful>
      </main>
    );
  if (!home?.me)
    return (
      <main className="cl-page">
        <NoCopy copy={state.home} />
      </main>
    );
  return (
    <>
      <aside className="look" aria-label={w.look.label}>
        <span>
          <b>
            <Said>{w.look.title(home.me.name)}</Said>
          </b>{" "}
          {w.look.lead}
        </span>
        {back}
      </aside>
      <Safe store={store} at={pathname}>
        <Routes>
          <Route path="/" element={<ClientMonth />} />
          <Route path="/months/:id" element={<ClientMonth />} />
          <Route path="/months/:id/:part" element={<ClientMonth />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </Safe>
    </>
  );
}
