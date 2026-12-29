import { useCallback, useEffect, useRef, useState } from "react";
import type { Wire } from "../data/wire";
import { Offline } from "../data/wire";
import { kindOf, titleOf } from "./delivery";
import { readPicture, readVideo } from "./media";

export interface Going {
  id: string;
  name: string;
  size: number;
  state: "waits" | "reads" | "goes" | "up" | "failed" | "cantPlay";
}
type Job = Going & { file: File; pos: number };

/** Two at a time: a home connection gives each its share, and one slow video doesn't hold the others. */
const LANES = 2;
const TRIES = 4;

/** Everything that was dropped, going up by itself. A lost signal is tried again; what still fails says so and waits for a press. */
export function useUploads(
  wire: Wire,
  delivery: string,
  onUp: () => Promise<unknown>,
  pause = 2000,
) {
  const [list, setList] = useState<Going[]>([]);
  const jobs = useRef<Job[]>([]);
  const lanes = useRef(0);
  const show = useCallback(
    () => setList(jobs.current.map(({ id, name, size, state }) => ({ id, name, size, state }))),
    [],
  );
  const work = useCallback(async () => {
    if (lanes.current >= LANES) return;
    lanes.current++;
    for (let job; (job = jobs.current.find((j) => j.state === "waits")); ) {
      const set = (state: Going["state"]) => ((job!.state = state), show());
      const { kind, type, end } = kindOf(job.name)!;
      try {
        set("reads");
        const facts =
          kind === "video"
            ? await readVideo(job.file)
            : kind === "ad"
              ? await readPicture(job.file)
              : { w: 0, h: 0, seconds: 0, still: null };
        if (!facts) {
          set("cantPlay");
          continue;
        }
        set("goes");
        await again(async () => {
          // A new address for each try: a half-sent file never stands in the way of the next one.
          const at = crypto.randomUUID();
          const file = `${at}/${kind}.${end}`;
          await wire.put("deliveries", file, new Blob([job!.file], { type }));
          let still = "";
          if (facts.still) {
            still = `${at}/still.jpg`;
            await wire.put("deliveries", still, facts.still);
          }
          await wire.call("next_delivery_file", {
            p_id: job!.id,
            p_data: {
              ...{ delivery, kind, file, still, size: job!.size + (facts.still?.size ?? 0) },
              title: kind === "invoice" ? "" : titleOf(job!.name),
              ...{ w: facts.w, h: facts.h, seconds: facts.seconds, pos: job!.pos },
            },
          });
        }, pause);
        set("up");
        await onUp();
      } catch {
        set("failed");
      }
    }
    lanes.current--;
  }, [wire, delivery, onUp, pause, show]);

  const add = (files: File[], from: number) => {
    // A new drop, after everything before it went up, starts its own count.
    if (jobs.current.every((j) => j.state === "up")) jobs.current = [];
    jobs.current.push(
      ...files.map((file, i) => ({
        ...{ id: crypto.randomUUID(), file, name: file.name, size: file.size },
        ...{ pos: from + i, state: "waits" as const },
      })),
    );
    show();
    for (let i = 0; i < LANES; i++) void work();
  };
  const retry = (id: string) => {
    const job = jobs.current.find((j) => j.id === id);
    if (!job) return;
    job.state = "waits";
    show();
    void work();
  };
  const forget = (id: string) => {
    jobs.current = jobs.current.filter((j) => j.id !== id);
    show();
  };
  const busy = list.some((j) => ["waits", "reads", "goes"].includes(j.state));
  // Closing the page now would lose what hasn't gone up. The browser asks first.
  useEffect(() => {
    if (!busy) return;
    const ask = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", ask);
    return () => window.removeEventListener("beforeunload", ask);
  }, [busy]);
  return { list, busy, add, retry, forget };
}

async function again(work: () => Promise<void>, pause: number): Promise<void> {
  for (let n = 1; ; n++) {
    try {
      return await work();
    } catch (e) {
      if (n >= TRIES || !(e instanceof Offline)) throw e;
      await new Promise((go) => setTimeout(go, pause * n));
    }
  }
}
