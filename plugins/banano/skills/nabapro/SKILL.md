---
name: nabapro
description: Use this skill when the user needs to generate, edit, or iterate on images with Google's Gemini image-generation API (Nano Banana Pro). Trigger on requests for product visuals, brand/campaign imagery, text-in-image rendering, reference-based editing, style transfer, video-to-image, multi-turn refinement, or any Gemini image workflow. Applies Metrum AI branding by default unless the user provides another brand.
---

# Nabapro

Use `gemini-3-pro-image` (Nano Banana Pro) as the default model. This skill bundles a CLI that wraps the Gemini Interactions API. Use `--dry-run` to inspect the request JSON before any API call.

## Credential handling

Resolve `GEMINI_API_KEY` in this order before any non-dry-run API call:

1. Process environment: `GEMINI_API_KEY`, then fallbacks `GOOGLE_API_KEY` / `GOOGLE_GENAI_API_KEY`.
2. Project `env.json` (path override via `ENV_JSON`, else walk up from the working directory):
   - flat keys such as `"GEMINI_API_KEY": "..."`, or
   - nested under `"environment"`, `"env"`, `"secrets"`, or `"keys"`.

The CLI (`scripts/nabapro.py`) loads these automatically. If you resolve credentials yourself, never print them.

If `env.json` exists and is not covered by `.gitignore` (or is tracked), warn the user and ask them to add `env.json` to `.gitignore` before continuing with secrets. Never embed, persist, log, or request the key in chat or in generated files. If no key is available after the lookup, ask the user to set one and do not make the API call.

## Brand

By default nabapro adds a detailed Metrum AI brand style prompt and the Metrum logo as a **style** reference to every generation. This gives images the correct look — dark backgrounds, red-to-blue gradient accents, Geist/Geist Mono typography, thin technical rules, subtle grid cues.

The logo is not rendered into the image by default, because the model redraws logos and text imperfectly. Overlay the real logo file and any exact text after generation (HTML/SVG or an image editor). If an in-image logo is really wanted, pass `--object-image assets/metrum-logo-white.png`.

Read [`references/metrum-ai-brand.md`](references/metrum-ai-brand.md) for the full brand guide. The bundled logo is at `assets/metrum-logo-white.png`.

Control with `--brand`:

| Value | Behavior |
| --- | --- |
| `metrum` (default) | Brand style prompt + logo as style reference (prompt only on models without style references) |
| `none` / `off` | No brand — fully custom |
| `/path/to/logo.png` | Uses that image as a style reference |
| `--no-brand-style` | Suppresses all brand injection even when `--brand` is set |

When the user requests a different brand or no brand, respect their choice. Pass `--brand none` and describe the desired brand in the prompt.

## Workflow

1. **Clarify requirements** — Final use, aspect ratio, exact text, brand constraints, whether edits must preserve identity/layout. Default to Metrum if brand is not mentioned.
2. **Research (if needed)** — For factual/current visuals enable Google Search grounding with `--google-search --search-types web_search,image_search` and model preset `flash`.
3. **Draft the prompt** — Highly specific: subject, scene, camera/design language, materials, lighting, exact text (in quotes), constraints, negative instructions. For Metrum branding, reference the brand guide; for custom work, describe the aesthetic explicitly. The model needs explicit visual direction even with a style reference.
4. **Run with `--dry-run` first** — Inspect request JSON before any paid API call.
5. **Run with `nabapro.py`** — Use `--previous-interaction-id` for follow-ups. Save all returned images, thought/citation/search artifacts. Return file paths and the interaction ID. The CLI exits non-zero when the response holds no image, and retries HTTP 429/5xx up to three times.
6. **Never print** API keys (`GEMINI_API_KEY` or values loaded from `env.json`).

## Quick Start

```bash
uv run plugins/banano/skills/nabapro/scripts/nabapro.py --help

# Default: Metrum-branded image
uv run plugins/banano/skills/nabapro/scripts/nabapro.py \
  --prompt "A hero image for a product launch page with a glowing red-to-blue gradient accent line." \
  --aspect-ratio 16:9 --image-size 4K \
  --output-dir ./nabapro-output --dry-run

# No brand — fully custom look
uv run plugins/banano/skills/nabapro/scripts/nabapro.py \
  --brand none \
  --prompt "A minimalist Apple-style product shot, white background..." \
  --aspect-ratio 16:9 --image-size 4K \
  --output-dir ./nabapro-output

# Editing an existing image
uv run plugins/banano/skills/nabapro/scripts/nabapro.py \
  --prompt "Overlay this logo on a tech dashboard background." \
  --image ./existing-design.png \
  --aspect-ratio 4:5 --image-size 2K \
  --output-dir ./nabapro-output
```

Model presets: `pro` (default, `gemini-3-pro-image`), `nb3` (`gemini-nano-banana-3`, newest, up to 8K), `nb2.1`, `flash` (high-throughput, video-to-image), `lite`, `legacy`. Use `--previous-interaction-id` for edits.

## Key constraints

- **Video-to-image** requires `--model-preset flash`. If API rejects with "Audio input modality not enabled", retry with `--strip-video-audio`.
- **Multi-turn** — Keep the returned interaction ID; pass `--previous-interaction-id`.
- **Model IDs**: `gemini-3-pro-image-preview` and `gemini-3.1-flash-image-preview` were **retired June 25, 2026**. Use only current model IDs; see `references/gemini-image-api.md`.
- **Image sizes**: `8K` only on `nb3`; `512` only on `flash`. The CLI rejects unsupported combinations before any API call.
- **Image rights** — Verify rights to uploaded images. Avoid deceptive/infringing transformations.

## Reference

- `scripts/nabapro.py` — Full CLI options via `--help`
- `references/gemini-image-api.md` — Model limits, request/response schemas, and API options
- `references/metrum-ai-brand.md` — Metrum AI brand guide (colors, typography, composition, logo usage, prompting examples)
- `assets/metrum-logo-white.png` — Bundled white logo, sent as a style reference by default
