import {
  callSheet,
  changeLine,
  mapHref,
  nextReel,
  normaliseShootPage,
  progress,
  readerLines,
  readSeconds,
  relativeDay,
  splitDays,
  toggleLine,
  whatsappTo,
  draftSchedule,
  whereNow,
  ledgerTotals,
  sortSchedule,
  normaliseDay,
  type ScheduleBlock,
  type ShootDay,
  type ShootReel,
  reelBrief,
  briefProducts,
  brollFor,
  blockSet,
  reelsUsing,
  normaliseBriefs,
  tickBrief,
  editLine,
} from "./model";

const reel = (over: Partial<ShootReel> = {}): ShootReel => ({
  id: "r1",
  scriptId: "s1",
  title: "Mother-in-law",
  style: "skit",
  seconds: 30,
  scriptStatus: "approved",
  position: 1,
  slot: "",
  status: "todo",
  note: "",
  linesDone: [],
  lineChanges: {},
  lineShots: {},
  updatedBy: "",
  updatedAt: "",
  shared: true,
  hooks: [{ hear: "She is coming in ten minutes." }, { text: "POV: ten minutes" }],
  beats: [
    { see: "She opens the cupboard", hear: "One pack, the whole house.", text: "Pack ZERO STRESS" },
    { see: "Close on the shine" },
    {},
  ],
  cta: "Order today",
  hook: 1,
  talent: ["Yasmine"],
  set: "Kitchen",
  props: [],
  extraProps: "",
  ...over,
});

const day = (over: Partial<ShootDay> = {}): ShootDay => ({
  id: "d1",
  day: "2026-11-25",
  title: "Day 1",
  callTime: "08:30",
  wrapTime: "18:00",
  place: "Studio",
  address: "Rue de Marseille, Tunis",
  mapLink: "",
  notes: "Bring the blue mop",
  state: "planned",
  privateNotes: null,
  schedule: [],
  essentials: {},
  ledger: null,
  broll: [],
  products: [],
  briefs: [],
  authorName: "Heni",
  updatedAt: "",
  reels: [reel()],
  people: [{ id: "p1", name: "Ali", role: "DOP", side: "crew", callTime: "07:45", phone: null }],
  log: [],
  ...over,
});

describe("readerLines", () => {
  it("puts every hook option first, then the body, then the call to action", () => {
    const lines = readerLines(reel());
    expect(lines.map((l) => l.key)).toEqual(["hook-0", "hook-1", "beat-0", "beat-1", "cta"]);
    expect(lines[1]).toMatchObject({ words: "POV: ten minutes", chosen: true });
    expect(lines[0]!.chosen).toBe(false);
  });

  it("keeps what we see and the words on screen next to the spoken words", () => {
    const body = readerLines(reel())[2]!;
    expect(body).toMatchObject({
      words: "One pack, the whole house.",
      see: "She opens the cupboard",
      onScreen: "Pack ZERO STRESS",
    });
    // A direction with no words is still read, so the talent knows the shot.
    expect(readerLines(reel())[3]).toMatchObject({ words: "", see: "Close on the shine" });
  });

  it("reads the words as changed on set, and remembers what was written", () => {
    const lines = readerLines(reel({ lineChanges: { cta: "Order it today" } }));
    expect(lines.at(-1)).toMatchObject({ words: "Order it today", written: "Order today" });
  });

  it("has nothing to read for a draft the client can't see yet", () => {
    expect(readerLines(reel({ hooks: [], beats: [], cta: "" }))).toEqual([]);
  });
});

describe("line edits on set", () => {
  it("ticks each line once, in a stable order", () => {
    expect(toggleLine(["hook-0"], "beat-0", true)).toEqual(["beat-0", "hook-0"]);
    expect(toggleLine(["beat-0", "hook-0"], "beat-0", true)).toEqual(["beat-0", "hook-0"]);
    expect(toggleLine(["beat-0", "hook-0"], "hook-0", false)).toEqual(["beat-0"]);
  });

  it("only keeps a change when the words differ from the script", () => {
    expect(changeLine({}, "cta", "Order it today ", "Order today")).toEqual({
      cta: "Order it today",
    });
    expect(changeLine({ cta: "x" }, "cta", "Order today", "Order today")).toEqual({});
    expect(changeLine({ cta: "x" }, "cta", "  ", "Order today")).toEqual({});
  });

  it("estimates the read time at the pace of an ad", () => {
    expect(readSeconds(readerLines(reel()))).toBe(6);
  });
});

