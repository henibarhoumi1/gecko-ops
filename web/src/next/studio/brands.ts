import type { MonthForm, Paper as Doc } from "../data/types";
import type { List, Thing } from "./things";

export interface BrandRow {
  id: string;
  name: string;
  logo?: string | null;
  who?: string | null;
  phone?: string | null;
  city?: string | null;
  months: number;
  live: number;
  last: string | null;
  /** A proposal that waits. */
  offer: string | null;
  /** Some of it was brought over from the old app. */
  old: boolean;
}
export interface Brands extends List {
  items: (Thing & BrandRow)[];
}
/** What we know about a brand. The lead said some of it, and what is written here wins. */
export interface Facts {
  who?: string;
  phone?: string;
  email?: string;
  ig?: string;
  site?: string;
  city?: string;
  address?: string;
  about?: string;
  voice?: string;
  dos?: string;
  donts?: string;
  note?: string;
  logo?: string;
}
export interface BrandPage extends List {
  name: string;
  facts: Facts;
  items: (Thing & Facts)[];
  months: {
    id: string;
    name: string;
    price: number | null;
    at: string;
    reels: number;
    live: number;
    paid: number;
    due: number;
  }[];
  people: { id: string; name: string; decides: boolean; money: boolean; in: boolean }[];
  forms: MonthForm[];
  offers: {
    id: string;
    code: string;
    title: string;
    price: number;
    at: string;
    seen: number;
    yes_at: string | null;
    paid_at: string | null;
  }[];
  papers: Doc[];
  docs: {
    id: string;
    type: "quote" | "invoice";
    number: string | null;
    title: string;
    state: string | null;
    day: string | null;
    total: number;
  }[];
  files: { id: string; name: string; size: number; at: string; month: string }[];
  lead: { id: string; name: string; stage: string } | null;
  log: {
    id: string;
    at: string;
    what: string;
    who: string;
    me: boolean;
    name?: string | null;
    text?: string;
    /** It happened while they were a lead. */
    lead?: boolean;
    undone: boolean;
    month?: string | null;
  }[];
}
