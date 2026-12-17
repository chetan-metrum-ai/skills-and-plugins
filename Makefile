# Copyright (c) 2026 Metrum AI.
.PHONY: all dist

all: dist

dist:
	@command -v zip >/dev/null 2>&1 || { echo "zip is required to build plugin archives" >&2; exit 127; }
	@mkdir -p dist
	@for plugin_dir in plugins/*; do \
		test -d "$$plugin_dir" || continue; \
		test -f "$$plugin_dir/.codex-plugin/plugin.json" || { echo "Missing Codex manifest in $$plugin_dir" >&2; exit 1; }; \
		test -f "$$plugin_dir/.claude-plugin/plugin.json" || { echo "Missing Claude manifest in $$plugin_dir" >&2; exit 1; }; \
		plugin_name="$${plugin_dir##*/}"; \
		rm -f "dist/$$plugin_name.zip"; \
		(cd plugins && zip -Xqr "../dist/$$plugin_name.zip" "$$plugin_name" \
			-x "*/node_modules/*" \
			-x "*node_modules*" \
			-x "*/.DS_Store" \
			-x "*/__pycache__/*" \
			-x "*.pyc"); \
		echo "Packaged dist/$$plugin_name.zip"; \
	done