describe("the day", () => {
  it("counts progress and finds the next reel", () => {
    const reels = [
      reel({ id: "a", status: "done" }),
      reel({ id: "b", status: "todo" }),
      reel({ id: "c", status: "shooting" }),
      reel({ id: "d", status: "pickup" }),
    ];
    expect(progress(reels)).toEqual({ total: 4, done: 1, shooting: 1, pickup: 1 });
    expect(nextReel(reels)?.id).toBe("c");
    expect(nextReel([reel({ status: "done" })])).toBeNull();
  });

  it("splits upcoming days from past ones", () => {
    const { upcoming, past } = splitDays(
      [{ day: "2026-11-30" }, { day: "2026-11-01" }, { day: "2026-11-10" }, { day: "2026-11-05" }],
      "2026-11-10",
    );
    expect(upcoming.map((d) => d.day)).toEqual(["2026-11-10", "2026-11-30"]);
    expect(past.map((d) => d.day)).toEqual(["2026-11-05", "2026-11-01"]);
  });

  it("says when a day is", () => {
    expect(relativeDay("2026-11-10", "2026-11-10")).toBe("Today");
    expect(relativeDay("2026-11-11", "2026-11-10")).toBe("Tomorrow");
    expect(relativeDay("2026-11-25", "2026-11-10")).toBe("In 15 days");
    expect(relativeDay("2026-11-08", "2026-11-10")).toBe("2 days ago");
  });

  it("links to the map: the link given, or else a search for the address", () => {
    expect(mapHref({ mapLink: "https://maps.example/x", address: "", place: "" })).toBe(
      "https://maps.example/x",
    );
    expect(mapHref({ mapLink: "", address: "Rue de Marseille", place: "" })).toBe(
      "https://www.google.com/maps/search/?api=1&query=Rue%20de%20Marseille",
    );
    expect(mapHref({ mapLink: "", address: " ", place: "" })).toBeNull();
  });

  it("dials Tunisian numbers on WhatsApp", () => {
    expect(whatsappTo("54 080 938")).toBe("https://wa.me/21654080938");
    expect(whatsappTo("+33 6 12 34 56 78")).toBe("https://wa.me/33612345678");
    expect(whatsappTo("123")).toBeNull();
    expect(whatsappTo(null)).toBeNull();
  });

  it("writes the call sheet for WhatsApp", () => {
    const sheet = callSheet("Dany Clean", day({ reels: [reel({ slot: "10:30" })] }));
    expect(sheet).toContain("*Dany Clean: Day 1*");
    expect(sheet).toContain("Call 08:30 · Wrap 18:00");
    expect(sheet).toContain("Where: Studio, Rue de Marseille, Tunis");
    expect(sheet).toContain("- Ali (DOP), 07:45");
    expect(sheet).toContain("1. 10:30 Mother-in-law: Yasmine");
    expect(sheet).toContain("Bring the blue mop");
  });
});

describe("normaliseShootPage", () => {
  it("survives missing and odd fields", () => {
    const page = normaliseShootPage({
      team: true,
      canPlan: true,
      days: [
        { id: "d", day: "2026-11-25", state: "weird", reels: [{ status: "nope", hook: "x" }] },
      ],
    });
    expect(page.canTick).toBe(false);
    expect(page.days[0]!.state).toBe("planned");
    expect(page.days[0]!.reels[0]).toMatchObject({ status: "todo", hook: null, shared: true });
    expect(normaliseShootPage(null)).toEqual({
      team: false,
      canPlan: false,
      canTick: false,
      days: [],
      scripts: [],
    });
  });
});

const block = (over: Partial<ScheduleBlock> = {}): ScheduleBlock => ({
  id: "b",
  time: "",
  end: "",
  title: "",
  kind: "scene",
  reelIds: [],
  note: "",
  done: false,
  ...over,
});

