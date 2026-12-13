# EPA Office of Water Quarto slides

One Quarto source renders to an EPA-branded deck as **reveal.js** or **PowerPoint**, and
`epa-modern` also renders the project's paper as an **HTML page** or a **PDF**. Per-format
tweaks use [quarto-prism](https://m.canouil.dev/quarto-prism/) attributes (`revealjs:…`, `pptx:…`).

Three format families share one markup, so a deck changes look by changing its `format:` lines:

| Formats | Starter | Look |
|---|---|---|
| `epa-revealjs`, `epa-pptx` (+ `epa-clean-revealjs`) | `template.qmd` | the EPA Office of Water master |
| `wireframe-revealjs`, `wireframe-pptx` | `wireframe.qmd` | content-first drafts: greys, outlines, placeholder slots for figures and logos |
| `epa-modern-revealjs`, `epa-modern-pptx` | `modern.qmd` | modern EPA; colours, fonts, hero, logo and footer set in YAML |
| `epa-modern-html`, `epa-modern-typst` | `deck-to-paper/paper.qmd` | the paper for the same project, as a web page or PDF, in the modern EPA theme |
| `manuscript-typst`, `manuscript-docx` | `deck-to-paper/paper.qmd` | the same paper as a journal-neutral manuscript (PDF and Word): double spaced, line numbers, any CSL citation style |
| `manuscript-response-typst` | `deck-to-paper/response.qmd` | the response-to-reviewers memo (PDF); idea from [hikmah-response](https://github.com/andrewheiss/hikmah-academic-quarto) |

`deck-to-paper/` shows a project growing from a deck to a paper: `slides.qmd` and `paper.qmd` share
data, R code (through knitr's `file:` chunk option), the bibliography and authors, but not prose.

The paper uses [abstract-section](https://github.com/pandoc-ext/abstract-section) to put
`# Abstract` after the R setup chunk. Inline results update with the analysis in all four
paper formats. Render each PDF separately with `--to epa-modern-typst` or `--to manuscript-typst`
because both use the same intermediate `paper.typ`.

The starter expands PFAS in the abstract and again in the introduction with
[acronyms](https://github.com/rchaput/acronyms). The bundled
[plain-language-summary filter](https://github.com/seanthimons/quarto-plain-language-summary)
keeps the summary between them unnumbered in all four formats. Use a Markdown heading for
inline R results or the `plain-language-summary:` YAML field for shared text.

For standard Word documents, [tests/authors-block.qmd](tests/authors-block.qmd) shows how
to use [authors-block](https://github.com/kapsner/authors-block) for affiliations,
correspondence and equal contributions. The manuscript formats already build a title page.

The bundled [CRediT Matrix filter](https://github.com/simonvanlierde/credit-matrix/tree/v0.13.0/integrations/quarto)
prints author contributions before the references in all four paper formats. Replace the
example `roles` in [the shared metadata](deck-to-paper/_metadata.yml) or remove them to
omit the statement. See the [authoring guide](AGENTS.md#credit-contributions) for contribution
levels and the [extension research notes](tests/paper-extensions.md) for format support.

For reports with independent chapters, [tests/chapters.qmd](tests/chapters.qmd) shows how to
use [section-bibliographies](https://github.com/pandoc-ext/section-bibliographies) in HTML
and PDF. Each chapter lists only its own citations. The journal starter keeps one bibliography.

## Use

Start a new deck from a release of this template (drop `@v0.3.0` to take the tip of `main`):

```sh
quarto use template seanthimons/quarto_templates@v0.3.0
```

To add only the formats to an existing project, install the extensions:

```sh
quarto add seanthimons/quarto_templates@v0.3.0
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
prism usage, pptx limits, wireframe slots, and the `epa-modern:` theme keys. For
`epa-modern-pptx` with a non-default theme, write a matching PowerPoint theme first:

```sh
quarto pandoc lua _extensions/epa-modern/pptx-theme.lua deck.qmd   # then set reference-doc: deck-theme.pptx
```

`scripts/preview.sh -f wireframe deck.qmd` (or `-f epa-modern`) previews the other families.

Requires Quarto >= 1.9.38. `scripts/preview.sh` also needs LibreOffice, Chrome or Chromium,
poppler (`pdftoppm`), and ImageMagick.

Repo hygiene (`.gitattributes`, `.gitignore`, gitleaks, Dependabot, and the commit-lint, gitleaks and
lint-workflows callers) comes from [baseline](https://github.com/seanthimons/baseline) v2.3.0. The
pre-commit secret scan is inactive until you run `pre-commit install` once in each clone.

## Checks and releases

The **Render check** workflow renders `template.qmd` to `epa-revealjs`, `epa-pptx` and
`epa-clean-revealjs`, `wireframe.qmd` and `modern.qmd` to both of their formats, and
`tests/modern-custom.qmd` (a non-default `epa-modern` theme, after running `pptx-theme.lua`), and
`deck-to-paper/` (slides to both deck formats, paper to `epa-modern-html`, `epa-modern-typst`,
`manuscript-typst` and `manuscript-docx`, the reviewer response to `manuscript-response-typst`), and `tests/paper-components.qmd` (every component in
the four paper formats), `tests/authors-block.qmd` (Word) and `tests/chapters.qmd` (HTML and PDF) on
every pull request and push to `main`. It fails on a render error, on any `[epa]` or `[prism]`
warning, if the reference .pptx and .docx files differ from `scripts/build-reference.lua`'s output, or if the
two `components.lua` copies differ. It uploads the rendered decks as an artifact.

To release:

1. In a pull request, bump `version:` in `_extensions/epa/_extension.yml` and the `@vX.Y.Z` pins
   in this README, then merge it.
2. Run the **Release** workflow from `main` (Actions tab, or `gh workflow run release.yaml`). It
   defaults to a dry run, which renders and checks the version. Run it again with dry run off
   (`gh workflow run release.yaml -f dry-run=false`) to create tag `vX.Y.Z` and a GitHub release
   with generated notes.

Release tags follow the `epa` extension's version. `epa-clean`, `wireframe` and `epa-modern` ship
in the same release but keep their own `version:` in their `_extension.yml`.

`quarto use template` and `quarto add` download the repo archive without signing in, so the
repo must stay public.
