// What this device keeps for one person: the presses and words still to send, and the last copy of what they saw.

export interface Parcel {
  id: string;
  /** Its place in the queue. The shelf gives it. */
  n?: number;
  door: "next_press" | "next_type" | "next_problem";
  args: Record<string, unknown>;
  at: number;
}

export interface Shelf {
  /** Adds a parcel at the end of the queue. */
  put(parcel: Parcel): Promise<Parcel>;
  /** Changes one that still waits. */
  set(parcel: Parcel): Promise<void>;
  drop(id: string): Promise<void>;
  /** Everything that waits, in order. */
  queue(): Promise<Parcel[]>;
  keep(key: string, value: unknown): Promise<void>;
  kept<T>(key: string): Promise<T | undefined>;
  /** Forgets what was seen, never what waits. */
  forget(): Promise<void>;
}

/** For a private window that refuses to store anything: it works, and lasts as long as the page. */
export function memoryShelf(): Shelf {
  let n = 0;
  const parcels = new Map<string, Parcel>();
  const things = new Map<string, unknown>();
  const copy = <T>(x: T): T => structuredClone(x);
  return {
    put: async (p) => {
      const placed = { ...copy(p), n: ++n };
      parcels.set(p.id, placed);
      return copy(placed);
    },
    set: async (p) => void (parcels.has(p.id) && parcels.set(p.id, copy(p))),
    drop: async (id) => void parcels.delete(id),
    queue: async () => copy([...parcels.values()].sort((a, b) => a.n! - b.n!)),
    keep: async (key, value) => void things.set(key, copy(value)),
    kept: async <T>(key: string) => copy(things.get(key)) as T | undefined,
    forget: async () => things.clear(),
  };
}

const ask = <T>(r: IDBRequest<T>) =>
  new Promise<T>((yes, no) => {
    r.onsuccess = () => yes(r.result);
    r.onerror = () => no(r.error);
  });
/** A write counts once the device says it is on the disk, not when it was asked. */
const done = (tx: IDBTransaction) =>
  new Promise<void>((yes, no) => {
    tx.oncomplete = () => yes();
    tx.onerror = () => no(tx.error);
    tx.onabort = () => no(tx.error);
  });

/** One database per person, so what one person typed can never go out under another name. */
export async function openShelf(person: string): Promise<Shelf> {
  try {
    const opening = indexedDB.open(`gecko-next-${person}`, 1);
    opening.onupgradeneeded = () => {
      const parcels = opening.result.createObjectStore("parcels", {
        keyPath: "n",
        autoIncrement: true,
      });
      parcels.createIndex("id", "id", { unique: true });
      opening.result.createObjectStore("things");
    };
    const db = await ask(opening);
    const place = async (tx: IDBTransaction, id: string) =>
      ask(tx.objectStore("parcels").index("id").getKey(id));
    return {
      async put(p) {
        const tx = db.transaction("parcels", "readwrite", { durability: "strict" });
        const n = await ask(tx.objectStore("parcels").add(p));
        await done(tx);
        return { ...p, n: Number(n) };
      },
      async set(p) {
        const tx = db.transaction("parcels", "readwrite");
        if ((await place(tx, p.id)) !== undefined) tx.objectStore("parcels").put(p);
        await done(tx);
      },
      async drop(id) {
        const tx = db.transaction("parcels", "readwrite");
        const key = await place(tx, id);
        if (key !== undefined) tx.objectStore("parcels").delete(key);
        await done(tx);
      },
      queue: () => ask<Parcel[]>(db.transaction("parcels").objectStore("parcels").getAll()),
      async keep(key, value) {
        const tx = db.transaction("things", "readwrite");
        tx.objectStore("things").put(value, key);
        await done(tx);
      },
      kept: <T>(key: string) =>
        ask<T | undefined>(db.transaction("things").objectStore("things").get(key)),
      async forget() {
        const tx = db.transaction("things", "readwrite");
        tx.objectStore("things").clear();
        await done(tx);
      },
    };
  } catch {
    return memoryShelf();
  }
}
