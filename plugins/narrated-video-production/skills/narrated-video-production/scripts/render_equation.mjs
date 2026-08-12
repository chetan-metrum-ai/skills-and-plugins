#!/usr/bin/env node
/**
 * Render exact LaTeX math to SVG / PNG / JPEG via MathJax (not generative image models).
 *
 * Usage:
 *   node render_equation.mjs --tex 'E = mc^2' --out ./eq-01.png
 *   printf '%s' 'y'' = f(t,y)' | node render_equation.mjs --stdin --out ./eq.png
 *   npx --yes --prefix "$(dirname "$0")" node "$(dirname "$0")/render_equation.mjs" --help
 */

import { createRequire } from "node:module";
import { promises as fs } from "node:fs";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);

const DEFAULT_FG = "#FFFFFF";
const DEFAULT_BG = "#000000";

function usage(exitCode = 0) {
  const text = `Render exact LaTeX equations with MathJax (SVG → PNG/JPEG).

Usage:
  node render_equation.mjs --tex 'E = mc^2' --out ./equation.png
  printf '%s' "\\\\frac{a}{b}" | node render_equation.mjs --stdin --out ./eq.svg

Options:
  --tex <latex>         LaTeX math (without surrounding $...$ / $$...$$)
  --tex-file <path>     Read LaTeX from a UTF-8 file
  --stdin               Read LaTeX from stdin
  --out <path>          Output path (.svg, .png, .jpg/.jpeg). Required.
  --format <fmt>        svg | png | jpeg (default: from --out extension, else png)
  --display             Display mode (default). Use --inline for inline math.
  --inline              Inline math mode
  --fg <css-color>      Foreground / glyph color (default: ${DEFAULT_FG})
  --bg <css-color>      Background color (default: ${DEFAULT_BG}; use 'transparent' for PNG)
  --scale <n>           MathJax scale multiplier (default: 1)
  --padding <px>        Padding around glyphs in CSS px before raster scale (default: 16)
  --width <px>          Target raster width (keeps aspect ratio; PNG/JPEG only)
  --density <n>         Raster density / zoom (default: 2)
  --quality <1-100>     JPEG quality (default: 92)
  --install-deps        Run npm install in this scripts directory, then exit
  --help                Show this help

Never use generative image models (Banano/Nabapro) for equations — glyphs must be exact.
`;
  process.stdout.write(text);
  process.exit(exitCode);
}

function parseArgs(argv) {
  const args = {
    tex: null,
    texFile: null,
    stdin: false,
    out: null,
    format: null,
    display: true,
    fg: DEFAULT_FG,
    bg: DEFAULT_BG,
    scale: 1,
    padding: 16,
    width: null,
    density: 2,
    quality: 92,
    installDeps: false,
  };

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    const next = () => {
      i += 1;
      if (i >= argv.length) {
        throw new Error(`Missing value for ${arg}`);
      }
      return argv[i];
    };
    switch (arg) {
      case "--help":
      case "-h":
        usage(0);
        break;
      case "--tex":
        args.tex = next();
        break;
      case "--tex-file":
        args.texFile = next();
        break;
      case "--stdin":
        args.stdin = true;
        break;
      case "--out":
        args.out = next();
        break;
      case "--format":
        args.format = next().toLowerCase();
        break;
      case "--display":
        args.display = true;
        break;
      case "--inline":
        args.display = false;
        break;
      case "--fg":
        args.fg = next();
        break;
      case "--bg":
        args.bg = next();
        break;
      case "--scale":
        args.scale = Number(next());
        break;
      case "--padding":
        args.padding = Number(next());
        break;
      case "--width":
        args.width = Number(next());
        break;
      case "--density":
        args.density = Number(next());
        break;
      case "--quality":
        args.quality = Number(next());
        break;
      case "--install-deps":
        args.installDeps = true;
        break;
      default:
        throw new Error(`Unknown argument: ${arg}`);
    }
  }
  return args;
}

