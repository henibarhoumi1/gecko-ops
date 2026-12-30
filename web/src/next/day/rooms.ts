import type { Reel } from "../data/types";

/** The rooms a reel goes through, from an idea to online. */
export const STAGES = ["creative", "production", "post", "ready", "live"] as const;
export type Stage = (typeof STAGES)[number];
export const roomOf = (r: Pick<Reel, "step">): Stage =>
  r.step === "idea" || r.step === "script"
    ? "creative"
    : r.step === "shoot"
      ? "production"
      : r.step === "edit"
        ? "post"
        : r.step;