describe("the plan of the day", () => {
  it("drafts a plan from the reels with a lunch break in the middle", () => {
    const reels = ["A", "B", "C", "D", "E", "F", "G"].map((title, i) =>
      reel({ id: `r${i}`, title }),
    );
    const plan = draftSchedule({ callTime: "08:30", reels }, { perReel: 45, lunchAt: "13:00" });
    expect(plan[0]).toMatchObject({ time: "08:30", kind: "setup" });
    const lunch = plan.find((b) => b.kind === "break");
    expect(lunch?.time).toBe("12:55");
    expect(plan.filter((b) => b.kind === "scene").map((b) => b.reelIds[0])).toEqual(
      reels.map((r) => r.id),
    );
    expect(plan.at(-1)?.kind).toBe("other");
  });

  it("sorts by time and keeps blocks without a time at the end", () => {
    const sorted = sortSchedule([
      block({ id: "x", time: "" }),
      block({ id: "b", time: "13:00" }),
      block({ id: "a", time: "09:00" }),
    ]);
    expect(sorted.map((b) => b.id)).toEqual(["a", "b", "x"]);
  });

  it("knows the block now, the first open one and how late the day runs", () => {
    const plan = [
      block({ id: "a", time: "09:00", end: "10:00", done: true }),
      block({ id: "b", time: "10:00", end: "11:00" }),
      block({ id: "c", time: "11:00", end: "12:00" }),
    ];
    const at = whereNow(plan, "11:20");
    expect(at.now?.id).toBe("c");
    expect(at.current?.id).toBe("b");
    expect(at.late).toBe(20);
    expect(whereNow(plan, "10:30").late).toBe(0);
  });

  it("adds up the money: planned, paid and left to pay", () => {
    expect(
      ledgerTotals([
        {
          id: "1",
          label: "Talents",
          amount: 600,
          to: "",
          method: "cash",
          paid: true,
          note: "",
          kind: "cost",
        },
        {
          id: "2",
          label: "Host",
          amount: 200,
          to: "",
          method: "cash",
          paid: false,
          note: "",
          kind: "cost",
        },
        {
          id: "3",
          label: "Budget",
          amount: 1300,
          to: "",
          method: "cash",
          paid: true,
          note: "",
          kind: "income",
        },
      ]),
    ).toEqual({ costs: 800, paid: 600, left: 200, income: 1300 });
  });

  it("reads the plan, the essentials and the shots from the database, and hides money it didn't get", () => {
    const d = normaliseDay({
      schedule: [{ time: "09:00", title: "Skits", kind: "nope" }],
      essentials: { keys: "7:50", hack: "x" },
      reels: [{ id: "r", lineShots: { "beat-0": ["wide", 3] } }],
    });
    expect(d.schedule[0]).toMatchObject({ time: "09:00", kind: "scene", done: false });
    expect(d.essentials).toEqual({ keys: "7:50" });
    expect(d.ledger).toBeNull();
    expect(d.reels[0]?.lineShots).toEqual({ "beat-0": ["wide"] });
  });

  it("puts the plan and the essentials in the call sheet", () => {
    const sheet = callSheet(
      "Dany Clean",
      day({
        schedule: [block({ time: "13:00", title: "Lunch", kind: "break" })],
        essentials: { parking: "Free on site" },
      }),
    );
    expect(sheet).toContain("13:00 Lunch");
    expect(sheet).toContain("Parking: Free on site");
  });
});

