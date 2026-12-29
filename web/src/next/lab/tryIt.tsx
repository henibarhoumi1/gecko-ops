import { useEffect, useState } from "react";
import type { Root } from "react-dom/client";
import { Store } from "../data/store";
import { codeIn } from "../offer/address";
import { crewIn } from "../shoot/address";
import { App } from "../pages/App";
import { labDevice, type Device } from "./device";
import { aDelivery } from "./aDelivery";
import { joinHub, startAgain } from "./hub";
import { PEOPLE, doing, emptyMonth, fullMonth, newStudio, oldCampaign, oldStudio } from "./people";
import { studioLife } from "./life";
import "./tryIt.css";

const WHO = "gecko-next-try-who";
const WAY = "gecko-next-try-way";
const SMALL = "gecko-next-try-phone";

const WHOS = [
  [PEOPLE.founder, "Heni, founder"],
  [PEOPLE.client, "Yasmine, client"],
  [PEOPLE.producer, "Nadia, producer"],
  [PEOPLE.editor, "Sami, editor"],
  ["", "Nobody"],
] as const;

/** The app on made-up people, in a preview. The screens, the rules and the saving are the real ones. */
export async function tryIt(root: Root, leave: () => void): Promise<Store> {
  const host = await joinHub(async (server) => {
    const { rows } = await server.db.query("select 1 from auth.users limit 1");
    if (rows.length) return;
    await newStudio(server);
    await oldCampaign(server);
    await oldStudio(server);
    if (localStorage.getItem(WAY) === "first") return;
    const at = await emptyMonth(server);
    const month = await doing(server).month(at.brand, "2027-02");
    await fullMonth(server, month);
    await studioLife(server, { brand: at.brand, month, before: at.month });
    await aDelivery(server);
  });
  const device = labDevice(host, {
    user: sessionStorage.getItem(WHO) ?? PEOPLE.founder,
    keep: (id) => sessionStorage.setItem(WHO, id ?? ""),
  });
  const store = new Store(device.wire);
  root.render(
    <>
      <App store={store} />
      {!codeIn(location.pathname) && !crewIn(location.pathname) && (
        <Bar device={device} leave={leave} />
      )}
    </>,
  );
  return store;
}

function Bar({ device, leave }: { device: Device; leave: () => void }) {
  const [who, setWho] = useState(sessionStorage.getItem(WHO) ?? PEOPLE.founder);
  const [signal, setSignal] = useState(true);
  const [small, setSmall] = useState(() => !!sessionStorage.getItem(SMALL));
  // A narrow window, drawn as if it were 390 wide. No window of a computer goes that small by itself.
  useEffect(() => {
    sessionStorage.setItem(SMALL, small ? "1" : "");
    const { style } = document.documentElement;
    style.zoom = small && innerWidth < 900 ? String(innerWidth / 390) : "";
    style.setProperty("--zoom", style.zoom || "1");
  }, [small]);
  device.wire.onWho((id) => setWho(id ?? ""));
  const again = async (way: "full" | "first") => {
    localStorage.setItem(WAY, way);
    sessionStorage.removeItem(WHO);
    for (const id of Object.values(PEOPLE)) indexedDB.deleteDatabase(`gecko-next-${id}`);
    // The database closes with the page, so it goes on the way back in.
    location.assign("/next/?try&again");
  };
  return (
    <aside className="try" aria-label="Try-it mode">
      <b>Made-up people</b>
      <select
        aria-label="You are"
        value={WHOS.some(([id]) => id === who) ? who : "x"}
        onChange={(e) => {
          device.be(e.target.value || null);
          history.pushState(null, "", "/next/");
          dispatchEvent(new PopStateEvent("popstate"));
        }}
      >
        {WHOS.map(([id, name]) => (
          <option key={name} value={id}>
            {name}
          </option>
        ))}
        {!WHOS.some(([id]) => id === who) && <option value="x">Whoever opened the link</option>}
      </select>
      <label>
        <input
          type="checkbox"
          checked={signal}
          onChange={(e) => {
            setSignal(e.target.checked);
            device.signal(e.target.checked);
          }}
        />
        Signal
      </label>
      <label>
        <input type="checkbox" checked={small} onChange={(e) => setSmall(e.target.checked)} />
        On a phone
      </label>
      <a href="/next/" target="_blank" rel="opener">
        Second window
      </a>
      <button type="button" onClick={() => void again("full")}>
        Start again
      </button>
      <button type="button" onClick={() => void again("first")}>
        First day
      </button>
      <button type="button" onClick={leave}>
        Leave
      </button>
    </aside>
  );
}

export { startAgain };
