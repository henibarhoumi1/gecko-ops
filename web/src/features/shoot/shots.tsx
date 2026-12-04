import { useId, type ReactNode } from "react";
import { t } from "@/lib/i18n";

/**
 * The shot library: every frame a reel is usually built from, drawn the way the camera sees it (9:16).
 * A line of a script picks one or more of these on set; the database keeps only the ids
 * (shoot_day_reels.line_shots, ids match ^[a-z0-9-]{1,40}$), so a drawing can be redrawn without losing picks.
 */

export type ShotFamily = "talk" | "skit" | "ugc" | "product" | "move" | "podcast";

export interface Shot {
  id: string;
  family: ShotFamily;
  name: () => string;
  /** One short line for the camera: lens, height, what must be in frame. */
  tip: () => string;
  draw: () => ReactNode;
}

export const FAMILIES: { id: ShotFamily; name: () => string }[] = [
  { id: "talk", name: () => t("Talking head", "Face caméra") },
  { id: "skit", name: () => t("Skit & conversation", "Sketch & dialogue") },
  { id: "ugc", name: () => t("UGC & phone", "UGC & téléphone") },
  { id: "product", name: () => t("Product", "Produit") },
  { id: "move", name: () => t("Movement & cinematic", "Mouvement & cinéma") },
  { id: "podcast", name: () => t("Podcast", "Podcast") },
];

// ---------- drawing pieces (viewBox 0 0 90 160) ----------

const INK = "currentColor";

/** A person seen from the front (or from behind: a solid head). s = scale, 1 is head-and-shoulders size. */
function Person({
  x,
  y,
  s = 1,
  back = false,
  look,
}: {
  x: number;
  y: number;
  s?: number;
  back?: boolean;
  /** Eyes looking left or right; none looks at the camera. */
  look?: "left" | "right";
}) {
  const r = 11 * s;
  const eye = look === "left" ? -2.6 * s : look === "right" ? 2.6 * s : 0;
  return (
    <g>
      <path
        d={`M${x - 22 * s} ${y + 46 * s} C${x - 22 * s} ${y + 22 * s} ${x - 12 * s} ${y + 15 * s} ${x} ${y + 15 * s} C${x + 12 * s} ${y + 15 * s} ${x + 22 * s} ${y + 22 * s} ${x + 22 * s} ${y + 46 * s}`}
        fill="#fff"
        stroke={INK}
        strokeWidth={1.4}
      />
      <circle cx={x} cy={y} r={r} fill={back ? INK : "#fff"} stroke={INK} strokeWidth={1.4} />
      {!back && (
        <>
          <circle cx={x - 3.6 * s + eye} cy={y - 1 * s} r={1.1 * s} fill={INK} />
          <circle cx={x + 3.6 * s + eye} cy={y - 1 * s} r={1.1 * s} fill={INK} />
          <path
            d={`M${x - 3 * s + eye} ${y + 4.5 * s} Q${x + eye} ${y + 6.5 * s} ${x + 3 * s + eye} ${y + 4.5 * s}`}
            fill="none"
            stroke={INK}
            strokeWidth={1.1}
            strokeLinecap="round"
          />
        </>
      )}
    </g>
  );
}

/** A bottle of the product, the accent of every drawing. */
function Bottle({ x, y, s = 1, tilt = 0 }: { x: number; y: number; s?: number; tilt?: number }) {
  return (
    <g transform={`rotate(${tilt} ${x} ${y})`}>
      <rect
        x={x - 7 * s}
        y={y - 9 * s}
        width={14 * s}
        height={30 * s}
        rx={4 * s}
        className="shot-accent"
        stroke={INK}
        strokeWidth={1.3}
      />
      <rect
        x={x - 3.5 * s}
        y={y - 15 * s}
        width={7 * s}
        height={7 * s}
        rx={1.5 * s}
        fill="#fff"
        stroke={INK}
        strokeWidth={1.3}
      />
      <rect x={x - 5 * s} y={y} width={10 * s} height={8 * s} rx={1} fill="#fff" opacity={0.9} />
    </g>
  );
}

