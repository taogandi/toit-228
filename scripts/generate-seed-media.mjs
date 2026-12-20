// Generates the placeholder photos used by supabase/seed.sql.
// Usage: node scripts/generate-seed-media.mjs
// The output is committed (supabase/seed-media), so this only needs to run
// again if the placeholders change.
import { mkdir } from "node:fs/promises";
import path from "node:path";
import sharp from "sharp";

const outDir = path.resolve(import.meta.dirname, "../supabase/seed-media/listing-media/seed");

// sky, ground, wall, roof, door
const palettes = [
  ["#cfe8f5", "#b7c9a0", "#f4e9d8", "#c2410c", "#7c2d12"],
  ["#fde8c8", "#c9b79a", "#ffffff", "#9a3412", "#1f2937"],
  ["#d7ecd9", "#a8b88f", "#f8e7c9", "#b45309", "#44403c"],
  ["#dbe4f3", "#bdb5a4", "#efe2cf", "#7c2d12", "#0f766e"],
  ["#f6dfd3", "#b9c2a3", "#fff7ed", "#ea580c", "#57534e"],
  ["#e3f0e8", "#c4b998", "#f1ede4", "#a16207", "#7f1d1d"],
];

function svg([sky, ground, wall, roof, door], index) {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="960" viewBox="0 0 1280 960">
  <rect width="1280" height="960" fill="${sky}"/>
  <circle cx="${180 + index * 170}" cy="170" r="70" fill="#ffffff" opacity="0.7"/>
  <rect y="700" width="1280" height="260" fill="${ground}"/>
  <rect x="340" y="420" width="600" height="320" fill="${wall}"/>
  <polygon points="280,430 640,210 1000,430" fill="${roof}"/>
  <rect x="590" y="560" width="100" height="180" fill="${door}"/>
  <rect x="410" y="500" width="120" height="110" fill="${sky}" stroke="${door}" stroke-width="8"/>
  <rect x="750" y="500" width="120" height="110" fill="${sky}" stroke="${door}" stroke-width="8"/>
  <rect x="0" y="860" width="1280" height="100" fill="#111827" opacity="0.75"/>
  <text x="640" y="925" font-family="Arial, Helvetica, sans-serif" font-size="44" font-weight="700" fill="#ffffff" text-anchor="middle">Photo de démonstration ${index + 1}</text>
</svg>`;
}

await mkdir(outDir, { recursive: true });

for (const [index, palette] of palettes.entries()) {
  const source = sharp(Buffer.from(svg(palette, index)));
  const n = index + 1;
  await source.clone().resize(1280, 960).webp({ quality: 72 }).toFile(path.join(outDir, `demo-${n}-display.webp`));
  await source.clone().resize(400, 300).webp({ quality: 70 }).toFile(path.join(outDir, `demo-${n}-thumb.webp`));
}

console.log(`Wrote ${palettes.length * 2} placeholder images to ${outDir}`);
