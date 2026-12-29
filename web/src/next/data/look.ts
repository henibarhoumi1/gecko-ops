import { memoryShelf } from "./shelf";
import { Store } from "./store";
import { Refused, type Door, type Wire } from "./wire";

const READS: Door[] = ["next_home", "next_month", "next_form", "next_paper"];

/** The wire of somebody else, for looking only: what they would read comes through, nothing goes out in their name. */
export function lookWire(wire: Wire, person: string): Wire {
  const mark = (id: string | null) => id && `${id} as ${person}`;
  const no = () => Promise.reject(new Refused("only_looking"));
  return {
    ...wire,
    call<T>(door: Door, args: Record<string, unknown> = {}) {
      if (door === "next_problem") return wire.call<T>(door, args); // a fault of ours is still a fault
      if (!READS.includes(door)) return no();
      return wire.call<T>("next_as", {
        p_person: person,
        p_door: door,
        p_id: args.p_month ?? args.p_id ?? null,
      });
    },
    // Another name for the queue and the shelf: this page shares nothing with the one Gecko works on.
    who: async () => mark(await wire.who()),
    onWho: (tell) => wire.onWho((id) => tell(mark(id))),
    openLink: no,
    leave: no,
    put: no,
    start: no,
    part: no,
    done: no,
    keep: no,
    space: no,
    // Their line isn't ours to hear. Gecko's rings each time theirs does, with a number of its own: any ring means read again.
    hear: (topic, news, joined) =>
      wire.hear(topic.replace(/:client$/, ":gecko"), () => news(Infinity), joined),
  };
}

/** Everything a client's screens need, as that client, and nothing kept on this device. */
export const lookStore = (wire: Wire, person: string) =>
  new Store(lookWire(wire, person), { looking: true, shelf: async () => memoryShelf() });

const PATH = /^\/next\/as\/([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})(?:\/|$)/;
export const lookedAt = (path: string) => PATH.exec(path)?.[1] ?? null;
export const lookPath = (person: string, month: string) => `/next/as/${person}/months/${month}`;
