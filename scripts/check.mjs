import { access, readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const problems = [];

function stripJsonc(text) {
  return text
    .replace(/\/\*[\s\S]*?\*\//g, "")
    .replace(/(^|[^:])\/\/.*$/gm, "$1");
}

const site = JSON.parse(await readFile(join(root, "config/site.json"), "utf8"));

// Protected preview is the default. Set preview.protected to false only
// when you intentionally publish the preview without Cloudflare Access,
// and update this assertion in the same change.
if (site?.preview?.protected !== true) {
  problems.push("config/site.json preview.protected must stay true.");
}

const wrangler = JSON.parse(
  stripJsonc(await readFile(join(root, "wrangler.jsonc"), "utf8")),
);

for (const [label, block] of [
  ["top-level", wrangler],
  ["env.preview", wrangler.env?.preview],
  ["env.production", wrangler.env?.production],
]) {
  if (block?.workers_dev !== false) {
    problems.push(`${label} workers_dev must be false.`);
  }
  if (block?.preview_urls !== false) {
    problems.push(`${label} preview_urls must be false.`);
  }
}
if (wrangler.env?.preview?.name !== site.preview.workerName) {
  problems.push("Preview worker name does not match config/site.json.");
}
if (wrangler.env?.production?.name !== site.production.workerName) {
  problems.push("Production worker name does not match config/site.json.");
}
for (const key of ["preview", "production"]) {
  if (wrangler.env?.[key]?.assets?.directory !== "./dist") {
    problems.push(`env.${key}.assets.directory must be ./dist.`);
  }
  if (wrangler.env?.[key]?.assets?.not_found_handling !== "404-page") {
    problems.push(`env.${key} must serve 404.html for missing paths.`);
  }
}

for (const relative of ["dist/index.html", "dist/404.html", "dist/styles.css"]) {
  try {
    const body = await readFile(join(root, relative), "utf8");
    if (body.trim().length === 0) {
      problems.push(`${relative} is empty.`);
    }
  } catch {
    problems.push(`${relative} is missing. The build must write the site to dist/.`);
  }
}

try {
  await access(join(root, "dist/_headers"));
} catch {
  problems.push("dist/_headers is missing.");
}

const indexHtml = await readFile(join(root, "dist/index.html"), "utf8").catch(
  () => "",
);
if (indexHtml && !indexHtml.includes("<main")) {
  problems.push("dist/index.html needs a main element.");
}

if (problems.length > 0) {
  console.error(problems.join("\n"));
  process.exit(1);
}

console.log("Site check passed. Preview protection is on.");
