# EPA Office of Water Quarto slides

One Quarto source renders to an EPA-branded deck as **reveal.js** or **PowerPoint**. Per-format
tweaks use [quarto-prism](https://m.canouil.dev/quarto-prism/) attributes (`revealjs:…`, `pptx:…`).

## Use

Start a new deck from this template:

```sh
quarto use template <owner>/quarto_templates
```

Or copy `_extensions/` (and `_quarto.yml`, `AGENTS.md`, `scripts/`) into an existing folder and set:

```yaml
format:
  epa-revealjs: default
  epa-pptx: default
```

Render:

```sh
quarto render deck.qmd --to epa-pptx      # or --to epa-revealjs, or no --to for both
scripts/preview.sh deck.qmd               # both formats + PNG contact sheets for review
```

`template.qmd` shows every component. `examples/comptox-ce/` is a full 25-slide deck ported from
PowerPoint. Its code slides run live [ComptoxR](https://github.com/seanthimons/ComptoxR) calls; the
committed knitr cache (`comptox-ce_cache/`) lets it render without an API key. Rendering it needs R
with ComptoxR and dplyr. [AGENTS.md](AGENTS.md) is the authoring guide: components, prism usage, and
pptx limits.

Requires Quarto >= 1.9.38. `scripts/preview.sh` also needs LibreOffice, Chrome or Chromium,
poppler (`pdftoppm`), and ImageMagick.

Repo hygiene (`.gitattributes`, `.gitignore`, gitleaks, Dependabot, and the commit-lint, gitleaks and
lint-workflows callers) comes from [baseline](https://github.com/seanthimons/baseline) v2.3.0. The
pre-commit secret scan is inactive until you run `pre-commit install` once in each clone.
