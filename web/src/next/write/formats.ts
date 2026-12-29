import type { About, Kind } from "../data/types";
import type { Lang } from "../words";
import { FRENCH } from "./formats.fr";

export const SIZES = ["wide", "medium", "close", "macro"] as const;
export const LENSES = [24, 35, 50, 70] as const;
export const CAMERAS = ["locked", "handheld", "push", "follow", "above"] as const;
export const LIGHTS = ["window", "lamp", "both", "asis"] as const;
export const FITS = ["beauty", "food", "fashion", "movement", "home"] as const;

interface Beat {
  name: string;
  sec: number;
  see: string;
  shot: About;
  say?: string;
  text?: string;
  ex: { see: string; say?: string; text?: string };
}
export interface Format {
  id: string;
  name: string;
  line: string;
  why: string;
  fits: string[];
  faces: string;
  set: string;
  sound: string;
  kills: string;
  hooks: string[];
  /** What the written example is about. */
  of: string;
  ex: string[];
  beats: Beat[];
}

export const lengthOf = (f: Format) => Math.round(f.beats.reduce((a, b) => a + b.sec, 0));

/** The lines of a format: its directions, waiting for words, or the example written out. */
export function lay(f: Format, full: boolean): [kind: Kind, text: string, about: About][] {
  const out: [Kind, string, About][] = [["idea", full ? f.line : "", full ? {} : { dir: f.line }]];
  f.hooks.forEach((h, i) => out.push(["hook", full ? (f.ex[i] ?? h) : "", { dir: h }]));
  f.beats.forEach((b, i) => {
    out.push(["see", full ? b.ex.see : "", { beat: b.name, sec: b.sec, dir: b.see, ...b.shot }]);
    const say = full ? b.ex.say : i ? b.say : undefined;
    if (say && say !== (full ? f.ex[0] : undefined))
      out.push(["say", full ? say : "", { dir: b.say }]);
    const text = full ? b.ex.text : b.text;
    if (text) out.push(["screen", full ? text : "", { dir: b.text }]);
  });
  return out;
}

