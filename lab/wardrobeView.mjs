// Fixed-view captures of the fitted hair, garments and shoes, each with the
// same view under `wear=off`. Writes PNG pairs to $REVIEW (default
// /tmp/wardrobe). Needs Chromium; set CHROMIUM_PATH if it is elsewhere.
import { chromium } from "playwright";
import { createServer } from "vite";
import { mkdirSync } from "node:fs";
const out = process.env.REVIEW || "/tmp/wardrobe";
mkdirSync(out, { recursive: true });
const server = await createServer({
  server: { hmr: false, port: 5077, host: "127.0.0.1" },
  logLevel: "error",
});
await server.listen();
const b = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || "/usr/bin/chromium",
  args: [
    "--enable-unsafe-swiftshader",
    "--disable-dev-shm-usage",
    "--no-sandbox",
  ],
});
const views = [
  ["outfits", "lab=wardrobe&set=outfits", 1600, 640],
  ["stride", "lab=wardrobe&set=outfits&stride=1&yaw=50", 1600, 640],
  ["back", "lab=wardrobe&set=outfits&shot=back", 1600, 640],
  ["feet", "lab=wardrobe&set=outfits&shot=feet&yaw=35", 1800, 360],
  ["hair", "lab=wardrobe&set=hair&shot=head&yaw=25", 1800, 380],
  ["hair-back", "lab=wardrobe&set=hair&shot=head&yaw=150", 1800, 380],
  ["pieces", "lab=wardrobe&set=pieces", 1800, 640],
  ["player", "lab=human", 1280, 800],
];
let failed = 0;
try {
  for (const [name, query, width, height] of views)
    for (const mode of ["off", "on"]) {
      const p = await b.newPage({ viewport: { width, height } });
      p.on("pageerror", (e) => {
        failed++;
        console.error(name, mode, e.message);
      });
      await p.goto(
        server.resolvedUrls.local[0] +
          "?" +
          query +
          (mode === "off" ? "&wear=off" : ""),
      );
      if (query.includes("wardrobe"))
        await p.waitForFunction(
          () => document.documentElement.dataset.ready === "1",
          null,
          { timeout: 180000 },
        );
      else await p.waitForTimeout(12000);
      await p.waitForTimeout(600);
      await p.screenshot({ path: `${out}/${name}-${mode}.png` });
      await p.close();
    }
} finally {
  await b.close();
  await server.close();
}
if (failed) process.exit(1);
console.log("wardrobe views written to", out);
