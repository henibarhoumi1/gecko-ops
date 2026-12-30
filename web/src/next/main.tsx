import { createRoot } from "react-dom/client";
import { readBackendConfig } from "@/lib/env";
import "./app.css";
import "./write.css";
import "./feel.css";
import { Store } from "./data/store";
import { supabaseWire } from "./data/supabaseWire";
import { lookedAt } from "./data/look";
import { keepOffline } from "./offline/keep";
import { codeIn } from "./offer/address";
import { crewIn } from "./shoot/address";
import { App } from "./pages/App";

const root = createRoot(document.getElementById("root")!);

/** An error nobody caught still reports itself. */
function listenForFaults(store: Store) {
  window.addEventListener("error", (e) => store.report(e.error ?? e.message));
  window.addEventListener("unhandledrejection", (e) => store.report(e.reason));
}

function start() {
  const config = readBackendConfig(import.meta.env);
  if (!config) throw new Error("This build is not connected to a database.");
  const store = new Store(supabaseWire(config));
  listenForFaults(store);
  root.render(<App store={store} tryIt={__TRY_IT__ ? tryIt : undefined} />);
}

// Previews only (vite.config.ts): the same screens on made-up people, with the whole database inside the page. The live
// build doesn't contain it. A client's link made in there opens in there too, in whatever tab.
const TRY = "gecko-next-try";
function tryIt() {
  sessionStorage.setItem(TRY, "1");
  location.assign("/next/");
}
function trying(): boolean {
  const asked = new URLSearchParams(location.search).has("try") || sessionStorage.getItem(TRY);
  const link =
    (location.pathname === "/next/open" ||
      codeIn(location.pathname) ||
      crewIn(location.pathname)) &&
    localStorage.getItem(TRY);
  if (link && !asked) sessionStorage.setItem(`${TRY}-who`, "");
  const look = lookedAt(location.pathname) && localStorage.getItem(TRY);
  if (asked || link || look) sessionStorage.setItem(TRY, "1");
  return !!(asked || link || look);
}
if (__TRY_IT__ && trying()) {
  localStorage.setItem(TRY, "1");
  root.render(<p style={{ padding: 24, font: "14px sans-serif" }}>Opening the made-up studio</p>);
  void import("./lab/tryIt").then(async (lab) => {
    if (new URLSearchParams(location.search).has("again")) {
      await lab.startAgain();
      history.replaceState(null, "", "/next/"); // a refresh doesn't start again
    }
    const store = await lab.tryIt(root, () => {
      sessionStorage.removeItem(TRY);
      localStorage.removeItem(TRY);
      location.assign("/next/");
    });
    listenForFaults(store);
  });
} else start();
if (import.meta.env.PROD) keepOffline();
