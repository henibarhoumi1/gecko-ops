// The words of moving in, of the settings, and of what was set aside.

const s = (n: number, one: string, more: string) => (n === 1 ? one : `${n} ${more}`);

export const moveEn = {
  title: "Moving in",
  lead: "What the old app holds comes over with a press. It's a copy: nothing changes over there, and you can press again whenever something new was written there.",
  there: (there: number, here: number) =>
    there === 0
      ? "The old app has none"
      : here >= there
        ? `All ${there} are here`
        : here
          ? `${there} in the old app, ${here} here`
          : `${there} in the old app`,
  bring: "Bring them over",
  bringOf: (what: string) => `Bring over: ${what}`,
  going: "Bringing them over",
  campaigns: "Campaigns",
  campaignsLead: "With their scripts, videos, notes and yeses. Do these first.",
  campaignsLeft: (n: number) => s(n, "1 is still over there", "are still over there"),
  campaignsNone: "Every campaign is here",
  people: "People, places and gear",
  peopleLead:
    "Models, creators, freelancers, studios and locations, with phones, prices and notes.",
  money: "Money and invoices",
  moneyLead: "What came in, what went out, and every invoice with its number.",
  tasks: "Open tasks and dates",
  tasksLead: "What isn't done yet, and what is still to come in the calendar.",
  came: (n: number, known: number) =>
    n === 0
      ? "Nothing new over there."
      : known
        ? `${s(n, "1 came over.", "came over.")} ${s(known, "1 was here already.", "were here already.")}`
        : s(n, "1 came over.", "came over."),
  left: (names: string) => `These couldn't be copied, write them by hand: ${names}`,
  photos: (n: number, of: number) => `Copying photos, ${n} of ${of}`,
  photosDone: (n: number) => s(n, "1 photo came with it.", "photos came with them."),
  photosLeft: (n: number) =>
    s(
      n,
      "1 photo stands on a site that doesn't let it be copied. It shows from there.",
      "photos stand on sites that don't let them be copied. They show from there.",
    ),
  photosAgain: "Copy the photos",
  latest: "Bring the latest",
  latestOf: (month: string) => `Bring the latest of ${month}`,
  latestTitle: "The latest from the old app",
  latestLead: "New videos, their versions, every note with its second, and who said yes.",
  news: (n: number) => s(n, "1 video has news over there", "videos have news over there"),
  noNews: "Nothing new over there",
  pair: "Which reel is each video?",
  pairLead: "Look at each one before you press. Two videos can't share a reel.",
  fixed: (reel: string) => `Goes on ${reel}, like before`,
  alone: "A reel of its own",
  about: (versions: number, notes: number) =>
    `${s(versions, "1 version", "versions")}, ${s(notes, "1 note", "notes")}`,
  state: {
    draft: "not sent yet",
    review: "with the client",
    changes: "they asked for changes",
    approved: "they said yes",
  },
  latestDone: (videos: number, versions: number, notes: number) =>
    `${s(videos, "1 video", "videos")}: ${s(versions, "1 new version", "new versions")}, ${s(notes, "1 new note", "new notes")}.`,
  latestLeft: (names: string) =>
    `Left as they are, because their reel has a video of its own here: ${names}`,
  pages: "Pages and docs",
  pagesLead: "What you wrote in the old app's own pages. It isn't coming over: keep it as a file.",
  pagesN: (n: number) => s(n, "1 page", "pages"),
  pagesNone: "You wrote no pages there",
  pagesKeep: "Keep them as a file",
  pagesFile: "Pages from the old app",
};
export type MoveWords = typeof moveEn;
export const moveFr: MoveWords = {
  title: "Emménager",
  lead: "Ce que contient l’ancienne application arrive d’un geste. C’est une copie : rien ne change là-bas, et vous pouvez recommencer dès qu’il y a du nouveau.",
  there: (there, here) =>
    there === 0
      ? "L’ancienne application n’en a pas"
      : here >= there
        ? `Tout est là : ${there}`
        : here
          ? `${there} dans l'ancienne application, ${here} ici`
          : `${there} dans l'ancienne application`,
  bring: "Les faire venir",
  bringOf: (what) => `Faire venir : ${what}`,
  going: "Ça arrive",
  campaigns: "Les campagnes",
  campaignsLead:
    "Avec leurs scripts, leurs vidéos, les remarques et les accords. Commencez par là.",
  campaignsLeft: (n) => s(n, "1 est encore là-bas", "sont encore là-bas"),
  campaignsNone: "Toutes les campagnes sont là",
  people: "Personnes, lieux et matériel",
  peopleLead:
    "Modèles, créateurs, freelances, studios et lieux, avec téléphones, prix et remarques.",
  money: "Argent et factures",
  moneyLead: "Ce qui est entré, ce qui est sorti, et chaque facture avec son numéro.",
  tasks: "Tâches et dates à venir",
  tasksLead: "Ce qui n’est pas encore fait, et ce qui vient dans le calendrier.",
  came: (n, known) =>
    n === 0
      ? "Rien de nouveau là-bas."
      : known
        ? `${s(n, "1 est arrivé.", "sont arrivés.")} ${s(known, "1 était déjà là.", "étaient déjà là.")}`
        : s(n, "1 est arrivé.", "sont arrivés."),
  left: (names) => `Impossible à copier, à écrire à la main : ${names}`,
  photos: (n, of) => `Copie des photos, ${n} sur ${of}`,
  photosDone: (n) => s(n, "1 photo est venue avec.", "photos sont venues avec."),
  photosLeft: (n) =>
    s(
      n,
      "1 photo est sur un site qui ne la laisse pas copier. Elle s’affiche de là-bas.",
      "photos sont sur des sites qui ne les laissent pas copier. Elles s’affichent de là-bas.",
    ),
  photosAgain: "Copier les photos",
  latest: "Prendre les nouveautés",
  latestOf: (month) => `Prendre les nouveautés de ${month}`,
  latestTitle: "Les nouveautés de l’ancienne application",
  latestLead:
    "Les nouvelles vidéos, leurs versions, chaque remarque avec sa seconde, et qui a dit oui.",
  news: (n) => s(n, "1 vidéo a du nouveau là-bas", "vidéos ont du nouveau là-bas"),
  noNews: "Rien de nouveau là-bas",
  pair: "À quel reel va chaque vidéo ?",
  pairLead: "Regardez chacune avant d’appuyer. Deux vidéos ne partagent pas un reel.",
  fixed: (reel) => `Va sur ${reel}, comme avant`,
  alone: "Un reel à elle",
  about: (versions, notes) =>
    `${s(versions, "une version", "versions")}, ${s(notes, "une remarque", "remarques")}`,
  state: {
    draft: "pas encore envoyée",
    review: "chez le client",
    changes: "ils demandent des changements",
    approved: "ils ont dit oui",
  },
  latestDone: (videos, versions, notes) =>
    `${s(videos, "1 vidéo", "vidéos")} : ${s(versions, "1 nouvelle version", "nouvelles versions")}, ${s(notes, "1 nouvelle remarque", "nouvelles remarques")}.`,
  latestLeft: (names) => `Laissées telles quelles, car leur reel a déjà sa vidéo ici : ${names}`,
  pages: "Pages et documents",
  pagesLead:
    "Ce que vous avez écrit dans les pages de l’ancienne application. Elles ne viennent pas : gardez-les dans un fichier.",
  pagesN: (n) => s(n, "une page", "pages en tout"),
  pagesNone: "Vous n’y avez écrit aucune page",
  pagesKeep: "Les garder dans un fichier",
  pagesFile: "Pages de l’ancienne application",
};

