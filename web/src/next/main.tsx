import { createRoot } from "react-dom/client";
import { readBackendConfig } from "@/lib/env";
import "./app.css";
import { Store } from "./data/store";
import { supabaseWire } from "./data/supabaseWire";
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
// build doesn't contain it.
const TRY = "gecko-next-try";
function tryIt() {
  sessionStorage.setItem(TRY, "1");
  location.assign("/next/");
}
if (
  __TRY_IT__ &&
  (sessionStorage.getItem(TRY) || new URLSearchParams(location.search).has("try"))
) {
  sessionStorage.setItem(TRY, "1");
  void import("./lab/tryIt").then(async (lab) => {
    if (new URLSearchParams(location.search).has("again")) await lab.startAgain();
    const store = await lab.tryIt(root, () => {
      sessionStorage.removeItem(TRY);
      location.assign("/next/");
    });
    listenForFaults(store);
  });
} else start();
