import { newId, type BrollItem } from "./model";

/**
 * The b-roll a cleaning campaign needs beyond the script lines: every product in use, before and after in
 * each room, textures, the pack, the house, phone trends, and Gecko's own behind the scenes.
 * Loaded once into a day, then edited and ticked there.
 */
const LIBRARY: [group: string, items: [title: string, shot: string][]][] = [
  [
    "Products in use",
    [
      ["Javel: pour into the bucket", "spray"],
      ["Javel: toilet bowl, before and after", "before-after"],
      ["Dish liquid: squeeze onto the sponge", "pov-hands"],
      ["Dish liquid: foam on a greasy plate, macro", "macro"],
      ["Degreaser: spray on the greasy hob", "spray"],
      ["Degreaser: grease melting, macro", "macro"],
      ["Degreaser: one wipe, the hob shines", "before-after"],
      ["Glass cleaner: spray on the mirror", "spray"],
      ["Glass cleaner: one pass, no streaks", "before-after"],
      ["Floor cleaner: pour into the bucket", "top-down"],
      ["Floor cleaner: mop pass, shiny floor", "low-angle"],
      ["Laundry gel: pour into the basin or machine", "pov-hands"],
      ["Softener: pour, then fold a soft towel", "pov-hands"],
      ["Softener: smell the towel, a smile", "reaction"],
      ["Hand soap: pump into a hand, lather macro (each scent)", "macro"],
      ["Air fresh: spray into the room, slow motion (each scent)", "spray"],
      ["Paper towels: tear one, wipe a spill", "pov-hands"],
    ],
  ],
  [
    "Before and after, same frame",
    [
      ["Kitchen hob: grease to clean", "before-after"],
      ["Sink: full of dishes to empty and shining", "before-after"],
      ["Bathroom: toilet, sink and mirror", "before-after"],
      ["Floor: footprints and coffee to clean", "before-after"],
      ["Laundry: stained shirt to white", "before-after"],
      ["Living room: mess to tidy, wide", "wide-room"],
    ],
  ],
  [
    "Textures and hands",
    [
      ["Gloves going on", "pov-hands"],
      ["Sponge squeezed, foam", "macro"],
      ["Water drops on a clean tile", "macro"],
      ["Cloth pass leaving a shine", "top-down"],
      ["Bottle caps opening, close", "in-hand"],
    ],
  ],
  [
    "Scents",
    [
      ["Red fruits, raspberry, strawberry next to the bottle", "hero"],
      ["Ocean blue: shells and sea things next to the bottle", "hero"],
      ["Pine: forest branch next to the bottle", "hero"],
    ],
  ],
  [
    "The pack",
    [
      ["Delivery bag at the door", "doorway"],
      ["Unboxing from above", "unbox-top"],
      ["All 15 products, flat lay", "flatlay"],
      ["Line-up, slow slide", "lineup"],
      ["Pack hero, label to camera", "hero"],
      ["Bottle in hand, label out (each product)", "in-hand"],
      ["End card frame: room for 79 DT and the link", "end-card"],
    ],
  ],
  [
    "The house",
    [
      ["Each room clean and wide (kitchen, bathroom, living room, bedroom)", "wide-room"],
      ["Plants and rugs, sunlight on clean surfaces", "push-in"],
      ["Family laughing between takes", "two-shot"],
    ],
  ],
  [
    "Phone trends and UGC",
    [
      ["POV: putting each product in its place", "pov-hands"],
      ["15 bottles dropping on the counter, one per beat", "lineup"],
      ["ASMR: bottles tapping, spray, foam", "macro"],
      ["Satisfying spray in slow motion", "spray"],
      ["Sunday reset timelapse", "timelapse"],
      ["Cleaning with headphones on, good vibes", "selfie"],
      ["Whip pan from one room to the next", "pan"],
    ],
  ],
  [
    "Gecko behind the scenes",
    [
      ["Camera bag opening, from above", "top-down"],
      ["Light setup timelapse", "timelapse"],
      ["FX3 going onto the tripod, slow push", "push-in"],
      ["Softbox opening, the light turning on", "push-in"],
      ["Monitor or camera screen showing the shot", "in-hand"],
      ["Heni giving a note to a talent", "ots"],
    ],
  ],
];

export const BROLL_GROUPS = LIBRARY.map(([group]) => group);

export function brollLibrary(): BrollItem[] {
  return LIBRARY.flatMap(([group, items]) =>
    items.map(([title, shot]) => ({ id: newId("r"), title, group, shot, done: false, note: "" })),
  );
}

/** Items by group, in the library's group order, then any other group in the order it first appears. */
export function groupBroll(items: readonly BrollItem[]): { group: string; items: BrollItem[] }[] {
  const order = [...BROLL_GROUPS];
  for (const item of items) if (!order.includes(item.group)) order.push(item.group);
  return order
    .map((group) => ({ group, items: items.filter((i) => i.group === group) }))
    .filter((g) => g.items.length > 0);
}
