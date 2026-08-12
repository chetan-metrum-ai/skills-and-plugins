# Exact equation rendering

Narrated video production requires **exact** mathematical typography. Do not
approximate equations with Banano/Nabapro or any generative image model.

## Tool

Bundled CLI:

`scripts/render_equation.mjs`

It uses **MathJax** (`mathjax-full`) to typeset TeX → SVG, then **Sharp** to
rasterize SVG → PNG/JPEG. Dependencies install automatically on first run (or
via `--install-deps`).

## Commands

```bash
SCRIPTS="plugins/narrated-video-production/skills/narrated-video-production/scripts"

# First-time / refresh deps
node "$SCRIPTS/render_equation.mjs" --install-deps

# Display equation on Metrum dark background (default)
node "$SCRIPTS/render_equation.mjs" \
  --tex 'E = mc^2' \
  --out ./video-assets/eq-energy.png \
  --fg '#FFFFFF' --bg '#000000' --density 3

# Complex display math → JPEG
node "$SCRIPTS/render_equation.mjs" \
  --tex '\int_{0}^{\infty} e^{-x^{2}}\,dx = \frac{\sqrt{\pi}}{2}' \
  --out ./video-assets/eq-gaussian.jpg

# Inline fragment, transparent PNG for overlay on a dark slide
node "$SCRIPTS/render_equation.mjs" \
  --inline --tex '\nabla \cdot \mathbf{E} = \rho/\epsilon_0' \
  --bg transparent \
  --out ./video-assets/eq-gauss-law.png

# Apostrophes / shell-hostile TeX: use stdin or --tex-file
printf '%s' "y' = f(t,y)" | node "$SCRIPTS/render_equation.mjs" --stdin --out ./eq.png
```

Useful flags: `--width`, `--padding`, `--scale`, `--quality`, `--format svg|png|jpeg`.

Raster outputs also write a sibling `.svg` for provenance and crisp re-exports.

## Production rules

1. Keep the canonical LaTeX string in the production manifest next to the scene ID.
2. Render one asset per equation (or per aligned multi-line block). Prefer PNG for
   overlays; JPEG is fine for full-bleed equation cards on opaque backgrounds.
3. Default colors for Metrum scenes: foreground `#FFFFFF`, background `#000000`.
   Use `--bg transparent` only when compositing onto an existing dark frame.
4. Size for legibility on the target resolution (often `--density 2` or `3`, and
   optionally `--width` for a maximum on-screen width).
5. Never hand-draw operators, never ask an image model to “make this formula look
   nice,” and never OCR-fix generated glyphs.
6. If MathJax rejects the TeX, fix the LaTeX and re-render — do not fall back to
   Nabapro.
