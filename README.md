# EPA Office of Water Quarto slides

One Quarto source renders to an EPA-branded deck as **reveal.js** or **PowerPoint**. Per-format
tweaks use [quarto-prism](https://m.canouil.dev/quarto-prism/) attributes (`revealjs:…`, `pptx:…`).

## Use

Start a new deck from a release of this template (drop `@v0.2.0` to take the tip of `main`):

```sh
quarto use template seanthimons/quarto_templates@v0.2.0
```

To add only the formats to an existing project, install the extensions:

```sh
quarto add seanthimons/quarto_templates@v0.2.0
```

Or copy `_extensions/` (and `_quarto.yml`, `AGENTS.md`, `scripts/`) into an existing folder. Either way, set:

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

`template.qmd` shows every component. [AGENTS.md](AGENTS.md) is the authoring guide: components,
prism usage, and pptx limits.

Requires Quarto >= 1.9.38. `scripts/preview.sh` also needs LibreOffice, Chrome or Chromium,
poppler (`pdftoppm`), and ImageMagick.

Repo hygiene (`.gitattributes`, `.gitignore`, gitleaks, Dependabot, and the commit-lint, gitleaks and
lint-workflows callers) comes from [baseline](https://github.com/seanthimons/baseline) v2.3.0. The
pre-commit secret scan is inactive until you run `pre-commit install` once in each clone.

## Checks and releases

The **Render check** workflow renders `template.qmd` to `epa-revealjs`, `epa-pptx` and
`epa-clean-revealjs` on every pull request and push to `main`. It fails on a render error or on
any `[epa]` or `[prism]` warning, and uploads the rendered decks as an artifact.

To release:

1. In a pull request, bump `version:` in `_extensions/epa/_extension.yml` and the `@vX.Y.Z` pins
   in this README, then merge it.
2. Run the **Release** workflow from `main` (Actions tab, or `gh workflow run release.yaml`). It
   defaults to a dry run, which renders and checks the version. Run it again with dry run off
   (`gh workflow run release.yaml -f dry-run=false`) to create tag `vX.Y.Z` and a GitHub release
   with generated notes.

Release tags follow the `epa` extension's version. `epa-clean` ships in the same release but keeps
its own `version:` in `_extensions/epa-clean/_extension.yml`.

`quarto use template` and `quarto add` download the repo archive without signing in, so the
repo must stay public.
