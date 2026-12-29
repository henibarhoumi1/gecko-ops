import { moveFr, setFr } from "./move";
import { claudeFr, leadsFr, teamFr } from "./leads";
import { postFr } from "./post";
import { calendarFr, faceFr, joinFr, todayFr } from "./today";
import { leadFr, offerFr } from "./sell";
import { filesFr } from "./files";
import { reviewFr } from "./review";
import { shootsFr } from "./shoots";
import { yoursFr } from "./yours";
import { resultsFr } from "./results";
import { boxFr, takeFr } from "./take";
import { spaceFr } from "./space";
import { brandsFr, deskFr, nudgeFr, tasksFr, webFr } from "./run";
import { castFr } from "./cast";
import { financeFr, paperFr } from "./finance";
import { bookFr, studioFr } from "./studio";
import { formFr } from "./form";
import { shelfFr } from "./shelf";
import { deliveryFr, finalFr } from "./delivery";
import { bringFr, cutFr, moneyFr } from "./film";
import { readFr, writeFr } from "./write";
import type { Words } from "./en";

const reels = (n: number) => `${n} ${n <= 1 ? "reel" : "reels"}`;
/** "de janvier", "d'avril". */

export const fr: Words = {
  app: "Gecko",
  lang: { en: "English", fr: "Français", label: "Langue" },

  signIn: {
    title: "Connexion",
    lead: "Pour l’équipe Gecko. Si vous êtes client, ouvrez le lien que Gecko vous a envoyé.",
    email: "Votre e-mail",
    send: "Recevoir un lien",
    sending: "Envoi",
    sentTitle: "Regardez vos e-mails",
    sent: (email) => `Un lien de connexion arrive à ${email}. Ouvrez-le sur cet appareil.`,
    other: "Utiliser un autre e-mail",
    needsEmail: "Tapez d’abord votre e-mail.",
    tryIt: "Essayer avec des personnes inventées",
  },
  begin: {
    title: "Le studio est vide. Tout commence avec vous.",
    lead: "Votre équipe et vos clients verront ce nom.",
    name: "Votre nom",
    go: "Ouvrir le studio",
  },
  nobody: {
    title: "Ce compte n’a pas encore sa place ici",
    lead: "Les clients entrent avec un lien de Gecko. Si vous en aviez un, demandez-en un nouveau.",
  },
  open: {
    title: "Votre projet avec Gecko est prêt",
    lead: "Vous pourrez y lire, changer et valider les idées, les scripts et les vidéos. Pas de mot de passe, pas de compte à créer.",
    go: "Ouvrir mon projet",
    going: "Ouverture",
    already: (name) => `La session de ${name} est ouverte ici`,
    alreadyLead: "Ouvrir ce lien déconnecte cette personne sur cet appareil.",
    anyway: "Ouvrir le lien",
    stay: "Rester où je suis",
    ask: "Demandez un nouveau lien à Gecko. C’est l’affaire d’une seconde.",
    toMonth: "Aller à mon projet",
    notYet:
      "Il ne peut pas encore s’ouvrir. Votre lien reste valable : réessayez plus tard, ou dites-le à Gecko.",
    wrong: {
      link_unknown: "Ce lien est incomplet",
      link_used: "Ce lien a déjà été ouvert",
      link_old: "Ce lien a expiré",
      link_replaced: "Gecko vous a envoyé un lien plus récent",
    },
    wrongLead: {
      link_unknown:
        "Il en manque peut-être un bout. Rouvrez-le depuis le message, ou copiez-le en entier.",
      link_used: "Il ne marche qu’une fois. Si c’était vous, ouvrez Gecko sur le premier appareil.",
      link_old: "Un lien marche pendant 14 jours.",
      link_replaced: "Prenez le dernier dans vos messages.",
    },
  },

  nav: {
    pages: "Pages",
    months: "Projets",
    running: "Projets en cours",
    you: "Vous et vos réglages",
    quick: "Tous les jours",
    menu: "Plus",
  },
  me: {
    role: { founder: "Fondateur", producer: "Production", editor: "Montage" },
    out: "Se déconnecter",
    outClientTitle: "Se déconnecter de cet appareil ?",
    outClient:
      "Il n’y a pas de mot de passe : pour revenir, il vous faudra un nouveau lien de Gecko.",
    broke: "Ce qui a cassé",
  },

  saved: {
    saved: "Enregistré",
    saving: "Enregistrement",
    offline: "Hors ligne",
    waiting: (n) => `${n} à envoyer au retour du réseau`,
  },
  states: {
    loading: "Ouverture",
    offlineTitle: "Pas de réseau",
    offline:
      "Cette page n’a pas encore été ouverte sur cet appareil. Elle s’ouvrira seule au retour du réseau.",
    lastSeen: (when) => `Pas de réseau. Voici la page telle qu’elle était ${when}.`,
    goneTitle: "Il n’y a rien ici",
    gone: "La page a été retirée, ou elle n’est pas pour vous.",
    brokeTitle: "Quelque chose a cassé de notre côté",
    broke:
      "C’est signalé, avec ce qui s’est passé juste avant. Ce que vous avez écrit est en sécurité.",
    again: "Réessayer",
    back: "Retour aux projets",
    notReadyTitle: "La base de données n’est pas prête pour cette version",
    notReady: "Les tables de la nouvelle app n’y ont pas encore été ajoutées. Rien n’est perdu.",
  },

  months: {
    add: "Nouveau reel",
    title: "Projets",
    new: "Nouveau projet",
    emptyTitle: "Aucun projet pour l’instant",
    empty: "Ouvrez-en un pour une marque : un mois, ou un nom à lui, c’est tout.",
    emptyEditor: "Une marque apparaîtra ici dès qu’on vous en confiera une à monter.",
    nothing: "Vide",
    reels,
  },
  newMonth: {
    title: "Nouveau projet",
    brand: "Marque",
    another: "Une autre marque",
    brandName: "Nom de la marque",
    month: "Quel mois",
    called: "Nom du projet, s’il en a un",
    calledHint: "Lancement Ramadan",
    go: "Ouvrir le projet",
    needsBrand: "Donnez un nom à la marque.",
    exists: (brand, month) => `${brand} a déjà un projet à ce nom : ${month}.`,
  },
  month: {
    emptyTitle: (month) => `${month} est encore vide`,
    empty:
      "Les reels, carrousels et photos se rangent ici, avec un anneau qui dit où chacun en est.",
    untitled: "Sans titre",
    people: "Personnes",
    nobody: "Personne de la marque ne peut encore ouvrir ce projet.",
    log: "Ce qui s’est passé",
    logEmpty: "Rien pour l’instant.",
    details: "Détails",
  },
  look: {
    open: "Voir sa page",
    openFor: (name) => `Voir ce que voit ${name}`,
    label: "Vue d’un client",
    title: (name) => `Voici ce que voit ${name}.`,
    lead: "Promenez-vous librement : rien de ce que vous touchez n’est envoyé.",
    back: "Retour à Gecko",
    noTitle: "Cette page est pour Gecko",
    no: "Connectez-vous d’abord à Gecko sur cet appareil. Si c’est fait, cette personne a peut-être été retirée.",
  },
  person: {
    in: "L’a ouvert",
    link: (day) => `Lien prêt, valable jusqu’au ${day}`,
    noLink: "Le lien a expiré",
    waiting: "Le lien partira au retour du réseau",
    reads: "Lecture seule",
    noMoney: "Sans les prix",
    newLink: "Nouveau lien",
    newLinkFor: (name) => `Nouveau lien pour ${name}`,
  },
  invite: {
    title: "Inviter un client",
    go: "Inviter",
    name: "Son nom",
    namePlace: "Yasmine",
    may: "Cette personne peut",
    decides: "Dire oui et changer des mots",
    money: "Voir les prix et les paiements",
    lang: "Message en",
    make: "Créer le lien",
    needsName: "Pour qui est ce lien ?",
    readyTitle: (name) => `Le lien pour ${name}`,
    ready: (day) => `Il marche une seule fois, jusqu’au ${day}.`,
    note: "Il n’est gardé nulle part. S’il se perd, créez-en un nouveau.",
    message: "Le message",
    copy: "Copier le message",
    copied: "Copié",
    whatsapp: "Ouvrir WhatsApp",
    done: "Terminé",
    waiting: "Pas de réseau. Le lien marchera une fois l’envoi fait.",
  },

  reel: {
    kind: { reel: "Reel", carousel: "Carrousel", photos: "Photos" },
    draft: "Brouillon",
    idea: "Idée validée",
    sent: "Chez le client",
    back: "Réponse reçue",
    shoot: "Validé, à tourner",
    edit: "Au montage",
    ready: "Prêt à livrer",
    live: "En ligne",
  },
  client: {
    write: "Écrire à Gecko sur WhatsApp",
    writeText: (brand, month) => `Bonjour Heni, à propos de ${brand}, ${month} : `,
    yesOn: (day) => `Vous avez dit oui le ${day}`,
    hello: (name, brand) => `Bonjour ${name}, voici où en est ${brand}.`,
    emptyTitle: (month) => `${month} commence ici`,
    empty:
      "Gecko prépare vos idées. Vous recevrez un seul message, quand il y aura quelque chose à lire.",
    road: "Où en est votre projet",
    stage: {
      creative: "idées et scripts",
      production: "à tourner",
      post: "au montage",
      ready: "prêts",
      live: "en ligne",
    },
    waitingTitle: (n) =>
      n === 1 ? "Une chose attend votre oui" : `${n} choses attendent votre oui`,
    nothingTitle: "Rien ne vous attend",
    list: (month) => `${month}, un par un`,
    more: (n) => (n === 1 ? "Un autre" : `${n} autres`),
    toRead: "À lire",
    toWatch: "À regarder",
    toTake: "Prêt pour vous",
    yes: "Vous avez dit oui",
    answered: "Gecko a votre réponse",
    written: "En cours d’écriture",
    live: "En ligne",
    months: "Vos projets",
    noneTitle: "Votre projet n’est pas encore ouvert",
    none: "Gecko vous enverra un message dès qu’il le sera.",
  },

  shoot: {
    title: "Le tournage",
    none: "Pas encore de date.",
    set: "Choisir la date",
    change: "Modifier",
    day: "Date",
    at: "Heure",
    place: "Lieu",
    placeHint: "L’adresse, ou un nom qu’ils connaissent",
    ready: "Ce qu’ils préparent",
    readyHint: "Une chose par ligne. Le client lit cette liste.",
    save: "Enregistrer",
    clear: "Retirer la date",
    needsDay: "Choisissez d’abord une date.",
    saved: "Le client le voit maintenant.",
    when: (day, at) => (at ? `${day} à ${at}` : day),
    forYou: "À préparer",
  },

  log: {
    shoot: (who) =>
      who === "Vous" ? "Vous avez changé le tournage" : `${who} a changé le tournage`,
    reopen: (who) =>
      who === "Vous"
        ? "Vous avez demandé un changement après un oui"
        : `${who} a demandé un changement après un oui`,
    month: (who) => (who === "Vous" ? "Vous avez ouvert ce projet" : `${who} a ouvert ce projet`),
    invite: (who, name) =>
      who === "Vous" ? `Vous avez invité ${name}` : `${who} a invité ${name}`,
    link: (who, name) =>
      who === "Vous"
        ? `Vous avez créé un nouveau lien pour ${name}`
        : `${who} a créé un nouveau lien pour ${name}`,
    opened: (who) => `${who} a ouvert le lien`,
    bring: (who) =>
      who === "Vous"
        ? "Vous avez repris ce projet depuis l’ancienne app"
        : `${who} a repris ce projet depuis l’ancienne app`,
    cut_plan: (who) => `${who} a planifié une vidéo`,
    cut_start: (who) => `${who} a commencé une vidéo`,
    cut_try: (who) => `${who} a montré une vidéo à l’équipe`,
    cut_back: (who) => `${who} a regardé une vidéo : pas encore`,
    join: (who) => `${who} a réuni une vidéo et son script`,
    paid: (who) =>
      who === "Vous" ? "Vous avez noté un paiement reçu" : `${who} a noté un paiement reçu`,
    unpaid: (who) =>
      who === "Vous" ? "Vous avez noté un paiement non reçu" : `${who} a noté un paiement non reçu`,
    deliver: (who) =>
      who === "Vous" ? "Vous avez livré les fichiers" : `${who} a livré les fichiers`,
    posted: (who) =>
      who === "Vous" ? "Vous avez mis un reel en ligne" : `${who} a mis un reel en ligne`,
    brand_form: (who) => `${who} a répondu à vos questions`,
    client_idea: (who) => `${who} a ajouté une idée`,
    offer_paid: (who) =>
      who === "Vous" ? "Vous avez ouvert ce projet" : `${who} a ouvert ce projet`,
    you: "Vous",
    undone: "annulé",
    send: (who) => (who === "Vous" ? "Vous avez envoyé un reel" : `${who} a envoyé un reel`),
    yes: (who) => (who === "Vous" ? "Vous avez dit oui à un reel" : `${who} a dit oui à un reel`),
    answer: (who) =>
      who === "Vous" ? "Vous avez répondu sur un reel" : `${who} a répondu sur un reel`,
    filmed: (who) => (who === "Vous" ? "Vous avez tourné un reel" : `${who} a tourné un reel`),
    already: (who) =>
      who === "Vous"
        ? "Vous avez dit qu’un reel était déjà tourné"
        : `${who} a dit qu’un reel était déjà tourné`,
    brand_name: (who) => `${who === "Vous" ? "Vous avez" : `${who} a`} changé le nom de la marque`,
    other: (who) => (who === "Vous" ? "Vous avez modifié un reel" : `${who} a modifié un reel`),
  },
  done: {
    month: (name) => `${name} est ouvert.`,
    undo: "Annuler",
    undone: "C’est annulé.",
    close: "Fermer",
  },

  cut: cutFr,
  files: filesFr,
  review: reviewFr,
  shoots: shootsFr,
  studio: studioFr,
  book: bookFr,
  cast: castFr,
  tasks: tasksFr,
  results: resultsFr,
  yours: yoursFr,
  take: takeFr,
  box: boxFr,
  move: moveFr,
  set: setFr,
  space: spaceFr,
  brands: brandsFr,
  nudge: nudgeFr,
  web: webFr,
  desk: deskFr,
  finance: financeFr,
  paper: paperFr,
  money: moneyFr,
  bring: bringFr,
  today: todayFr,
  post: postFr,
  calendar: calendarFr,
  face: faceFr,
  join: joinFr,
  leads: leadsFr,
  claude: claudeFr,
  team: teamFr,
  offer: offerFr,
  lead: leadFr,
  form: formFr,
  shelf: shelfFr,
  delivery: deliveryFr,
  final: finalFr,
  write: writeFr,
  read: readFr,

  problems: {
    title: "Ce qui a cassé",
    lead: "Chaque panne se signale seule, avec les gestes juste avant. Jamais ce qui a été écrit.",
    empty: "Rien n’a cassé.",
    before: "Juste avant",
  },

  no: {
    sign_in:
      "Vous avez été déconnecté. Ce que vous avez fait est gardé ici, et partira à votre retour.",
    not_found: "Ce n’est plus là.",
    not_you: "Ce n’est pas à vous de le faire.",
    paid_already:
      "Une partie est déjà arrivée. Ce qui est payé ne change plus, seulement le reste.",
    only_looking: "Vous regardez seulement. Rien n’a été envoyé.",
    exists: "C’est déjà noté.",
    not_now: "Impossible maintenant. Quelqu’un a peut-être été plus rapide.",
    needs_words: "Il manque un mot.",
    needs_content: "Il n’y a encore rien à envoyer.",
    needs_items: "Dites ce qu’il faut changer.",
    needs_picks: "Choisissez d’abord les accroches.",
    nothing_new: "Rien n’a changé depuis la dernière fois.",
    nothing_to_undo: "Trop tard pour revenir en arrière.",
    changed_since: "La page a changé pendant votre lecture. Regardez-la à nouveau.",
    deposit_first: "L’acompte ouvre le tournage.",
    balance_first: "Le solde ouvre les fichiers.",
    month_exists: "Cette marque a déjà un projet à ce nom.",
    not_ready: "La base de données n’est pas encore prête pour cette version.",
    email_unknown: "Aucun accès Gecko pour cet e-mail.",
    too_big:
      "Ce fichier est trop lourd. La limite est de 5 Go, ou 50 Mo tant que le grand stockage n’est pas activé.",
    no_room: "Il n’y a plus de place pour les fichiers. Prévenez le fondateur.",
    wrong_kind: "Ce genre de fichier ne va pas ici.",
    needs_files: "Le fichier n’est pas arrivé en entier. Choisissez-le à nouveau.",
    slow_down: "Trop d’e-mails d’un coup. Attendez une minute.",
    offline: "Pas de réseau. Réessayez dans un instant.",
    broken: "Quelque chose a cassé de notre côté. C’est signalé.",
  },
};
