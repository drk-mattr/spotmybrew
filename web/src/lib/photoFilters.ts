// Filtros y ajustes de foto (contrato v7 §1). Todo es una matriz de color 3×4 (RGB + desplazamiento),
// así se ve igual en todos los navegadores (sin depender de `ctx.filter`, que Safari no tiene) y
// lo que ves en la vista previa es exactamente lo que se sube.
//
// Los filtros son DATOS: una lista de operaciones. Para agregar o afinar uno solo se toca FILTERS.

// Matriz 3×4: [r0 r1 r2 r3, g0 g1 g2 g3, b0 b1 b2 b3]; columna 3 = desplazamiento (0..1).
export type Matrix = number[];

export type Op =
  | ["brightness", number] // −1..1, suma luz
  | ["contrast", number] // −1..1
  | ["saturation", number] // 0 = B/N, 1 = igual, >1 más color
  | ["warmth", number] // −1 (frío/azul) .. 1 (cálido/naranja)
  | ["sepia", number] // 0..1
  | ["fade", number] // 0..1, levanta sombras (negros lavados)
  | ["tint", [number, number, number]]; // desplazamiento por canal (−1..1)

export type PhotoFilter = { id: string; name: string; ops: Op[] };

// Nombre igual en todos los idiomas.
export const FILTERS: PhotoFilter[] = [
  { id: "original", name: "Original", ops: [] },
  { id: "espresso", name: "Espresso", ops: [["warmth", 0.35], ["contrast", 0.28], ["saturation", 1.12], ["brightness", -0.02]] },
  { id: "latte", name: "Latte", ops: [["saturation", 0.78], ["warmth", 0.18], ["contrast", -0.12], ["fade", 0.08], ["brightness", 0.05]] },
  { id: "cold-brew", name: "Cold Brew", ops: [["warmth", -0.45], ["saturation", 0.9], ["contrast", 0.1], ["tint", [-0.02, 0, 0.03]]] },
  { id: "lager", name: "Lager", ops: [["warmth", 0.3], ["saturation", 1.22], ["brightness", 0.08], ["tint", [0.04, 0.02, -0.04]]] },
  { id: "stout", name: "Stout", ops: [["saturation", 0], ["contrast", 0.38], ["brightness", -0.02]] },
  { id: "hazy", name: "Hazy", ops: [["fade", 0.2], ["saturation", 0.82], ["contrast", -0.1], ["warmth", 0.06]] },
  { id: "roast", name: "Roast", ops: [["sepia", 0.9], ["contrast", 0.18], ["brightness", -0.05]] },
];

// Ajustes: sliders de −100 a 100 (0 = sin cambio).
export type Adjustments = { brightness: number; contrast: number; warmth: number; saturation: number };
export const ADJUSTMENTS: (keyof Adjustments)[] = ["brightness", "contrast", "warmth", "saturation"];
export const NO_ADJUSTMENTS: Adjustments = { brightness: 0, contrast: 0, warmth: 0, saturation: 0 };

export type PhotoEdit = { filter: string; adjust: Adjustments };
export const NO_EDIT: PhotoEdit = { filter: "original", adjust: NO_ADJUSTMENTS };

export const isEdited = (e: PhotoEdit) => e.filter !== "original" || ADJUSTMENTS.some((k) => e.adjust[k] !== 0);

const IDENTITY: Matrix = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0];
const LUMA = [0.2126, 0.7152, 0.0722];

function opMatrix([kind, v]: Op): Matrix {
  switch (kind) {
    case "brightness":
      return [1, 0, 0, v * 0.3, 0, 1, 0, v * 0.3, 0, 0, 1, v * 0.3];
    case "contrast": {
      const s = 1 + v;
      const o = 0.5 * (1 - s);
      return [s, 0, 0, o, 0, s, 0, o, 0, 0, s, o];
    }
    case "saturation": {
      const [lr, lg, lb] = LUMA.map((l) => l * (1 - v));
      return [lr + v, lg, lb, 0, lr, lg + v, lb, 0, lr, lg, lb + v, 0];
    }
    case "warmth":
      return [1 + v * 0.12, 0, 0, v * 0.03, 0, 1 + v * 0.02, 0, 0, 0, 0, 1 - v * 0.14, -v * 0.03];
    case "sepia": {
      const s = [0.393, 0.769, 0.189, 0.349, 0.686, 0.168, 0.272, 0.534, 0.131];
      const m: Matrix = [];
      for (let r = 0; r < 3; r++) {
        for (let c = 0; c < 3; c++) m.push(IDENTITY[r * 4 + c] * (1 - v) + s[r * 3 + c] * v);
        m.push(0);
      }
      return m;
    }
    case "fade":
      return [1 - v * 0.9, 0, 0, v * 0.6, 0, 1 - v * 0.9, 0, v * 0.6, 0, 0, 1 - v * 0.9, v * 0.6];
    case "tint": {
      const [r, g, b] = v;
      return [1, 0, 0, r, 0, 1, 0, g, 0, 0, 1, b];
    }
  }
}