/** A hand coming in from the bottom edge: forearm, palm, four fingers and a thumb. */
function Hand({ x, y, s = 1, flip = false }: { x: number; y: number; s?: number; flip?: boolean }) {
  const f = flip ? -1 : 1;
  const X = (dx: number) => x + dx * s * f;
  const Y = (dy: number) => y + dy * s;
  return (
    <g fill="#fff" stroke={INK} strokeWidth={1.2} strokeLinejoin="round" strokeLinecap="round">
      <path
        d={`M${X(-6)} ${Y(44)} L${X(-7)} ${Y(14)} Q${X(-12)} ${Y(10)} ${X(-13)} ${Y(4)} Q${X(-13)} ${Y(0)} ${X(-9)} ${Y(2)} L${X(-6)} ${Y(7)} L${X(-6)} ${Y(-2)} Q${X(-6)} ${Y(-5)} ${X(-3.5)} ${Y(-5)} Q${X(-1)} ${Y(-5)} ${X(-1)} ${Y(-2)} L${X(-1)} ${Y(-4)} Q${X(-1)} ${Y(-7)} ${X(1.5)} ${Y(-7)} Q${X(4)} ${Y(-7)} ${X(4)} ${Y(-4)} L${X(4)} ${Y(-3)} Q${X(4)} ${Y(-6)} ${X(6.5)} ${Y(-6)} Q${X(9)} ${Y(-6)} ${X(9)} ${Y(-3)} L${X(9)} ${Y(-1)} Q${X(9)} ${Y(-3)} ${X(11)} ${Y(-3)} Q${X(13)} ${Y(-3)} ${X(13)} ${Y(0)} L${X(12)} ${Y(14)} L${X(10)} ${Y(44)}`}
      />
    </g>
  );
}

/** The pack, as a box. */
function Pack({ x, y, s = 1 }: { x: number; y: number; s?: number }) {
  const w = 30 * s;
  const h = 20 * s;
  const d = 8 * s;
  return (
    <g stroke={INK} strokeWidth={1.3} strokeLinejoin="round">
      <path d={`M${x - w / 2} ${y} l${d} ${-d} h${w} l${-d} ${d} z`} fill="#fff" />
      <path d={`M${x + w / 2} ${y} l${d} ${-d} v${h} l${-d} ${d} z`} fill="#fff" />
      <rect x={x - w / 2} y={y} width={w} height={h} className="shot-accent" />
    </g>
  );
}

/** An arrow from a to b, for camera moves. */
function Arrow({
  from,
  to,
  dashed = false,
}: {
  from: [number, number];
  to: [number, number];
  dashed?: boolean;
}) {
  const [x1, y1] = from;
  const [x2, y2] = to;
  const a = Math.atan2(y2 - y1, x2 - x1);
  const head = (da: number) => `${x2 - 6 * Math.cos(a + da)} ${y2 - 6 * Math.sin(a + da)}`;
  return (
    <g stroke={INK} strokeWidth={1.6} strokeLinecap="round" fill="none">
      <line x1={x1} y1={y1} x2={x2} y2={y2} strokeDasharray={dashed ? "3 3" : undefined} />
      <path d={`M${head(0.45)} L${x2} ${y2} L${head(-0.45)}`} />
    </g>
  );
}

/** A floor or table line across the frame. */
const Floor = ({ y }: { y: number }) => (
  <line x1={4} y1={y} x2={86} y2={y} stroke={INK} strokeWidth={1} opacity={0.35} />
);

const Label = ({ x, y, children }: { x: number; y: number; children: ReactNode }) => (
  <text
    x={x}
    y={y}
    textAnchor="middle"
    fontSize={8}
    fontWeight={800}
    fill={INK}
    fontFamily="inherit"
  >
    {children}
  </text>
);

// ---------- the library ----------

