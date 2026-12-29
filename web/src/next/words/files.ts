// The words around files: going up, coming down, and how full the storage is.
const size = (units: [string, string, string], point: string) => (bytes: number) => {
  const gb = bytes / 1073741824;
  if (gb >= 1) return `${gb.toFixed(1).replace(".0", "").replace(".", point)} ${units[2]}`;
  const mb = Math.round(bytes / 1048576);
  return mb || !bytes ? `${mb} ${units[1]}` : `${Math.ceil(bytes / 1024)} ${units[0]}`;
};

export const filesEn = {
  size: size(["KB", "MB", "GB"], "."),
  going: "Files going up",
  sent: (sent: string, total: string) => `${sent} of ${total}`,
  waiting: "No signal. It carries on by itself.",
  stop: "Stop",
  stopped: "Stopped. Choose the same file again and it carries on from there.",
  download: "Download",
  downloadIt: (name: string) => `Download ${name}`,
  space: (used: string, all: string) => `Files: ${used} of ${all}`,
  spaceLow: (left: string) => `${left} left for files.`,
  shelf: "For now a file can weigh 50 MB. Once the big storage is on, 5 GB.",
  // handing over
  drop: "Drop the clean files here",
  dropLead: "One or several, up to 5 GB each.",
  choose: "The clean files",
  name: "The name of the file",
  remove: (name: string) => `Remove ${name}`,
  caption: "The caption",
  cover: "Words on the cover",
  coverFile: "The cover picture",
  coverName: "cover",
  coverDrop: "Drop the cover here",
  link: "Or a link to a folder",
  sending: "Sending",
  again: "Change what was handed over",
  copy: "Copy the caption",
  copied: "Copied",
  bad: "It has to be a picture: JPG, PNG or WebP.",
};
export const filesFr: typeof filesEn = {
  size: size(["Ko", "Mo", "Go"], ","),
  going: "Fichiers en cours d’envoi",
  sent: (sent, total) => `${sent} sur ${total}`,
  waiting: "Pas de réseau. L’envoi reprendra tout seul.",
  stop: "Arrêter",
  stopped: "Arrêté. Choisissez à nouveau le même fichier et l’envoi reprend là où il en était.",
  download: "Télécharger",
  downloadIt: (name) => `Télécharger ${name}`,
  space: (used, all) => `Fichiers : ${used} sur ${all}`,
  spaceLow: (left) => `Il reste ${left} pour les fichiers.`,
  shelf: "Pour l’instant, un fichier peut peser 50 Mo. Une fois le grand stockage activé, 5 Go.",
  drop: "Déposez les fichiers propres ici",
  dropLead: "Un ou plusieurs, 5 Go maximum chacun.",
  choose: "Les fichiers propres",
  name: "Le nom du fichier",
  remove: (name) => `Retirer ${name}`,
  caption: "La légende",
  cover: "Les mots sur la couverture",
  coverFile: "L’image de couverture",
  coverName: "couverture",
  coverDrop: "Déposez la couverture ici",
  link: "Ou un lien vers un dossier",
  sending: "Envoi en cours",
  again: "Changer ce qui a été livré",
  copy: "Copier la légende",
  copied: "Copié",
  bad: "Il faut une image : JPG, PNG ou WebP.",
};