function normalizeLatex(raw) {
  let tex = String(raw ?? "").trim();
  if (!tex) {
    throw new Error("Empty LaTeX input");
  }
  // Strip common markdown / TeX delimiters if the caller included them.
  const pairs = [
    [/^\$\$([\s\S]*)\$\$$/, "$1"],
    [/^\\\[([\s\S]*)\\\]$/, "$1"],
    [/^\\\(([\s\S]*)\\\)$/, "$1"],
    [/^\$([\s\S]*)\$$/, "$1"],
  ];
  for (const [re, repl] of pairs) {
    if (re.test(tex)) {
      tex = tex.replace(re, repl).trim();
      break;
    }
  }
  return tex;
}

async function readStdin() {
  const chunks = [];
  for await (const chunk of process.stdin) {
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString("utf8");
}

async function ensureDeps() {
  const marker = path.join(__dirname, "node_modules", "mathjax-full");
  try {
    await fs.access(marker);
    return;
  } catch {
    // continue
  }
  const { spawnSync } = await import("node:child_process");
  process.stderr.write("Installing equation-render dependencies (mathjax-full, sharp)…\n");
  const result = spawnSync("npm", ["install", "--omit=dev", "--no-fund", "--no-audit"], {
    cwd: __dirname,
    stdio: "inherit",
    env: process.env,
  });
  if (result.status !== 0) {
    throw new Error("npm install failed in scripts/; run: npm install --prefix scripts");
  }
}

function resolveFormat(outPath, format) {
  if (format) {
    if (!["svg", "png", "jpeg", "jpg"].includes(format)) {
      throw new Error(`Unsupported format: ${format}`);
    }
    return format === "jpg" ? "jpeg" : format;
  }
  const ext = path.extname(outPath).toLowerCase();
  if (ext === ".svg") return "svg";
  if (ext === ".png") return "png";
  if (ext === ".jpg" || ext === ".jpeg") return "jpeg";
  return "png";
}

async function loadMathJax() {
  // mathjax-full is CommonJS; import via createRequire for Node ESM.
  const { mathjax } = require("mathjax-full/js/mathjax.js");
  const { TeX } = require("mathjax-full/js/input/tex.js");
  const { SVG } = require("mathjax-full/js/output/svg.js");
  const { liteAdaptor } = require("mathjax-full/js/adaptors/liteAdaptor.js");
  const { RegisterHTMLHandler } = require("mathjax-full/js/handlers/html.js");
  const { AllPackages } = require("mathjax-full/js/input/tex/AllPackages.js");

  const adaptor = liteAdaptor();
  RegisterHTMLHandler(adaptor);
  const tex = new TeX({
    packages: AllPackages,
    inlineMath: [
      ["$", "$"],
      ["\\(", "\\)"],
    ],
    displayMath: [
      ["$$", "$$"],
      ["\\[", "\\]"],
    ],
  });
  const svg = new SVG({
    fontCache: "none",
    scale: 1,
  });
  const html = mathjax.document("", { InputJax: tex, OutputJax: svg });
  return { adaptor, html, svg };
}

function colorizeSvg(svgText, fg, bg, padding) {
  let out = svgText;
  // MathJax uses currentColor for glyphs when configured; force fill/stroke.
  out = out.replace(/<svg(\s[^>]*)?>/i, (match) => {
    if (/style=/i.test(match)) {
      return match.replace(/style="([^"]*)"/i, (_m, style) => {
        const cleaned = String(style)
          .replace(/color\s*:\s*[^;]+;?/gi, "")
          .trim();
        const next = `${cleaned}${cleaned && !cleaned.endsWith(";") ? ";" : ""}color: ${fg};`;
        return `style="${next}"`;
      });
    }
    return match.replace("<svg", `<svg style="color: ${fg};"`);
  });

  // Ensure viewBox-based sizing remains; wrap with background rect when opaque.
  if (bg && bg.toLowerCase() !== "transparent") {
    out = out.replace(
      /(<svg\b[^>]*>)/i,
      `$1<rect data-eq-bg="1" x="-100%" y="-100%" width="300%" height="300%" fill="${bg}"/>`,
    );
  }

  // Expand padding by adjusting the root svg style / viewBox when present.
  const viewBoxMatch = out.match(/viewBox="([^"]+)"/i);
  if (viewBoxMatch && Number.isFinite(padding) && padding > 0) {
    const parts = viewBoxMatch[1].trim().split(/\s+/).map(Number);
    if (parts.length === 4 && parts.every((n) => Number.isFinite(n))) {
      const [vx, vy, vw, vh] = parts;
      // MathJax viewBox units are not CSS px; approximate padding via ex-scale later.
      // Keep original viewBox; padding applied at raster stage.
      void vx;
      void vy;
      void vw;
      void vh;
    }
  }

  return out;
}

