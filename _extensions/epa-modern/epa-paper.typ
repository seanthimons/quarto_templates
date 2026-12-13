// epa-paper.typ: the epa-modern-typst page and component functions.
//
// epa-modern.lua writes this file into the document header right after `#let m-theme = (...)`
// (colours, fonts, radius, footer, logo-image, logo-hero-image), so every function here can read m-theme.
// typst-show.typ then applies epa-paper() to the document. Components (.cards, .stat,
// .pill, .epa-box) are emitted by components.lua as calls to the m-* functions below.

#let m-card(accent: false, plain: false, body) = block(
  width: 100%,
  fill: if plain { none } else { m-theme.surface },
  inset: if plain { 0pt } else { 12pt },
  radius: m-theme.radius,
  stroke: if accent { (top: 3pt + m-theme.accent) } else { none },
  breakable: false,
  body,
)

#let m-stat(body) = m-card(text(fill: m-theme.muted, body))

#let m-stat-value(body) = block(below: 4pt, text(
  font: m-theme.font-heading, size: 2.2em, weight: "bold", fill: m-theme.strong, body))

#let m-card-title(body) = block(below: 6pt, text(weight: "bold", fill: m-theme.strong, body))

#let m-box(body) = block(
  width: 100%,
  fill: m-theme.surface,
  inset: (left: 14pt, rest: 10pt),
  radius: m-theme.radius,
  stroke: (left: 3pt + m-theme.primary),
  body,
)

#let m-label(body) = block(below: 4pt, text(
  size: 0.8em, weight: "bold", tracking: 0.06em, fill: m-theme.strong, upper(body)))

#let m-pill(amber: false, body) = box(
  fill: if amber { m-theme.accent } else { m-theme.primary },
  inset: (x: 5pt, y: 2pt),
  outset: (y: 1pt),
  radius: 99pt,
  text(size: 0.75em, weight: "bold", fill: if amber { m-theme.on-accent } else { m-theme.on-primary }, body),
)

#let epa-paper(
  title: none,
  subtitle: none,
  authors: (),
  date: none,
  abstract: none,
  abstract-title: none,
  toc: false,
  toc-title: none,
  toc-depth: 3,
  bib-title: auto,
  sectionnumbering: none,
  lang: "en",
  region: "US",
  fontsize: 11pt,
  doc,
) = {
  let t = m-theme
  set document(title: title)
  set text(font: t.font-body, size: fontsize, fill: t.text, lang: lang, region: region)
  set par(justify: false, leading: 0.65em)
  show raw: set text(font: t.font-code)
  set bibliography(title: bib-title)
  show link: set text(fill: t.strong)
  set heading(numbering: sectionnumbering)
  show heading: set text(font: t.font-heading, fill: t.text)
  show heading.where(level: 1): it => block(above: 1.6em, below: 0.8em, {
    set text(size: 1.4em)
    it
    v(-0.4em)
    line(length: 2.5em, stroke: 2.5pt + t.primary)
  })
  set list(marker: text(fill: t.primary)[•])
  set enum(numbering: n => text(fill: t.strong, weight: "bold")[#n.])
  set table(stroke: (x, y) => (bottom: if y == 0 { 1.5pt + t.primary } else { 0.5pt + t.rule }))
  show table.cell.where(y: 0): set text(weight: "bold")
  show figure.caption: set text(size: 0.9em, fill: t.muted)

  set page(
    paper: "us-letter",
    margin: (x: 1in, top: 1in, bottom: 1in),
    fill: t.background,
    header: context if counter(page).get().first() > 1 {
      set text(size: 0.8em, fill: t.muted)
      grid(columns: (1fr, auto), align: (left, right),
        if title != none { title }, if t.logo-image != none { box(height: 0.9em, t.logo-image) })
      v(-0.4em)
      line(length: 100%, stroke: 0.5pt + t.rule)
    },
    footer: context {
      set text(size: 0.8em, fill: t.muted)
      grid(columns: (1fr, auto), align: (left, right), t.footer, counter(page).display())
    },
  )

  // Title block: hero band with logo, title, subtitle; authors and date below.
  block(width: 100%, fill: t.hero, inset: (x: 18pt, y: 16pt), radius: t.radius, {
    set text(fill: t.hero-text)
    if t.logo-hero-image != none { block(below: 14pt, box(height: 22pt, t.logo-hero-image)) }
    if title != none { text(font: t.font-heading, size: 2em, weight: "bold", title) }
    if subtitle != none { block(above: 8pt, text(size: 1.2em, subtitle)) }
  })
  v(0.6em)
  if authors.len() > 0 {
    grid(columns: (1fr,) * calc.min(authors.len(), 3), row-gutter: 8pt, column-gutter: 12pt,
      ..authors.map(a => {
        text(weight: "bold", a.name)
        if a.at("affiliation", default: none) not in (none, []) { linebreak(); text(fill: t.muted, a.affiliation) }
      }))
  }
  if date != none { block(above: 8pt, text(fill: t.muted, date)) }
  if abstract != none {
    block(above: 1.2em, inset: (left: 12pt), stroke: (left: 2pt + t.primary), {
      if abstract-title != none { text(weight: "bold", abstract-title); linebreak() }
      abstract
    })
  }
  if toc {
    block(above: 1.4em, outline(title: toc-title, depth: toc-depth, indent: auto))
  }
  v(1em)
  doc
}