// a ∘ b: primero b, luego a.
function compose(a: Matrix, b: Matrix): Matrix {
  const out: Matrix = [];
  for (let r = 0; r < 3; r++) {
    for (let c = 0; c < 4; c++) {
      let v = a[r * 4] * b[c] + a[r * 4 + 1] * b[4 + c] + a[r * 4 + 2] * b[8 + c];
      if (c === 3) v += a[r * 4 + 3];
      out.push(v);
    }
  }
  return out;
}

export function adjustmentOps(a: Adjustments): Op[] {
  return [
    ["brightness", a.brightness / 100 / 2.5],
    ["contrast", a.contrast / 100 / 2],
    ["warmth", a.warmth / 100],
    ["saturation", 1 + a.saturation / 100],
  ];
}

export function editMatrix(edit: PhotoEdit): Matrix {
  const filter = FILTERS.find((f) => f.id === edit.filter) ?? FILTERS[0];
  return [...filter.ops, ...adjustmentOps(edit.adjust)].reduce((m, op) => compose(opMatrix(op), m), IDENTITY);
}

// Aplica la matriz a los píxeles del canvas (en su lugar).
export function applyMatrix(ctx: CanvasRenderingContext2D, m: Matrix, w: number, h: number) {
  if (m.every((v, i) => Math.abs(v - IDENTITY[i]) < 1e-6)) return;
  const img = ctx.getImageData(0, 0, w, h);
  const d = img.data;
  const [a0, a1, a2, a3, b0, b1, b2, b3, c0, c1, c2, c3] = m;
  const o0 = a3 * 255, o1 = b3 * 255, o2 = c3 * 255;
  for (let i = 0; i < d.length; i += 4) {
    const r = d[i], g = d[i + 1], b = d[i + 2];
    d[i] = a0 * r + a1 * g + a2 * b + o0; // Uint8ClampedArray: recorta y redondea solo
    d[i + 1] = b0 * r + b1 * g + b2 * b + o1;
    d[i + 2] = c0 * r + c1 * g + c2 * b + o2;
  }
  ctx.putImageData(img, 0, 0);
}

// La foto decodificada (ya orientada y reducida a `maxPx` por lado) en un canvas.
// null si el navegador no la puede abrir (p. ej. HEIC en Chrome): entonces se sube tal cual, sin filtros.
export type PhotoSource = HTMLCanvasElement;

async function decode(file: Blob): Promise<{ img: CanvasImageSource; w: number; h: number; done: () => void } | null> {
  try {
    const b = await createImageBitmap(file, { imageOrientation: "from-image" });
    return { img: b, w: b.width, h: b.height, done: () => b.close() };
  } catch {
    // Safari abre HEIC con <img> aunque createImageBitmap falle.
    const url = URL.createObjectURL(file);
    try {
      const el = new Image();
      el.src = url;
      await el.decode();
      return { img: el, w: el.naturalWidth, h: el.naturalHeight, done: () => URL.revokeObjectURL(url) };
    } catch {
      URL.revokeObjectURL(url);
      return null;
    }
  }
}

export async function loadPhoto(file: Blob, maxPx: number): Promise<PhotoSource | null> {
  const d = await decode(file);
  if (!d || !d.w || !d.h) return null;
  const scale = Math.min(1, maxPx / Math.max(d.w, d.h));
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(d.w * scale);
  canvas.height = Math.round(d.h * scale);
  const ctx = canvas.getContext("2d");
  if (!ctx) return null;
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(d.img, 0, 0, canvas.width, canvas.height);
  d.done();
  return canvas;
}

// Dibuja la foto con el filtro en `canvas` a lo más `maxPx` por lado.
export function renderPhoto(canvas: HTMLCanvasElement, source: PhotoSource, edit: PhotoEdit, maxPx = Infinity) {
  const scale = Math.min(1, maxPx / Math.max(source.width, source.height));
  const w = Math.max(1, Math.round(source.width * scale));
  const h = Math.max(1, Math.round(source.height * scale));
  if (canvas.width !== w) canvas.width = w;
  if (canvas.height !== h) canvas.height = h;
  const ctx = canvas.getContext("2d", { willReadFrequently: true })!;
  ctx.drawImage(source, 0, 0, w, h);
  applyMatrix(ctx, editMatrix(edit), w, h);
}

// Miniatura cuadrada (recorte al centro) para la tira de filtros.
export function renderThumb(canvas: HTMLCanvasElement, source: PhotoSource, edit: PhotoEdit, px: number) {
  canvas.width = px;
  canvas.height = px;
  const side = Math.min(source.width, source.height);
  const ctx = canvas.getContext("2d", { willReadFrequently: true })!;
  ctx.drawImage(source, (source.width - side) / 2, (source.height - side) / 2, side, side, 0, 0, px, px);
  applyMatrix(ctx, editMatrix(edit), px, px);
}

// El archivo que se sube: JPEG con el filtro y los ajustes ya aplicados.
export async function exportPhoto(source: PhotoSource, edit: PhotoEdit, name = "foto.jpg", quality = 0.86): Promise<File | null> {
  const canvas = document.createElement("canvas");
  renderPhoto(canvas, source, edit);
  const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, "image/jpeg", quality));
  if (!blob) return null;
  return new File([blob], name.replace(/\.[^.]+$/, "") + ".jpg", { type: "image/jpeg" });
}