async function renderSvg(tex, { display, scale }) {
  const { adaptor, html, svg } = await loadMathJax();
  svg.options.scale = scale;
  const node = html.convert(tex, {
    display,
    em: 16,
    ex: 8,
    containerWidth: 1280,
  });
  let svgText = adaptor.outerHTML(node);
  // Prefer the inner <svg> only.
  const svgMatch = svgText.match(/<svg[\s\S]*<\/svg>/i);
  if (svgMatch) {
    svgText = svgMatch[0];
  }
  if (!svgText.includes("<svg")) {
    throw new Error("MathJax did not produce SVG output");
  }
  return svgText;
}

async function rasterize(svgText, { format, outPath, bg, padding, width, density, quality }) {
  const sharp = require("sharp");
  const pad = Math.max(0, Math.round(padding));
  const zoom = Math.max(0.5, density);

  let pipeline = sharp(Buffer.from(svgText), {
    density: Math.round(72 * zoom),
  });

  if (pad > 0) {
    const extendBg = !bg || bg.toLowerCase() === "transparent" ? { r: 0, g: 0, b: 0, alpha: 0 } : bg;
    pipeline = pipeline.extend({
      top: pad,
      bottom: pad,
      left: pad,
      right: pad,
      background: extendBg,
    });
  }

  if (width && width > 0) {
    pipeline = pipeline.resize({ width: Math.round(width), fit: "inside", withoutEnlargement: false });
  }

  if (format === "png") {
    await pipeline.png().toFile(outPath);
    return;
  }
  if (format === "jpeg") {
    const jpegBg = !bg || bg.toLowerCase() === "transparent" ? DEFAULT_BG : bg;
    await pipeline
      .flatten({ background: jpegBg })
      .jpeg({ quality, mozjpeg: true })
      .toFile(outPath);
    return;
  }
  throw new Error(`Raster format not supported: ${format}`);
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.installDeps) {
    await ensureDeps();
    process.stdout.write("Dependencies installed.\n");
    return;
  }
  if (!args.out) {
    usage(1);
  }

  let raw;
  if (args.stdin) {
    raw = await readStdin();
  } else if (args.texFile) {
    raw = await fs.readFile(args.texFile, "utf8");
  } else if (args.tex != null) {
    raw = args.tex;
  } else {
    usage(1);
  }

  const tex = normalizeLatex(raw);
  await ensureDeps();

  const format = resolveFormat(args.out, args.format);
  const outPath = path.resolve(args.out);
  await fs.mkdir(path.dirname(outPath), { recursive: true });

  let svgText = await renderSvg(tex, { display: args.display, scale: args.scale });
  svgText = colorizeSvg(svgText, args.fg, args.bg, args.padding);

  if (format === "svg") {
    await fs.writeFile(outPath, svgText, "utf8");
  } else {
    // Also keep a sibling .svg for provenance / crisp re-raster later.
    const svgSibling = outPath.replace(/\.(png|jpe?g)$/i, ".svg");
    if (svgSibling !== outPath) {
      await fs.writeFile(svgSibling, svgText, "utf8");
    }
    await rasterize(svgText, {
      format,
      outPath,
      bg: args.bg,
      padding: args.padding,
      width: args.width,
      density: args.density,
      quality: args.quality,
    });
  }

  process.stdout.write(`${outPath}\n`);
}

main().catch((err) => {
  process.stderr.write(`error: ${err?.stack || err}\n`);
  process.exit(1);
});