// Gecko's formats (claude/app/formats.md in the project). Twelve ways to hold somebody until the last second, each directed.
export const FORMATS: Format[] = [
  {
    id: "one-take",
    name: "One take",
    line: "One shot, no cut. Something runs out while she works.",
    why: "We wait for the cut. It never comes.",
    fits: ["beauty", "food", "movement"],
    faces: "One",
    set: "1 person, 1 place, about an hour",
    sound: "The room. No music.",
    kills: "A hidden cut. If you need one, pick another format.",
    hooks: ["Say how long she has.", "Start a clock without a word."],
    of: "A face cream",
    ex: ["عندي ثلاثة دقايق.", "التاي على النار، والكريم على وجهي."],
    beats: [
      {
        name: "The clock starts",
        sec: 3,
        see: "Something starts that will end by itself: a kettle, a lift, a song.",
        shot: { size: "close", lens: 35, cam: "locked", light: "window" },
        ex: { see: "The kettle goes on. She’s already moving." },
      },
      {
        name: "Real speed",
        sec: 13,
        see: "Follow the hands first, the face later. Let one thing go slightly wrong.",
        shot: { size: "medium", lens: 24, cam: "follow", light: "window" },
        say: "Nothing, or one thought, half out loud.",
        ex: { see: "Jar, cheek, a drop on the sleeve. She laughs at it.", say: "موش مشكل." },
      },
      {
        name: "They land together",
        sec: 5,
        see: "The clock and the gesture finish on the same second.",
        shot: { size: "close", lens: 50, cam: "push", light: "window" },
        ex: { see: "The kettle whistles. The lid clicks shut." },
      },
      {
        name: "One line",
        sec: 3,
        see: "Stay. The camera doesn’t move any more.",
        shot: { size: "close", lens: 50, cam: "locked", light: "window" },
        say: "What just happened, said simply.",
        text: "The brand, small",
        ex: {
          see: "She picks up the glass.",
          say: "كي يحضر التاي، نكون حضرت أنا زادة.",
          text: "3 min",
        },
      },
    ],
  },
  {
    id: "half",
    name: "Half and half",
    line: "One side changes. The other stays. Same frame, same light.",
    why: "The eye compares by itself. Nobody has to promise anything.",
    fits: ["beauty", "fashion", "home"],
    faces: "One or none",
    set: "1 person, 1 place, the same mark on two days",
    sound: "One note that grows with each moment.",
    kills: "Light that moves between the days. Tape the floor, the lamp and the focal length.",
    hooks: ["Say the rule in five words.", "Ask which side."],
    of: "A linen jacket",
    ex: ["On n’a repassé qu’un côté.", "Lequel vous mettez ce soir ?"],
    beats: [
      {
        name: "The finished frame",
        sec: 2,
        see: "Open on the result, split down the middle. Explain nothing.",
        shot: { size: "medium", lens: 50, cam: "locked", light: "window" },
        ex: { see: "The jacket on a hanger. One half sharp, one half asleep." },
      },
      {
        name: "The rule",
        sec: 4,
        see: "The first gesture, clearly on one side only.",
        shot: { size: "close", lens: 50, cam: "locked", light: "window" },
        say: "The rule. Then silence.",
        ex: {
          see: "Steam on the left sleeve. The right one doesn’t move.",
          say: "On n’a repassé qu’un côté.",
        },
      },
      {
        name: "It moves on",
        sec: 8,
        see: "Three moments in exactly the same frame. Only one thing changes.",
        shot: { size: "medium", lens: 50, cam: "locked", light: "window" },
        text: "The moment: day 1, day 7, day 14",
        ex: { see: "Shoulder, lapel, pocket. Always the left.", text: "1 / 3" },
      },
      {
        name: "The light crosses",
        sec: 5,
        see: "A turn, or a hand over the line. The light shows it better than words.",
        shot: { size: "close", lens: 70, cam: "locked", light: "window" },
        ex: { see: "She puts it on and turns, slowly." },
      },
      {
        name: "The question",
        sec: 3,
        see: "Back to the first frame.",
        shot: { size: "medium", lens: 50, cam: "locked", light: "window" },
        say: "Ask them which half.",
        ex: { see: "Two halves, one mirror.", say: "Lequel vous mettez ce soir ?" },
      },
    ],
  },
  {
    id: "hands",
    name: "Hands only",
    line: "No face. Just someone who knows exactly what they’re doing.",
    why: "Precision is hard to look away from. The sound does the rest.",
    fits: ["food", "fashion", "beauty", "movement"],
    faces: "None",
    set: "1 pair of hands, 1 table, about two hours",
    sound: "Every gesture recorded close, on its own. No music until the last second.",
    kills: "Nails, crumbs, a ring that catches the light.",
    hooks: ["The loudest sound first.", "The hardest gesture, already halfway."],
    of: "A pastry kitchen",
    ex: ["(The crust cracks, very close.)", "(A blade, a fold, no words.)"],
    beats: [
      {
        name: "A sound",
        sec: 1.5,
        see: "The loudest sound of the whole process, on the very first frame.",
        shot: { size: "macro", lens: 70, cam: "locked", light: "lamp" },
        ex: { see: "A thumb breaks the crust." },
      },
      {
        name: "Five gestures",
        sec: 9,
        see: "Five gestures, each one cut on its own sound. Same table, same light.",
        shot: { size: "macro", lens: 70, cam: "locked", light: "lamp" },
        ex: { see: "Flour, butter, fold, turn, fold." },
      },
      {
        name: "The slow one",
        sec: 5,
        see: "The gesture that took years to learn. Don’t cut it.",
        shot: { size: "close", lens: 50, cam: "push", light: "lamp" },
        ex: { see: "He closes the last fold without looking." },
      },
      {
        name: "The hands leave",
        sec: 3,
        see: "The finished thing, alone. The hands go out of frame.",
        shot: { size: "close", lens: 50, cam: "locked", light: "lamp" },
        ex: { see: "One croissant on black. Steam." },
      },
      {
        name: "Three words",
        sec: 1.5,
        see: "Nothing moves.",
        shot: { size: "close", lens: 50, cam: "locked", light: "lamp" },
        text: "Three words at most",
        ex: { see: "Steam, again.", text: "Ce matin, 6 h" },
      },
    ],
  },
  {
    id: "wrong",
    name: "Wrong first",
    line: "Do it wrong, with total confidence, for ten seconds.",
    why: "People stay to correct you.",
    fits: ["food", "movement", "fashion", "home"],
    faces: "One",
    set: "1 person who can keep a straight face, 1 place, about an hour",
    sound: "Dry. The mistake should be heard.",
    kills: "Winking. If the actor knows it’s funny, it’s over.",
    hooks: ["The mistake, given as advice.", "Already going wrong, no words."],
    of: "A coffee bar",
    ex: ["القهوة؟ خلّيها تغلي مليح.", "(Coffee boiling over. He nods, pleased.)"],
    beats: [
      {
        name: "The mistake",
        sec: 2,
        see: "It’s already happening. Nobody explains.",
        shot: { size: "medium", lens: 35, cam: "handheld", light: "asis" },
        say: "The bad advice, like an expert.",
        ex: { see: "He pours boiling water from very high.", say: "القهوة؟ خلّيها تغلي مليح." },
      },
      {
        name: "It gets worse",
        sec: 8,
        see: "The same mistake, one step further, twice. Complete seriousness.",
        shot: { size: "close", lens: 50, cam: "handheld", light: "asis" },
        ex: { see: "He stirs it with a pen. He tastes. He approves." },
      },
      {
        name: "Stop",
        sec: 2,
        see: "Silence. A look into the lens.",
        shot: { size: "close", lens: 50, cam: "locked", light: "asis" },
        ex: { see: "Someone takes the cup away." },
      },
      {
        name: "The right way",
        sec: 5,
        see: "One clean gesture. The best light of the film is kept for this.",
        shot: { size: "macro", lens: 70, cam: "locked", light: "lamp" },
        ex: { see: "The first drop, gold, falling slowly." },
      },
      {
        name: "The line",
        sec: 3,
        see: "The thing, done right.",
        shot: { size: "close", lens: 50, cam: "locked", light: "lamp" },
        say: "What you do, in one sentence. No lesson.",
        ex: { see: "The cup lands on the bar.", say: "Nous, on la laisse tranquille." },
      },
    ],
  },
  {
    id: "number",
    name: "The number",
    line: "One number runs the whole film.",
    why: "Once you’ve started counting, you want the last one.",
    fits: ["fashion", "food", "beauty", "home"],
    faces: "One or none",
    set: "1 person, 1 place, half a day",
    sound: "A beat for each one. It stops on the last.",
    kills: "A number rounded for marketing. Use the true one, even if it’s eleven.",
    hooks: ["Say the number, nothing else.", "Show the last one first."],
    of: "A leather bag",
    ex: ["Onze.", "(The finished bag. A clock says 19:40.)"],
    beats: [
      {
        name: "The number",
        sec: 1.5,
        see: "Black, or the thing alone.",
        shot: { size: "close", lens: 50, cam: "locked", light: "lamp" },
        text: "The number, full frame",
        ex: { see: "An empty table.", text: "11" },
      },
      {
        name: "Count",
        sec: 13,
        see: "One shot for each. Same frame, same distance, so the count makes the rhythm.",
        shot: { size: "close", lens: 50, cam: "above", light: "lamp" },
        text: "The count, small",
        ex: { see: "Cut, dye, dry, stitch. Hour after hour on the same table.", text: "1, 2, 3…" },
      },
      {
        name: "The odd one",
        sec: 5,
        see: "The one that’s missing, or one too many. Hold it longer.",
        shot: { size: "macro", lens: 70, cam: "locked", light: "lamp" },
        ex: { see: "Hour nine: he undoes a whole seam." },
      },
      {
        name: "What it was about",
        sec: 4,
        see: "The finished thing, used by someone.",
        shot: { size: "medium", lens: 35, cam: "locked", light: "window" },
        say: "The number again. Now it means something.",
        ex: { see: "A hand takes the bag off the table.", say: "Onze heures. Pour un sac." },
      },
    ],
  },
  {
    id: "question",
    name: "One question",
    line: "The same question to five people. Cut on the answers.",
    why: "You answer it in your head, then you wait to see who agrees.",
    fits: ["movement", "beauty", "food", "fashion"],
    faces: "Several",
    set: "5 people, 1 chair, 1 window, about 90 minutes",
    sound: "Keep the breaths. No music.",
    kills: "Rehearsed answers. Ask something else first and keep the camera running.",
    hooks: ["The question, straight into the lens.", "Start with the strangest answer."],
    of: "A Pilates studio",
    ex: ["وقتاش آخر مرّة تمدّيت على القاعة؟", "« Lundi. Mais c’était pas exprès. »"],
    beats: [
      {
        name: "The question",
        sec: 2.5,
        see: "The first face, close, looking into the lens.",
        shot: { size: "close", lens: 50, cam: "locked", light: "window" },
        say: "A question nobody can answer with yes.",
        ex: { see: "Her, on the chair by the window.", say: "وقتاش آخر مرّة تمدّيت على القاعة؟" },
      },
      {
        name: "Answers",
        sec: 11,
        see: "Five faces, same chair, same window.",
        shot: { size: "close", lens: 50, cam: "locked", light: "window" },
        say: "Three words each. Cut before they finish.",
        ex: {
          see: "A lawyer, a mother, a student, a baker.",
          say: "« Lundi. » « En 2019. » « Ce matin, tombée. »",
        },
      },
      {
        name: "The silence",
        sec: 6,
        see: "The one who doesn’t answer. Stay on that face.",
        shot: { size: "close", lens: 70, cam: "locked", light: "window" },
        ex: { see: "He looks for the answer. He doesn’t find it." },
      },
      {
        name: "The last answer",
        sec: 5,
        see: "Wide, for the first time. We see where we are.",
        shot: { size: "wide", lens: 24, cam: "locked", light: "window" },
        say: "The answer that belongs to the brand.",
        ex: { see: "The studio floor, morning, ten mats.", say: "On vous garde une place." },
      },
    ],
  },
  {
    id: "before",
    name: "The hour before",
    line: "The place, before anyone arrives.",
    why: "You’re let into something you never get to see.",
    fits: ["food", "movement", "fashion", "home"],
    faces: "One or none",
    set: "The real team, the real hour. Nothing to build",
    sound: "The first sounds of the day, in order.",
    kills: "Staging it at noon. Film the real hour with the real light.",
    hooks: ["The time, and a key.", "The first sound of the day."],
    of: "A bakery",
    ex: ["05:40", "(A key. A lock. A light that hesitates.)"],
    beats: [
      {
        name: "A key",
        sec: 2,
        see: "A door, a key, almost no light.",
        shot: { size: "close", lens: 35, cam: "handheld", light: "asis" },
        text: "The real time",
        ex: { see: "The metal shutter goes up halfway.", text: "05:40" },
      },
      {
        name: "What nobody sees",
        sec: 14,
        see: "Five small jobs, each with its time. Nobody looks at the camera.",
        shot: { size: "medium", lens: 35, cam: "follow", light: "asis" },
        text: "The time of each",
        ex: {
          see: "Oven, flour, first tray, a coffee drunk standing, second tray.",
          text: "05:52, 06:10, 06:31",
        },
      },
      {
        name: "Light",
        sec: 4,
        see: "The lights go on, the sign turns. The first wide shot.",
        shot: { size: "wide", lens: 24, cam: "locked", light: "asis" },
        ex: { see: "The window lights up the pavement." },
      },
      {
        name: "The first one in",
        sec: 4,
        see: "A hand on the door. A good morning we half hear.",
        shot: { size: "medium", lens: 50, cam: "locked", light: "window" },
        ex: { see: "An old man, his usual, no words needed.", say: "صباح النور." },
      },
    ],
  },
  {
    id: "saw",
    name: "What it saw",
    line: "The camera is the object.",
    why: "You want to know what you are.",
    fits: ["food", "beauty", "fashion"],
    faces: "Seen from below",
    set: "1 person, 2 places, a box to cut open, half a day",
    sound: "Muffled inside, clear outside.",
    kills: "An object that talks like an advert. It only sees.",
    hooks: ["Open from the inside.", "A face, very close, from below."],
    of: "A coffee cup",
    ex: ["(Dark. A cupboard opens. Light, a face.)", "(A mouth, enormous, coming closer.)"],
    beats: [
      {
        name: "It opens",
        sec: 2,
        see: "From inside: dark, then light, then a face.",
        shot: { size: "macro", lens: 24, cam: "locked", light: "asis" },
        ex: { see: "The cupboard opens. She hesitates, she picks us." },
      },
      {
        name: "Its day",
        sec: 11,
        see: "Four things it sees: from below, sideways, upside down, too close.",
        shot: { size: "close", lens: 24, cam: "handheld", light: "asis" },
        ex: { see: "Coffee falling in. A chin. A tray, shaking. The bottom of a sink." },
      },
      {
        name: "Its moment",
        sec: 6,
        see: "What it was made for, seen from where it is.",
        shot: { size: "close", lens: 24, cam: "locked", light: "window" },
        ex: { see: "Two hands around us. She closes her eyes." },
      },
      {
        name: "It closes",
        sec: 3,
        see: "Dark again.",
        shot: { size: "macro", lens: 24, cam: "locked", light: "asis" },
        text: "What it is, in two words",
        ex: { see: "The cupboard shuts.", text: "À demain" },
      },
    ],
  },
  {
    id: "said",
    name: "Said and seen",
    line: "The voice says one thing. The picture says another.",
    why: "You trust the picture, so you keep checking the voice.",
    fits: ["food", "home", "movement", "fashion"],
    faces: "One or more",
    set: "2 or 3 people, 1 busy place, about two hours",
    sound: "A calm voice, recorded separately, over real noise.",
    kills: "Explaining it.",
    hooks: ["A polite sentence over chaos.", "A calm face, then the wide shot."],
    of: "A restaurant at lunch",
    ex: [
      "Chez nous, le midi, c’est très calme.",
      "(He smiles. Behind him, everything is on fire.)",
    ],
    beats: [
      {
        name: "First lie",
        sec: 3,
        see: "The opposite of what we hear.",
        shot: { size: "medium", lens: 35, cam: "handheld", light: "asis" },
        say: "A calm, polite sentence.",
        ex: { see: "Eleven orders, four hands.", say: "Chez nous, le midi, c’est très calme." },
      },
      {
        name: "It grows",
        sec: 10,
        see: "Three more. The gap gets wider each time.",
        shot: { size: "medium", lens: 24, cam: "follow", light: "asis" },
        say: "The voice never changes its tone.",
        ex: {
          see: "A plate falls. A phone rings. Nobody is where they should be.",
          say: "On prend le temps. Chacun sa place.",
        },
      },
      {
        name: "They meet",
        sec: 5,
        see: "For once, the picture and the voice agree.",
        shot: { size: "close", lens: 70, cam: "locked", light: "lamp" },
        say: "The only true sentence, just as calm.",
        ex: { see: "One plate, perfect, on the pass.", say: "Et ça, on ne le rate jamais." },
      },
      {
        name: "Cut",
        sec: 3,
        see: "Cut there, back in the noise.",
        shot: { size: "medium", lens: 35, cam: "handheld", light: "asis" },
        text: "The name",
        ex: { see: "He turns back. The noise returns.", text: "Midi – 15 h" },
      },
    ],
  },
  {
    id: "letter",
    name: "A letter",
    line: "One person writes to another. We only hear it.",
    why: "You’re hearing something that wasn’t meant for you.",
    fits: ["fashion", "beauty", "food", "home"],
    faces: "Two",
    set: "2 people who know each other, 1 home, half a day",
    sound: "One voice, close to the microphone. The house around it.",
    kills: "Music that cries before we do.",
    hooks: ["A name, and a breath.", "The sentence she nearly didn’t write."],
    of: "A dress for Eid",
    ex: ["ماما.", "لبست الروبة اللي خيّطتها."],
    beats: [
      {
        name: "A name",
        sec: 3,
        see: "A morning. An empty chair.",
        shot: { size: "wide", lens: 35, cam: "locked", light: "window" },
        say: "Who it’s for. Only the name.",
        ex: { see: "A sewing machine by the window, covered.", say: "ماما." },
      },
      {
        name: "The life around it",
        sec: 14,
        see: "Never what the words describe. What surrounds them.",
        shot: { size: "medium", lens: 50, cam: "handheld", light: "window" },
        say: "Small, true things. No product.",
        ex: {
          see: "A thread on the floor. Shoes in the hall. Children running past.",
          say: "الدار كيما خلّيتها. الصغار كبروا.",
        },
      },
      {
        name: "The hard sentence",
        sec: 7,
        see: "One shot. Hold it.",
        shot: { size: "close", lens: 70, cam: "locked", light: "window" },
        say: "The one she couldn’t say to her face.",
        ex: { see: "She buttons the last button.", say: "لبست الروبة اللي خيّطتها." },
      },
      {
        name: "Who",
        sec: 6,
        see: "The person it’s for.",
        shot: { size: "close", lens: 50, cam: "locked", light: "window" },
        text: "The brand, only here",
        ex: { see: "Her mother at the door. She touches the sleeve first.", text: "Aïd mabrouk" },
      },
    ],
  },
  {
    id: "three",
    name: "Three times",
    line: "The same gesture, three times. One thing changes.",
    why: "The second time you notice. The third time you’re looking for it.",
    fits: ["fashion", "home", "movement", "beauty"],
    faces: "One",
    set: "1 person, 1 mark on the floor, about two hours",
    sound: "The same sound, three times. The third one lands differently.",
    kills: "Changing two things at once.",
    hooks: ["The gesture, very fast.", "The third one, stopped halfway."],
    of: "One dress, three lives",
    ex: ["(She closes a door. She closes a door.)", "Même robe."],
    beats: [
      {
        name: "Once",
        sec: 4,
        see: "A simple gesture, start to finish. Remember the frame.",
        shot: { size: "medium", lens: 35, cam: "locked", light: "window" },
        ex: { see: "She leaves home. Flat shoes, a bag, a coffee." },
      },
      {
        name: "Again",
        sec: 5,
        see: "The same frame. One thing is different. Say nothing.",
        shot: { size: "medium", lens: 35, cam: "locked", light: "window" },
        ex: { see: "The same door, the same dress. Heels." },
      },
      {
        name: "The third",
        sec: 7,
        see: "What was different has taken over the frame.",
        shot: { size: "medium", lens: 35, cam: "locked", light: "lamp" },
        ex: { see: "The same door, at night. A suitcase, and she doesn’t look back." },
      },
      {
        name: "The rule",
        sec: 4,
        see: "The frame, empty.",
        shot: { size: "medium", lens: 35, cam: "locked", light: "lamp" },
        say: "One line that makes us watch it again.",
        ex: { see: "The door closes.", say: "Même robe." },
      },
    ],
  },
  {
    id: "bill",
    name: "The bill",
    line: "What’s really in it, line by line.",
    why: "A price said out loud is a promise to explain.",
    fits: ["food", "fashion", "beauty", "home"],
    faces: "One or none",
    set: "1 person, 1 table, about two hours",
    sound: "A till for each line. Silence on the one that’s free.",
    kills: "Hiding a line. They always find it.",
    hooks: ["Say the price first.", "Say what nobody pays for."],
    of: "A chocolate cake",
    ex: ["خمسة وثمانين دينار.", "Et ça, c’est gratuit."],
    beats: [
      {
        name: "The price",
        sec: 2,
        see: "The product, alone, facing us.",
        shot: { size: "close", lens: 50, cam: "locked", light: "lamp" },
        say: "The price. First word, no apology.",
        ex: { see: "The cake, whole.", say: "خمسة وثمانين دينار." },
      },
      {
        name: "Line by line",
        sec: 13,
        see: "One picture for each line: hours, people, grams.",
        shot: { size: "macro", lens: 70, cam: "above", light: "lamp" },
        text: "Each line, like a receipt",
        ex: {
          see: "Chocolate, butter, eggs. Three trays that weren’t good enough.",
          text: "600 g, 2 people, 9 hours",
        },
      },
      {
        name: "Not charged",
        sec: 5,
        see: "The thing you do that nobody pays for.",
        shot: { size: "close", lens: 50, cam: "push", light: "lamp" },
        ex: { see: "She redoes one leaf, for herself.", text: "0,000" },
      },
      {
        name: "Total",
        sec: 4,
        see: "The first frame again, one slice missing.",
        shot: { size: "close", lens: 50, cam: "locked", light: "lamp" },
        say: "The price again. It sounds different now.",
        ex: { see: "A knife goes in.", say: "خمسة وثمانين دينار." },
      },
    ],
  },
];

const inFrench = FORMATS.map((f): Format => {
  const x = FRENCH[f.id]!;
  return {
    ...{ ...f, name: x.name, line: x.line, why: x.why, faces: x.faces, set: x.set },
    ...{ sound: x.sound, kills: x.kills, hooks: x.hooks, of: x.of },
    ex: f.ex.map((e, i) => x.ex?.[i] ?? e),
    beats: f.beats.map((b, i) => {
      const [name, see, say, text, exSee, exText] = x.beats[i]!;
      return {
        ...{ ...b, name, see, say: say || undefined, text: text || undefined },
        ex: { ...b.ex, see: exSee, text: exText ?? b.ex.text },
      };
    }),
  };
});
/** The twelve, in the language of whoever writes. */
export const formatsOf = (lang: Lang) => (lang === "fr" ? inFrench : FORMATS);
/** Formats where nobody is seen. */
export const FACELESS = new Set(FORMATS.filter((f) => /none/i.test(f.faces)).map((f) => f.id));
