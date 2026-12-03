# EPA slides: authoring guide for agents

One `.qmd` file renders to an EPA Office of Water deck as reveal.js (HTML) or PowerPoint (pptx).
Each format extension lives in `_extensions/<name>/` and bundles
[quarto-prism](https://m.canouil.dev/quarto-prism/) for per-format attributes.

| Formats | Starter deck | Use for |
|---|---|---|
| `epa-revealjs`, `epa-pptx` | `template.qmd` | the EPA Office of Water master |
| `epa-clean-revealjs` | (use `template.qmd`) | a quieter reveal.js frame; pptx stays `epa-pptx` |
| `wireframe-revealjs`, `wireframe-pptx` | `wireframe.qmd` | content-first drafts: greys, outlines, placeholder slots |
| `epa-modern-revealjs`, `epa-modern-pptx` | `modern.qmd` | a modern EPA look with colours, fonts and logo set in YAML |

All of them take the same markup (components below), so a deck changes look by changing only the
`format:` lines. Two exceptions: placeholder slots render only in the wireframe formats
(elsewhere they are plain text), and only `epa-modern` reads the `epa-modern:` block.

Requires Quarto >= 1.9.38 (prism's minimum). R is needed only for decks with executable `{r}` chunks.

## Render

```yaml
format:
  epa-revealjs: default
  epa-pptx: default
```

```sh
quarto render deck.qmd                    # every format in the YAML
quarto render deck.qmd --to epa-pptx      # PowerPoint only
quarto render deck.qmd --to epa-revealjs  # reveal.js only
scripts/preview.sh deck.qmd               # both, plus PNG contact sheets in _preview/<deck>/
```

For the other families, pass the prefix: `scripts/preview.sh -f wireframe deck.qmd` or
`-f epa-modern`.

Use `epa-revealjs` and `epa-pptx`, not plain `revealjs`/`pptx`: the EPA formats carry the theme,
reference doc, and filters. A deck in a subfolder needs the root `_quarto.yml` (it makes the folder a
project so the subfolder finds `_extensions/`).

After every render, read the log for `[epa]` and `[prism]` warnings, then look at both contact sheets
(`_preview/<deck>/pptx-sheet.png`, `revealjs-sheet.png`). A clean log does not mean the pptx fits.

## Slide structure

- `## Title` starts a slide; `# Title` is a section slide. Keep titles to one line (about 50 characters).
- `## Title {.blank}`: logo and footer only, no header band (disclaimers). PowerPoint ignores it
  and uses the normal layout.
- `## Title {.inverse}`: green title-master background with white text (closing slides). PowerPoint
  ignores it and uses the normal layout.
- `## {.screenshot}` with only an image: an untitled full-image slide.
- Speaker notes: a `::: notes` div. These become PowerPoint notes and reveal.js speaker-view notes.
- Title slide comes from YAML: `title`, `subtitle`, `author` (`name`, `affiliations`), `date`.
  `date` must be a real date. Put free text in `date-format` with `[...]` escapes, e.g.
  `date-format: "[Annual Forum ·] MMMM YYYY"`. A plain-text `date` is mangled to `YYYY-01-01`.
  The PowerPoint title slide shows only title, subtitle and author (no affiliation or date).

## Per-format attributes: prism

Prism resolves `format:name="value"` attributes on **Divs, Spans, Headings and CodeBlocks**.
It does not touch classes, and it does not handle image attributes.

| Prefix | Applies when rendering |
|---|---|
| `revealjs:` / `epa-revealjs:` | reveal.js (`epa-revealjs:` wins over `revealjs:`) |
| `pptx:` / `epa-pptx:` | PowerPoint |
| `slide:` | any HTML slide format |
| `default:` | used only if no format-specific variant matched |
| (none) | always, unless a prefixed variant of the same name matched |

```markdown
::: {.cards revealjs:cols="4" pptx:cols="2"}      <!-- grid width per format -->
## Results {revealjs:background-image="images/hero.png"}
::: {revealjs:style="font-size: .8em;"}
```

- To change **what** is shown per format, use Quarto's `::: {.content-visible when-format="pptx"}`
  (or `"revealjs"`). Prism only changes **how** a block looks.
- `revealjs:class=` does not add a class. Classes are format-blind.
- To debug a dropped attribute, set `extensions: prism: warn-on-drop: true` in the YAML. It also
  warns about every attribute meant for the other format, so leave it off normally.

## Components

All components are plain Markdown underneath, so PowerPoint gets real, editable text.

| Markup | reveal.js | PowerPoint |
|---|---|---|
| `::: {.cards revealjs:cols="3"}` with `::: card` children, each starting with `### Title` | grid of light-green panels | children repacked into at most 2 columns; `### Title` becomes bold text |
| `::: {.stats revealjs:cols="3"}` with `::: stat` children: `[**1.38M**]{.stat-value} label` | big-number tiles | bold number + label (use `pptx:cols="1"` for a list) |
| `::: steps` wrapping a numbered list | green numbered circles | numbered list |
| `::: {.steps .panels}` | numbered panels | numbered list |
| `::: flow` wrapping a numbered list | boxes joined by arrows | numbered list |
| `::: ladder` wrapping a numbered list (narrow to broad) | widening coloured bars | numbered list |
| `:::: columns` / `::: {.column width="60%"}` | side-by-side | Two Content layout (widths ignored) |
| `[TEXT]{.pill}`, `[TEXT]{.pill .amber}` | rounded label | plain text |
| `.card.accent` / `.card.plain` | amber rule / no shadow | same as card |
| `.small` `.smaller` `.muted` `.lead` `.center` `.accent` | text helpers | ignored |
| `::: epa-box` + `[Label]{.epa-label}` | tinted box | plain text |
| ```` ```{.r .console} ```` | dark console block | monospace text |
| `![](x.png){.shadow}` | drop shadow (screenshots) | plain image |

`cols` defaults to 3 in reveal.js and 2 in PowerPoint. Set it per format with prism.

## PowerPoint rules (pandoc's pptx writer)

Pandoc picks each slide's layout from its content; there is no layout attribute.

1. **Two columns maximum.** `epa.lua` repacks `.cards`, `.stats`, and 3+ `.column` blocks into
   at most two columns, in source order. Without it pandoc drops the 3rd+ column without warning.
2. **A multi-column grid must be the only body content on its slide.** Text before or after it lands
   on an untitled extra slide (`[epa] pptx: slide '…' has content outside its two-column grid`).
   Move the text into a card or column, use `pptx:cols="1"`, or put it in notes.
3. **Text budget.** Body text is 24pt full width and 20pt in each of two columns, so about 10 lines
   per column. Overflowing text is not clipped; it runs past the footer. Split the slide, shorten it,
   or give pptx its own version with `.content-visible`.
4. **Text and an image (or table) in one column** uses the Comparison layout: the text sits in a
   short header box above the picture. Keep that text to 2–3 lines. Pandoc drops text that comes
   after the picture, so `epa.lua` moves a column's text ahead of its images for pptx.
5. **Tables inside columns render badly.** Put tables on their own slide, or give pptx a bullet
   version with `.content-visible when-format="pptx"`.
6. **Long code or console output does not fit** (it wraps at 20–24pt). Keep pptx code under about
   10 short lines per slide, or keep big dumps reveal.js-only.
7. **pptx-only extra slides:** a `## Heading` inside `::: {.content-visible when-format="pptx"}`
   starts a slide that only PowerPoint gets. Use it to split dense content for pptx.
8. Styling classes, `style=`, and widths are ignored, so meaning must not depend on colour.

## reveal.js notes

- The slide is 1920×1080; content sits in the area below the header band (about 1700×735 px).
- Slide backgrounds come from `epa.lua`. To override one, set `background-image` or `background-color`
  on the heading, usually as `revealjs:background-image=…`.
- An image alone on a slide is auto-stretched to at most 620 px tall. For code next to its output use
  `#| output-location: column`.

## Wireframe (`wireframe-revealjs`, `wireframe-pptx`)

A draft format: greys, system fonts, outlines, a dashed LOGO slot and "Footer text" in the frame.
Write the content, mark where pictures will go, then switch `format:` to a styled family.

Placeholder slots mark a picture to come. The text inside describes it.

```markdown
::: {.figure-slot aspect="16/9"}
Map of sampling sites, coloured by detection frequency
:::

[State agency]{.logo-slot} [University lab]{.logo-slot}
```

| Class | Label | Default `aspect` |
|---|---|---|
| `.figure-slot` | Figure | 16/9 |
| `.image-slot` | Image | 16/9 |
| `.chart-slot` | Chart | 16/9 |
| `.logo-slot` | Logo | 3/1 |
| `.slot label="Map"` | your label | 16/9 |

- `aspect` takes `16/9`, `16:9`, `4/3`, `1` or any ratio.
- reveal.js draws a dashed box with a cross at that aspect ratio, at full width.
- pptx turns a Div slot into a real grey placeholder picture captioned `[Label] description`. In
  PowerPoint, right-click it and choose Change Picture. Only 16:9, 4:3, 1:1 and 3:1 pictures exist,
  so another ratio snaps to the nearest one and logs an `[epa]` warning. A Span slot becomes the
  text `[Logo: State agency]`.
- PowerPoint places **one picture per slide body or per column**. Extra pictures stack on top of
  the first, and `[epa] pptx: … holds N pictures` warns about it. Put two slots in two columns,
  or use Span slots for a row of logos.
- Slots exist only in the wireframe formats. Replace them with real images before switching.

## Modern EPA (`epa-modern-revealjs`, `epa-modern-pptx`)

Colours, fonts, the hero field, logo and footer come from a top-level `epa-modern:` block that
both formats read. Every key is optional.

```yaml
epa-modern:
  preset: forest          # forest (EPA green) | water | slate | sunrise | night (dark slides)
  colors:                 # any subset; quote hex values ("#00673E"): a bare # starts a comment
    primary: "#00673E"    # title rule, bullets, numbers, links, steps, flow, ladder
    secondary: "#0B6E99"  # every other flow stage
    accent: "#E7A33E"     # .accent, .card.accent, .pill.amber, the rule on hero slides
    background: "#FFFFFF" # content slides
    text: "#13241B"
    surface: "#EEF4F0"    # cards, stats, boxes (default: primary tinted into background)
    muted: "#56645C"      # secondary text (default: text mixed into background)
    rule: "#D8DED9"       # hairlines
    hero: "#00673E"       # title slide, `# Section` slides, `{.inverse}` slides
    hero-end: "#004D47"   # gradient end
    hero-text: "#FFFFFF"  # default: white or text, whichever reads on hero
    logo: "#00673E"       # logo on content slides (forest: green; other presets: text)
    logo-hero: "#FFFFFF"  # logo on hero slides (default: hero-text)
  hero: gradient          # solid | gradient | image
  hero-image: images/hero.jpg   # with hero: image; shown at 35% over the hero colour
  content-image: images/paper.png   # optional background image for content slides
  title-style: rule       # rule (short bar) | band (title on a hero-coloured band) | plain
  fonts:                  # see "Fonts" below for the allowed names
    heading: "Public Sans"
    body: "Public Sans"
    code: "JetBrains Mono"
    pptx: "Aptos"         # PowerPoint's font (headings and body); code there is Consolas
    google: false         # true: allow any Google Fonts family (needs internet to show)
  logo: epa               # epa (the EPA mark, recoloured) | none | path/to/logo.png
  footer: "Office of Water"     # false for none
  radius: 14              # corner radius in px for cards, boxes, code
  shadow: soft            # soft | none
  section-numbers: true   # "01", "02" above `# Section` titles (reveal.js only)
```

- **Fonts.** A font only shows if the viewer's machine has it, and a missing font fails
  silently, so names are restricted to fonts every viewer has:
  - **Bundled**: Public Sans (body and headings) and JetBrains Mono (code), both SIL OFL, ship in
    `_extensions/epa-modern/fonts/` and are embedded in the reveal.js page. They work offline, on
    networks that block Google, and in self-contained HTML (`embed-resources: true`).
  - **Installed with Office**: Aptos, Calibri, Arial, Segoe UI, Verdana, Tahoma, Georgia,
    Cambria, Times New Roman, and for code Consolas, Courier New. On machines without Office,
    reveal.js falls back to look-alikes (Carlito for Calibri, Liberation Sans for Arial, …).
  - Any other name warns and falls back to the bundled font, unless `google: true`. Then any
    Google Fonts family loads at **view** time: the deck shows fallback fonts offline or on a
    network that blocks fonts.googleapis.com. In that mode names are not checked, so a typo
    (`Calbri`) silently shows a fallback font.
  - **Pandoc's `.pptx` carries no fonts.** It uses `fonts: pptx` (default Aptos), which must
    be an Office font, and Consolas for code. Aptos ships with Microsoft 365 and Office 2024; older
    Office versions substitute another font, and so does LibreOffice, so `scripts/preview.sh`
    contact sheets do not show Aptos. Choose Calibri for decks opened in older Office.
- The render log warns (`[epa] epa-modern: …`) about unknown keys, presets or colour roles,
  values that are not hex colours, empty colours (an unquoted `#`), fonts outside the list
  above, and text/background,
  muted/background, text/surface or hero-text/hero pairs below 4.5:1 contrast. Fix every one.
- EPA graphic standards may restrict the colours of the EPA mark. When in doubt keep `logo` and
  `logo-hero` at the defaults (green or text colour on light slides, white on the hero).
- reveal.js applies every key at render time. `title-style`, `hero` gradients and images,
  `content-image`, `radius`, `shadow` and `section-numbers` exist only in reveal.js.
- **PowerPoint** gets its colours, fonts, logo and footer from a reference doc. The shipped one
  matches the default `forest` theme. After changing `epa-modern:`, write a matching one in the
  deck's folder and point the deck at it:

  ```sh
  quarto pandoc lua _extensions/epa-modern/pptx-theme.lua deck.qmd   # writes deck-theme.pptx
  ```

  ```yaml
  format:
    epa-modern-pptx:
      reference-doc: deck-theme.pptx
  ```

  Run it again after every change to `epa-modern:`. The pptx render warns when the reference doc
  no longer matches the YAML. Commit `deck-theme.pptx` with the deck (a `.gitignore` that ignores
  `*.pptx`, like this repo's, needs a `!deck-theme.pptx` line), or the pptx render fails on a
  fresh clone. The tool reads only the deck's own front matter, not `_quarto.yml`.
  A custom `logo` must be a PNG for pptx. The hero is always a solid colour in pptx.
- PowerPoint maps the theme to slots: dk1 text, lt1 background, dk2 hero, lt2 hero text,
  accent1–6 primary, secondary, accent, surface, muted, rule. Editing the theme colours in
  PowerPoint recolours the deck.

## Executable code

Chunk options go in `#|` comments at the top of a chunk, or under `execute:` in the YAML for the
whole deck. Defaults below are what `epa-revealjs` and `epa-pptx` actually do. Slide formats differ
from HTML documents: code, messages and warnings are hidden unless you turn them on.

| Option | Default here | Effect |
|---|---|---|
| `echo` | `false` | Show the code. `!expr 1:N` shows only the first N top-level expressions (not lines); `-(1:N)` hides them |
| `eval` | `true` | Run the code. `false` with `echo: true` shows code without running it |
| `include` | `true` | `false` runs the code but shows nothing (setup chunks) |
| `output` | `true` | `false` hides all results; `asis` passes the output through as Markdown |
| `message` | `false` | Show `message()` text |
| `warning` | `false` | Show warnings |
| `error` | `false` | `false`: an error stops the render. `true`: show the error and keep going |
| `cache` | `false` | Store results in `<deck>_cache/` and reuse them until the chunk changes |
| `collapse` | `false` | Merge code and output into one block; output lines then get `## ` unless `comment: ""` |
| `comment` | `"##"` | Prefix for output lines (visible with `collapse: true`); `""` removes it |
| `prompt` | `false` | Add `>` and `+` prompts to the code |
| `class-source` | none | CSS class on the code block; `console` gives the dark console style |
| `output-location` | below code | reveal.js only: `column`, `fragment`, `slide`, or `column-fragment` |

- Console look (prompts, code and output in one dark block): `#| prompt: true`, `#| collapse: true`,
  `#| comment: ""`, `#| class-source: console`.
- Chunks that call a web API: add `#| cache: true`. They run once, and `<deck>_cache/` (committed) is
  reused by every later render, with no key or network, until the chunk changes. Delete the cache
  folder to refresh the data. Do not rely on `freeze`: Quarto ignores it when rendering a single file.
- A cached chunk's side effects (`options()`, `Sys.setenv()`, server switches) are not replayed when
  it is loaded from cache, so later uncached chunks must not depend on them.
- Each format keeps its own cache (`<deck>_cache/pptx/`, `<deck>_cache/revealjs/`). After changing an
  API chunk, render both formats so they show the same data.
- Never run a line that sets a placeholder secret (e.g. `Sys.setenv(ctx_api_key = "<your key>")`).
  Show it in a plain ```` ```r ```` block instead.
- Cached objects are saved to disk. `rm()` large results at the end of the chunk, hidden with
  `echo: !expr`.

## Maintaining the extension

- `_extensions/epa/epa-reference.pptx` is the EPA master with three changes pandoc needs: pandoc's
  notes master (EPA's has no slide-number field, so any `::: notes` fails the render), title boxes
  moved into the header band, and smaller body text (24pt full width, 20pt per column) with
  shrink-on-overflow set (PowerPoint applies it only once the text is edited, so rule 3 still holds).
  A new EPA master needs the same changes.
- Prism is embedded at `_extensions/epa/_extensions/mcanouil/prism/`. To upgrade it, remove the two
  `prism` entries from `_extensions/epa/_extension.yml`, run
  `quarto add mcanouil/quarto-prism@<version> --embed epa --no-prompt`, then restore them.
  `quarto add` rejects the extension while it references a filter that is not installed yet.
- `epa.lua` runs `post-quarto`: prism attributes and `.content-visible` are already resolved there.
- `wireframe` and `epa-modern` share `components.lua` (grid and pptx layout logic, copied from
  `epa.lua` plus a picture-count check). Each extension ships an identical copy; CI fails if they
  differ. `epa.lua` and `epa-clean.lua` keep their own copies, which CI does not compare.
- `wireframe-reference.pptx` and `modern-reference.pptx` are generated from pandoc's default
  reference doc by `quarto pandoc lua scripts/build-reference.lua`. Edit that script, not the
  .pptx files, and commit its output. CI rebuilds them and fails if they changed. Rebuild them
  too after changing the default theme in `_extensions/epa-modern/theme.lua`.
- `epa-modern` theme logic lives in `theme.lua` (presets, derived colours, contrast checks), and
  both the filter and `pptx-theme.lua` use it. Keep the stamp list in `theme.lua` in step with
  what `pptx-theme.lua` writes. The EPA mark is `assets/epa-mark.svg` (reveal.js) and
  `assets/epa-mark.png`, a palette PNG whose palette entries share one colour with alpha in
  tRNS, so recolouring rewrites only the palette.
- The bundled fonts are the Latin subsets of the `@fontsource-variable/public-sans` and
  `@fontsource-variable/jetbrains-mono` 5.3.0 packages (variable weight, woff2), with their
  licences in `fonts/OFL-*.txt`. A font list change goes in `M.FONTS` in `theme.lua` and, for a
  bundled font, `BUNDLED_FONTS` in `epa-modern.lua`.
- Pandoc copies media from a reference doc only when the file name starts with `image`
  (`ppt/media/image*.png`).