export const SHOTS: Shot[] = [
  // Talking head
  {
    id: "th-close",
    family: "talk",
    name: () => t("Close-up to camera", "Gros plan face caméra"),
    tip: () =>
      t(
        "Eyes on the top third, lens at eye height.",
        "Yeux au tiers haut, objectif à hauteur des yeux.",
      ),
    draw: () => <Person x={45} y={70} s={2.3} />,
  },
  {
    id: "th-medium",
    family: "talk",
    name: () => t("Medium to camera", "Plan taille face caméra"),
    tip: () =>
      t("Waist up, room for hands and a product.", "Taille, place pour les mains et un produit."),
    draw: () => (
      <>
        <Person x={45} y={58} s={1.6} />
        <Bottle x={64} y={118} s={0.9} />
      </>
    ),
  },
  {
    id: "th-three-quarter",
    family: "talk",
    name: () => t("Three-quarter, looking off", "Trois-quarts, regard hors champ"),
    tip: () =>
      t(
        "Interview look: eyes just off the lens.",
        "Look interview : regard juste à côté de l'objectif.",
      ),
    draw: () => <Person x={38} y={66} s={1.9} look="right" />,
  },
  {
    id: "th-expert",
    family: "talk",
    name: () => t("Expert at the table", "Expert à table"),
    tip: () =>
      t(
        "Products lined up in front, apron on, slightly low lens.",
        "Produits alignés devant, tablier, objectif un peu bas.",
      ),
    draw: () => (
      <>
        <Person x={45} y={52} s={1.4} />
        <Floor y={112} />
        <Bottle x={24} y={104} s={0.6} />
        <Bottle x={38} y={104} s={0.6} />
        <Bottle x={52} y={104} s={0.6} />
        <Bottle x={66} y={104} s={0.6} />
      </>
    ),
  },
  {
    id: "th-walk",
    family: "talk",
    name: () => t("Walk and talk", "Marche et parle"),
    tip: () =>
      t(
        "Camera walks backwards, gimbal or steady hands.",
        "La caméra recule, gimbal ou mains stables.",
      ),
    draw: () => (
      <>
        <Person x={45} y={56} s={1.3} />
        <Floor y={140} />
        <Arrow from={[45, 150]} to={[45, 128]} />
      </>
    ),
  },
  // Skit & conversation
  {
    id: "wide-room",
    family: "skit",
    name: () => t("Wide: the whole room", "Large : toute la pièce"),
    tip: () =>
      t(
        "The safety shot. Shoot every scene once like this.",
        "Le plan de sécurité. Chaque scène une fois comme ça.",
      ),
    draw: () => (
      <>
        <path
          d="M4 40 L28 56 L62 56 L86 40 M28 56 L28 118 L62 118 L62 56 M4 140 L28 118 M86 140 L62 118"
          fill="none"
          stroke={INK}
          strokeWidth={1}
          opacity={0.45}
        />
        <Person x={36} y={96} s={0.55} />
        <Person x={54} y={98} s={0.55} />
      </>
    ),
  },
  {
    id: "two-shot",
    family: "skit",
    name: () => t("Two-shot", "Plan à deux"),
    tip: () =>
      t(
        "Both faces in, a little space between them.",
        "Les deux visages, un peu d'espace entre eux.",
      ),
    draw: () => (
      <>
        <Person x={28} y={72} s={1.05} look="right" />
        <Person x={63} y={72} s={1.05} look="left" />
      </>
    ),
  },
  {
    id: "ots",
    family: "skit",
    name: () => t("Over the shoulder", "Par-dessus l'épaule"),
    tip: () =>
      t("Shoot it both ways for the edit.", "À tourner dans les deux sens pour le montage."),
    draw: () => (
      <>
        <Person x={58} y={62} s={1.1} look="left" />
        <Person x={18} y={102} s={1.9} back />
      </>
    ),
  },
  {
    id: "reaction",
    family: "skit",
    name: () => t("Reaction close-up", "Gros plan réaction"),
    tip: () =>
      t(
        "Shoot reactions alone after the scene: shock, laugh, side-eye.",
        "Les réactions seules après la scène : choc, rire, regard en coin.",
      ),
    draw: () => (
      <>
        <Person x={45} y={74} s={2.2} />
        <path
          d="M14 30 l6 8 M76 30 l-6 8 M45 18 v10"
          stroke={INK}
          strokeWidth={1.6}
          strokeLinecap="round"
        />
      </>
    ),
  },
  {
    id: "doorway",
    family: "skit",
    name: () => t("Entrance through a door", "Entrée par une porte"),
    tip: () =>
      t(
        "Lock the frame on the door, the talent walks in.",
        "Cadre fixe sur la porte, le talent entre.",
      ),
    draw: () => (
      <>
        <rect x={24} y={34} width={42} height={106} fill="none" stroke={INK} strokeWidth={1.4} />
        <Person x={45} y={74} s={0.9} />
        <Arrow from={[45, 150]} to={[45, 134]} dashed />
      </>
    ),
  },
  {
    id: "window-pov",
    family: "skit",
    name: () => t("Through the window", "À travers la fenêtre"),
    tip: () =>
      t(
        "Frame inside the window frame, curtain at the edge.",
        "Cadrer dans la fenêtre, rideau au bord.",
      ),
    draw: () => (
      <>
        <rect x={10} y={28} width={70} height={92} fill="none" stroke={INK} strokeWidth={1.6} />
        <line x1={45} y1={28} x2={45} y2={120} stroke={INK} strokeWidth={1.2} />
        <line x1={10} y1={74} x2={80} y2={74} stroke={INK} strokeWidth={1.2} />
        <path
          d="M10 28 Q22 70 12 120 L10 120 Z"
          className="shot-accent"
          stroke={INK}
          strokeWidth={1}
        />
        <Person x={60} y={86} s={0.55} />
      </>
    ),
  },
  {
    id: "video-call",
    family: "skit",
    name: () => t("Video call, split", "Appel vidéo, écran partagé"),
    tip: () =>
      t(
        "Shoot each side on its own, same height, phone held vertical.",
        "Chaque côté seul, même hauteur, téléphone vertical.",
      ),
    draw: () => (
      <>
        <line x1={4} y1={80} x2={86} y2={80} stroke={INK} strokeWidth={1.4} />
        <Person x={45} y={36} s={0.95} />
        <Person x={45} y={114} s={0.95} />
      </>
    ),
  },
  // UGC & phone
  {
    id: "selfie",
    family: "ugc",
    name: () => t("Selfie, arm's length", "Selfie, bras tendu"),
    tip: () =>
      t(
        "Phone camera, slightly above eye line, handheld.",
        "Caméra du téléphone, un peu au-dessus des yeux, à la main.",
      ),
    draw: () => (
      <>
        <Person x={48} y={66} s={1.9} />
        <path d="M4 150 L18 112" stroke={INK} strokeWidth={6} strokeLinecap="round" opacity={0.2} />
      </>
    ),
  },
  {
    id: "pov-hands",
    family: "ugc",
    name: () => t("POV: hands and product", "POV : mains et produit"),
    tip: () =>
      t(
        "Camera at the chest, the viewer's own hands.",
        "Caméra à la poitrine, les mains du spectateur.",
      ),
    draw: () => (
      <>
        <Bottle x={45} y={70} s={1.2} />
        <Hand x={30} y={92} s={1.1} />
        <Hand x={60} y={92} s={1.1} flip />
      </>
    ),
  },
  {
    id: "mirror",
    family: "ugc",
    name: () => t("Mirror selfie", "Selfie miroir"),
    tip: () =>
      t(
        "Phone covers part of the face, product in the other hand.",
        "Le téléphone cache une partie du visage, produit dans l'autre main.",
      ),
    draw: () => (
      <>
        <rect
          x={8}
          y={14}
          width={74}
          height={132}
          rx={30}
          fill="none"
          stroke={INK}
          strokeWidth={1.2}
          opacity={0.5}
        />
        <Person x={45} y={62} s={1.4} />
        <rect x={52} y={60} width={12} height={22} rx={2.5} fill={INK} />
      </>
    ),
  },
  {
    id: "unbox-top",
    family: "ugc",
    name: () => t("Unboxing from above", "Déballage vu du dessus"),
    tip: () =>
      t(
        "Phone straight down over the table, hands open the pack.",
        "Téléphone à la verticale de la table, les mains ouvrent le pack.",
      ),
    draw: () => (
      <>
        <Label x={45} y={18}>
          TOP
        </Label>
        <rect
          x={20}
          y={46}
          width={50}
          height={52}
          rx={2}
          className="shot-accent"
          stroke={INK}
          strokeWidth={1.4}
        />
        <path d="M20 46 L10 30 M70 46 L80 30" stroke={INK} strokeWidth={1.3} />
        <Hand x={22} y={104} s={0.9} />
        <Hand x={68} y={104} s={0.9} flip />
      </>
    ),
  },
  {
    id: "comment-reply",
    family: "ugc",
    name: () => t("Reply to a comment", "Réponse à un commentaire"),
    tip: () =>
      t(
        "Leave the top third empty for the comment sticker.",
        "Laisser le tiers haut vide pour le commentaire.",
      ),
    draw: () => (
      <>
        <rect
          x={10}
          y={14}
          width={70}
          height={26}
          rx={8}
          className="shot-accent"
          stroke={INK}
          strokeWidth={1.2}
        />
        <line x1={18} y1={24} x2={66} y2={24} stroke={INK} strokeWidth={1.4} />
        <line x1={18} y1={31} x2={50} y2={31} stroke={INK} strokeWidth={1.4} />
        <Person x={45} y={84} s={1.6} />
      </>
    ),
  },
  // Product
  {
    id: "hero",
    family: "product",
    name: () => t("Product hero", "Produit héros"),
    tip: () =>
      t(
        "Clean label to camera, lens a little low, soft side light.",
        "Étiquette face caméra, objectif un peu bas, lumière latérale douce.",
      ),
    draw: () => (
      <>
        <Floor y={124} />
        <Bottle x={45} y={88} s={1.9} />
      </>
    ),
  },
  {
    id: "macro",
    family: "product",
    name: () => t("Macro: the dirt going", "Macro : la saleté qui part"),
    tip: () =>
      t(
        "As close as the lens focuses. Grease, foam, a drop.",
        "Au plus près de la mise au point. Graisse, mousse, une goutte.",
      ),
    draw: () => (
      <>
        <circle cx={45} cy={80} r={34} fill="none" stroke={INK} strokeWidth={1.4} />
        <circle cx={38} cy={72} r={8} className="shot-accent" stroke={INK} strokeWidth={1.2} />
        <circle cx={55} cy={88} r={5} fill="#fff" stroke={INK} strokeWidth={1.2} />
        <circle cx={50} cy={66} r={3} fill="#fff" stroke={INK} strokeWidth={1.2} />
      </>
    ),
  },
  {
    id: "spray",
    family: "product",
    name: () => t("Spray or pour, slow motion", "Spray ou versement, ralenti"),
    tip: () =>
      t(
        "Side light against a dark background, 60 fps or more.",
        "Lumière latérale sur fond sombre, 60 i/s ou plus.",
      ),
    draw: () => (
      <>
        <Bottle x={28} y={70} s={1.3} tilt={-20} />
        <path
          d="M44 56 L80 44 M44 60 L82 62 M44 64 L78 80"
          stroke={INK}
          strokeWidth={1.2}
          strokeDasharray="2 3"
          strokeLinecap="round"
        />
      </>
    ),
  },
  {
    id: "before-after",
    family: "product",
    name: () => t("Before / after, same frame", "Avant / après, même cadre"),
    tip: () =>
      t(
        "Tripod locked, nothing moves between the two takes.",
        "Trépied bloqué, rien ne bouge entre les deux prises.",
      ),
    draw: () => (
      <>
        <line x1={4} y1={80} x2={86} y2={80} stroke={INK} strokeWidth={1.4} />
        <circle cx={30} cy={44} r={6} fill={INK} opacity={0.6} />
        <circle cx={52} cy={36} r={4} fill={INK} opacity={0.6} />
        <circle cx={60} cy={54} r={7} fill={INK} opacity={0.6} />
        <path
          d="M30 116 l4 -8 l4 8 l-4 8 z M56 108 l3 -6 l3 6 l-3 6 z"
          className="shot-accent"
          stroke={INK}
          strokeWidth={1}
        />
        <Label x={45} y={74}>
          BEFORE
        </Label>
        <Label x={45} y={152}>
          AFTER
        </Label>
      </>
    ),
  },
  {
    id: "side-by-side",
    family: "product",
    name: () => t("Side-by-side test", "Test côte à côte"),
    tip: () =>
      t(
        "Same surface, same number of wipes, unbranded rival only.",
        "Même surface, même nombre de passages, rival sans marque.",
      ),
    draw: () => (
      <>
        <line x1={45} y1={4} x2={45} y2={156} stroke={INK} strokeWidth={1.4} />
        <Bottle x={24} y={78} s={1} />
        <rect
          x={59}
          y={69}
          width={14}
          height={30}
          rx={4}
          fill="#fff"
          stroke={INK}
          strokeWidth={1.3}
        />
        <rect
          x={62.5}
          y={63}
          width={7}
          height={7}
          rx={1.5}
          fill="#fff"
          stroke={INK}
          strokeWidth={1.3}
        />
        <Floor y={112} />
      </>
    ),
  },
  {
    id: "in-hand",
    family: "product",
    name: () => t("Bottle in hand, label out", "Bouteille en main, étiquette visible"),
    tip: () =>
      t(
        "Hold still for two seconds, fingers off the label.",
        "Tenir deux secondes, doigts hors de l'étiquette.",
      ),
    draw: () => (
      <>
        <Bottle x={45} y={62} s={1.7} />
        <Hand x={43} y={104} s={1.3} />
      </>
    ),
  },
  {
    id: "flatlay",
    family: "product",
    name: () => t("Flat lay, all products", "À plat, tous les produits"),
    tip: () =>
      t(
        "Straight down, every label up, nothing touching the edges.",
        "Vue du dessus, toutes les étiquettes visibles, rien au bord.",
      ),
    draw: () => (
      <>
        {[0, 1, 2].map((r) =>
          [0, 1, 2].map((c) => (
            <rect
              key={`${r}-${c}`}
              x={14 + c * 22}
              y={36 + r * 32}
              width={16}
              height={26}
              rx={4}
              className={(r + c) % 2 ? "shot-accent" : undefined}
              fill="#fff"
              stroke={INK}
              strokeWidth={1.2}
            />
          )),
        )}
        <Label x={45} y={146}>
          TOP
        </Label>
      </>
    ),
  },
  {
    id: "lineup",
    family: "product",
    name: () => t("Line-up, slow slide", "Alignement, glissé lent"),
    tip: () =>
      t(
        "All the bottles in a row, slide along them at label height.",
        "Toutes les bouteilles alignées, glisser à hauteur d'étiquette.",
      ),
    draw: () => (
      <>
        <Floor y={104} />
        {[14, 30, 46, 62, 78].map((x, i) => (
          <Bottle key={x} x={x} y={84} s={0.62} tilt={i % 2 ? 0 : 0} />
        ))}
        <Arrow from={[16, 126]} to={[74, 126]} />
      </>
    ),
  },
  {
    id: "end-card",
    family: "product",
    name: () => t("End card: pack and price", "Carton final : pack et prix"),
    tip: () =>
      t(
        "Pack centred, room above for the price and below for the link.",
        "Pack au centre, place au-dessus pour le prix, en dessous pour le lien.",
      ),
    draw: () => (
      <>
        <Label x={45} y={36}>
          79 DT
        </Label>
        <Pack x={40} y={72} s={1.3} />
        <rect x={22} y={124} width={46} height={14} rx={7} fill={INK} />
      </>
    ),
  },
  // Movement & cinematic
  {
    id: "push-in",
    family: "move",
    name: () => t("Push in", "Travelling avant"),
    tip: () =>
      t(
        "Slow move towards the subject to build the moment.",
        "Avancer lentement vers le sujet pour monter le moment.",
      ),
    draw: () => (
      <>
        <Person x={45} y={70} s={1.1} />
        <Arrow from={[10, 20]} to={[24, 34]} />
        <Arrow from={[80, 20]} to={[66, 34]} />
        <Arrow from={[10, 140]} to={[24, 126]} />
        <Arrow from={[80, 140]} to={[66, 126]} />
      </>
    ),
  },
  {
    id: "pull-out",
    family: "move",
    name: () => t("Pull out: the reveal", "Travelling arrière : la révélation"),
    tip: () =>
      t(
        "Start tight on a detail, end on the whole mess or the clean room.",
        "Commencer serré sur un détail, finir sur toute la pièce.",
      ),
    draw: () => (
      <>
        <Person x={45} y={70} s={0.8} />
        <Arrow from={[24, 34]} to={[10, 20]} />
        <Arrow from={[66, 34]} to={[80, 20]} />
        <Arrow from={[24, 126]} to={[10, 140]} />
        <Arrow from={[66, 126]} to={[80, 140]} />
      </>
    ),
  },
  {
    id: "pan",
    family: "move",
    name: () => t("Pan or whip pan", "Panoramique ou filé"),
    tip: () =>
      t(
        "A fast whip is a free transition between two rooms.",
        "Un filé rapide fait une transition gratuite entre deux pièces.",
      ),
    draw: () => (
      <>
        <Arrow from={[14, 80]} to={[76, 80]} />
        <path d="M14 66 h40 M24 94 h46" stroke={INK} strokeWidth={1} opacity={0.4} />
      </>
    ),
  },
  {
    id: "top-down",
    family: "move",
    name: () => t("Top-down", "Plongée totale"),
    tip: () =>
      t(
        "Straight above the action: hands, sink, hob.",
        "À la verticale de l'action : mains, évier, plaques.",
      ),
    draw: () => (
      <>
        <Label x={45} y={18}>
          TOP
        </Label>
        <circle cx={30} cy={56} r={14} fill="none" stroke={INK} strokeWidth={1.4} />
        <circle cx={30} cy={56} r={7} fill="none" stroke={INK} strokeWidth={1} />
        <circle cx={60} cy={86} r={14} fill="none" stroke={INK} strokeWidth={1.4} />
        <circle cx={60} cy={86} r={7} fill="none" stroke={INK} strokeWidth={1} />
        <Hand x={40} y={118} s={0.9} />
      </>
    ),
  },
  {
    id: "low-angle",
    family: "move",
    name: () => t("Low angle", "Contre-plongée"),
    tip: () =>
      t(
        "Lens near the floor looking up: the hero moment.",
        "Objectif près du sol vers le haut : le moment héros.",
      ),
    draw: () => (
      <>
        <path d="M30 150 L38 70 M60 150 L52 70" stroke={INK} strokeWidth={1.4} />
        <Person x={45} y={44} s={0.85} />
        <Floor y={150} />
      </>
    ),
  },
  {
    id: "follow",
    family: "move",
    name: () => t("Follow from behind", "Suivi de dos"),
    tip: () =>
      t(
        "Behind the talent into the next room, then turn.",
        "Derrière le talent vers la pièce suivante, puis on tourne.",
      ),
    draw: () => (
      <>
        <Person x={45} y={64} s={1.2} back />
        <Arrow from={[45, 150]} to={[45, 124]} />
      </>
    ),
  },
  {
    id: "timelapse",
    family: "move",
    name: () => t("Timelapse", "Timelapse"),
    tip: () =>
      t(
        "Phone on a stand, untouched for two minutes or more.",
        "Téléphone sur un support, sans y toucher deux minutes ou plus.",
      ),
    draw: () => (
      <>
        <circle cx={45} cy={80} r={28} fill="none" stroke={INK} strokeWidth={1.6} />
        <path d="M45 80 V60 M45 80 L60 88" stroke={INK} strokeWidth={1.8} strokeLinecap="round" />
      </>
    ),
  },
  // Podcast
  {
    id: "pod-single",
    family: "podcast",
    name: () => t("Podcast, one voice", "Podcast, une voix"),
    tip: () =>
      t(
        "Mic in frame below the chin, dark warm background.",
        "Micro dans le cadre sous le menton, fond sombre et chaud.",
      ),
    draw: () => (
      <>
        <Person x={40} y={58} s={1.5} look="right" />
        <path d="M72 120 L66 96" stroke={INK} strokeWidth={2} />
        <rect x={60} y={80} width={11} height={18} rx={5.5} fill={INK} />
      </>
    ),
  },
  {
    id: "pod-two",
    family: "podcast",
    name: () => t("Podcast, two at the table", "Podcast, deux à table"),
    tip: () =>
      t(
        "Wide on both, then a single on whoever speaks.",
        "Large sur les deux, puis un plan seul sur qui parle.",
      ),
    draw: () => (
      <>
        <Person x={24} y={66} s={0.9} look="right" />
        <Person x={66} y={66} s={0.9} look="left" />
        <Floor y={112} />
        <rect x={34} y={92} width={6} height={12} rx={3} fill={INK} />
        <rect x={50} y={92} width={6} height={12} rx={3} fill={INK} />
      </>
    ),
  },
];