describe("sets, briefs and products", () => {
  const products = [
    {
      id: "javel",
      kind: "product" as const,
      name: "Eau de Javel",
      detail: "1.5 L",
      count: 1,
      image: "",
      note: "",
      items: [],
    },
    {
      id: "deg",
      kind: "product" as const,
      name: "Dégraisse Tout",
      detail: "",
      count: 1,
      image: "",
      note: "",
      items: [],
    },
    {
      id: "c1",
      kind: "combo" as const,
      name: "Kitchen trio",
      detail: "",
      count: 1,
      image: "",
      note: "",
      items: ["deg"],
    },
  ];

  it("reads a brief from the reel's note", () => {
    const b = reelBrief(
      "Idea: Houde throws a plate.\nProducts: degraisse tout, Eau de javel\nMust-get: Smash · Bin lid; Smile\nTip: one take",
    );
    expect(b.idea).toBe("Houde throws a plate.");
    expect(b.products).toEqual(["degraisse tout", "Eau de javel"]);
    expect(b.must).toEqual(["Smash", "Bin lid", "Smile"]);
    expect(b.other).toEqual([{ label: "Tip", value: "one take" }]);
    expect(reelBrief("").idea).toBe("");
  });

  it("matches products by name, ignoring case and accents, and never a combo", () => {
    const b = reelBrief("Products: Degraisse Tout, eau de javel, Kitchen trio, Nothing");
    expect(briefProducts(b, products).map((p) => p.id)).toEqual(["deg", "javel"]);
  });

  it("finds the reels a product is in, numbered as on the day", () => {
    const reels = [reel({ id: "a", note: "Products: Eau de Javel" }), reel({ id: "b", note: "" })];
    expect(reelsUsing(products[0]!, reels, products)).toEqual([1]);
  });

  it("finds the b-roll written for a reel", () => {
    const items = [
      {
        id: "1",
        title: "Smash",
        group: "6 · Break Up With Your Old Products",
        shot: "",
        done: false,
        note: "",
      },
      { id: "2", title: "Loop", group: "Website", shot: "", done: false, note: "" },
    ];
    expect(
      brollFor(reel({ title: "Break Up With Your Old Products" }), items).map((b) => b.id),
    ).toEqual(["1"]);
  });

  it("puts a block on the set its title starts with, the longest name first", () => {
    const sets = [{ name: "Kitchen" }, { name: "Kitchen · hob & oven" }, { name: "Living room" }];
    expect(blockSet("Kitchen · hob & oven (dirty)", sets)?.name).toBe("Kitchen · hob & oven");
    expect(blockSet("living room", sets)?.name).toBe("Living room");
    expect(blockSet("Whole house: photos", sets)).toBeNull();
  });
});

describe("briefs", () => {
  it("reads briefs safely and ticks one step", () => {
    const briefs = normaliseBriefs([
      {
        id: "mo",
        kind: "role",
        person: "Mohamed",
        title: "Your day",
        sections: [
          {
            id: "s",
            kind: "steps",
            items: [
              { id: "a", label: "Keys" },
              { id: "b", label: "Photos" },
            ],
          },
        ],
      },
      { kind: "weird", sections: [{ kind: "nope", items: "x" }] },
      "junk",
    ]);
    expect(briefs[0]!.sections[0]!.kind).toBe("steps");
    expect(briefs[1]!.kind).toBe("role");
    expect(briefs[1]!.sections[0]!.kind).toBe("list");
    expect(briefs[1]!.sections[0]!.items).toEqual([]);
    const ticked = tickBrief(briefs, "mo", "s", "b", true);
    expect(ticked[0]!.sections[0]!.items.map((i) => i.done)).toEqual([false, true]);
    expect(briefs[0]!.sections[0]!.items[1]!.done).toBe(false);
  });
});

describe("editing a line on set", () => {
  it("keeps what we see and what is said next to the script, and reads them back", () => {
    const r = reel();
    const line = readerLines(r).find((l) => l.key === "beat-0")!;
    const changes = editLine(r.lineChanges, line, {
      words: "Two packs, the whole house.",
      see: "Close on the shelf",
    });
    expect(changes).toEqual({
      "beat-0": "Two packs, the whole house.",
      "beat-0:see": "Close on the shelf",
    });
    const after = readerLines(reel({ lineChanges: changes })).find((l) => l.key === "beat-0")!;
    expect(after.words).toBe("Two packs, the whole house.");
    expect(after.see).toBe("Close on the shelf");
    expect(after.seeWritten).toBe("She opens the cupboard");
    expect(after.written).toBe("One pack, the whole house.");
    // Back to the script: the changes go away.
    expect(
      editLine(changes, after, {
        words: "One pack, the whole house.",
        see: "She opens the cupboard",
      }),
    ).toEqual({});
  });
});
