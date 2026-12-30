import { reason } from "../data/wire";
import type { Host } from "./device";
import { SHELF } from "./files";
import { LabServer } from "./server";

// The number follows the migrations: a studio kept from an older version of the database is left behind.
const NAME = "gecko-next-try-31";
const WHOLE = `${NAME}-whole`;

type Ask = { id: string; what: "call" | "openLink" | "hears"; args: unknown[] };
type Answer = { id: string; ok?: unknown; no?: { name: string; message: string } };
type Line = { topic: string; n: number };

/**
 * One database for every tab of the try-it mode. The first tab holds it, the others ask that one, so the founder in one
 * window and the client in another are really two people. If the first tab closes, the next one takes over.
 */
export async function joinHub(ready: (server: LabServer) => Promise<void>): Promise<Host> {
  const air = new BroadcastChannel(NAME);
  const listeners = new Set<{ topic: string; tell: (n: number) => void }>();
  const asked = new Map<string, { yes: (x: unknown) => void; no: (e: Error) => void }>();
  const hear = ({ topic, n }: Line) => listeners.forEach((l) => l.topic === topic && l.tell(n));
  let server: LabServer | null = null;
  let somebody!: () => void;
  const open = new Promise<void>((go) => (somebody = go));

  air.onmessage = async ({ data }: MessageEvent<Ask | Answer | Line | "here" | "anybody">) => {
    if (data === "here") return somebody();
    if (data === "anybody") return void (server && air.postMessage("here"));
    if ("topic" in data) return hear(data);
    if ("what" in data) {
      if (!server) return;
      try {
        const ok = await (server[data.what] as (...a: unknown[]) => Promise<unknown>)(...data.args);
        air.postMessage({ id: data.id, ok } satisfies Answer);
      } catch (e) {
        const { name, message } = e as Error;
        air.postMessage({ id: data.id, no: { name, message } } satisfies Answer);
      }
      return;
    }
    const waiting = asked.get(data.id);
    asked.delete(data.id);
    if (!waiting) return;
    if (data.no) waiting.no(reason({ status: 400, code: "P0001", message: data.no.message }));
    else waiting.yes(data.ok);
  };

  void navigator.locks.request(NAME, async () => {
    // A tab closed while the studio was still being filled leaves half a studio: it is made again from nothing.
    if (!localStorage.getItem(WHOLE)) await startAgain();
    const own = await LabServer.open(`idb://${NAME}`);
    await ready(own);
    localStorage.setItem(WHOLE, "1");
    // What one tab hears, every tab hears.
    own.hearAll((topic, n) => {
      hear({ topic, n });
      air.postMessage({ topic, n } satisfies Line);
    });
    server = own;
    somebody();
    air.postMessage("here");
    await new Promise(() => {}); // held until this tab closes
  });
  air.postMessage("anybody");
  await open;

  const ask = <T>(what: Ask["what"], args: unknown[]): Promise<T> => {
    if (server) return (server[what] as (...a: unknown[]) => Promise<T>)(...args);
    const id = crypto.randomUUID();
    return new Promise<T>((yes, no) => {
      asked.set(id, { yes: yes as (x: unknown) => void, no });
      air.postMessage({ id, what, args } satisfies Ask);
    });
  };
  return {
    call: (...args) => ask("call", args),
    openLink: (...args) => ask("openLink", args),
    hears: (...args) => ask("hears", args),
    hear(topic, tell) {
      const l = { topic, tell };
      listeners.add(l);
      return () => void listeners.delete(l);
    },
  };
}

/** Throws the made-up studio away. Only ever this one database, by its own name. */
export function startAgain(): Promise<void> {
  void globalThis.caches?.delete(SHELF);
  localStorage.removeItem(WHOLE);
  return new Promise((done) => {
    const gone = indexedDB.deleteDatabase(`/pglite/${NAME}`);
    gone.onsuccess = gone.onerror = gone.onblocked = () => done();
  });
}