const BY_ID = new Map(SHOTS.map((s) => [s.id, s]));

export function shotById(id: string): Shot | undefined {
  return BY_ID.get(id);
}

/** One drawn frame. */
export function ShotDrawing({ id, size = 64 }: { id: string; size?: number }) {
  const shot = BY_ID.get(id);
  const title = useId();
  const clip = useId();
  if (!shot) return null;
  return (
    <svg
      className="shot-drawing"
      viewBox="0 0 90 160"
      width={size}
      height={(size * 160) / 90}
      role="img"
      aria-labelledby={title}
    >
      <title id={title}>{shot.name()}</title>
      <clipPath id={clip}>
        <rect x={1} y={1} width={88} height={158} rx={9} />
      </clipPath>
      <rect x={1} y={1} width={88} height={158} rx={9} fill="#fff" />
      <g clipPath={`url(#${clip})`}>{shot.draw()}</g>
      <rect
        x={1}
        y={1}
        width={88}
        height={158}
        rx={9}
        fill="none"
        stroke="currentColor"
        strokeWidth={1.2}
      />
    </svg>
  );
}

/** The picked shots of a line, small, in order. */
export function ShotStrip({ ids, size = 40 }: { ids: readonly string[]; size?: number }) {
  const known = ids.filter((id) => BY_ID.has(id));
  if (known.length === 0) return null;
  return (
    <span className="shot-strip">
      {known.map((id) => (
        <span key={id} className="shot-strip-item">
          <ShotDrawing id={id} size={size} />
          <span className="shot-strip-name">{BY_ID.get(id)!.name()}</span>
        </span>
      ))}
    </span>
  );
}

/** Up to six shots a line, the order they were tapped in. */
export function toggleShot(picked: readonly string[], id: string): string[] {
  if (picked.includes(id)) return picked.filter((x) => x !== id);
  return picked.length >= 6 ? [...picked] : [...picked, id];
}