export const setEn = {
  title: "Settings",
  team: "Who works here",
  teamLead: "Everybody comes in with a link of their own, and sees what their work needs.",
  open: "Open the team",
  roles: [
    [
      "Founder",
      "Everything, and the only one who changes who works here, these settings and Claude's address.",
    ],
    [
      "Producer",
      "Every brand, every project, the money and the leads. Speaks to clients like you do.",
    ],
    [
      "Editor",
      "The videos, voice and tasks of the brands they cut for. No money, no phone numbers, no leads.",
    ],
    ["On a shoot", "One day, from a link: when, where, with whom, what to bring. Nothing else."],
    ["Client", "What was given to them. Who pays also sees payments and invoices."],
  ] as [string, string][],
  prices: "Prices and details",
  pricesLead: "Packs, what people cost, the goal of a month, and what stands on your papers.",
  pricesOpen: "Open prices",
  dates: "Days",
  patience: "A word on WhatsApp is ready after so many days without an answer",
  editDays: "An edit takes so many days, when nobody chose one",
  days: (n: number) => s(n, "1 day", "days"),
  moving: "Moving in",
  movingLead: "Bring over what the old app still holds.",
  movingOpen: "Open moving in",
  space: "Room for files",
  broke: "What broke",
  brokeLead: "Problems report themselves. You don't have to write one down.",
  brokeOpen: "See them",
  aside: "Set aside",
  asideLead: "Nothing is ever deleted. What somebody set aside waits here.",
  asideNone: "Nothing is set aside.",
  asideNot: "Nothing here by that name.",
  back: "Bring back",
  backOf: (name: string) => `Bring back ${name}`,
  kind: {
    person: "Somebody",
    place: "A place",
    gear: "Gear",
    line: "A payment",
    doc: "A quote or an invoice",
    task: "A task",
    format: "A format",
    plan: "A pack",
    rate: "A rate",
    reel: "A reel",
    month: "A project",
    lead: "A lead",
    offer: "A proposal",
    day: "A shoot",
    date: "A date",
    paper: "A document",
    ref: "A reference",
  },
};
export type SetWords = typeof setEn;
export const setFr: SetWords = {
  title: "Réglages",
  team: "Qui travaille ici",
  teamLead: "Chacun entre avec son propre lien, et voit ce dont son travail a besoin.",
  open: "Ouvrir l’équipe",
  roles: [
    [
      "Fondateur",
      "Tout, et le seul à changer qui travaille ici, ces réglages et l’adresse de Claude.",
    ],
    ["Production", "Chaque marque, chaque projet, l’argent et les prospects. Parle aux clients."],
    [
      "Montage",
      "Les vidéos, la voix et les tâches de ses marques. Ni argent, ni numéros, ni prospects.",
    ],
    ["En tournage", "Une journée, par un lien : quand, où, avec qui, quoi apporter. Rien d’autre."],
    ["Client·e", "Ce qui leur a été donné. Qui paie voit aussi les paiements et les factures."],
  ],
  prices: "Prix et coordonnées",
  pricesLead:
    "Les formules, ce que coûtent les gens, l’objectif du mois, et le bas de vos papiers.",
  pricesOpen: "Ouvrir les prix",
  dates: "Délais",
  patience: "Un mot sur WhatsApp est prêt après tant de jours sans réponse",
  editDays: "Un montage prend tant de jours, si personne n’a choisi",
  days: (n) => s(n, "1 jour", "jours"),
  moving: "Emménager",
  movingLead: "Faites venir ce que l’ancienne application contient encore.",
  movingOpen: "Ouvrir l’emménagement",
  space: "Place pour les fichiers",
  broke: "Ce qui a cassé",
  brokeLead: "Les problèmes se signalent tout seuls. Vous n’avez rien à noter.",
  brokeOpen: "Les voir",
  aside: "Mis de côté",
  asideLead: "Rien n’est jamais supprimé. Ce qui a été mis de côté attend ici.",
  asideNone: "Rien n’est de côté.",
  asideNot: "Rien ici sous ce nom.",
  back: "Remettre",
  backOf: (name) => `Remettre ${name}`,
  kind: {
    person: "Une personne",
    place: "Un lieu",
    gear: "Du matériel",
    line: "Un paiement",
    doc: "Un devis ou une facture",
    task: "Une tâche",
    format: "Un modèle de reel",
    plan: "Une formule",
    rate: "Un tarif",
    reel: "Un reel",
    month: "Un projet",
    lead: "Un prospect",
    offer: "Une proposition",
    day: "Un tournage",
    date: "Une date",
    paper: "Un texte",
    ref: "Une référence",
  },
};
