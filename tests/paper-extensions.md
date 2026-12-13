# Plain language summaries and CRediT in Quarto

A December 2026 search of [Quarto’s filter catalog](https://quarto.org/docs/extensions/listing-filters.html)
and public repositories turned up no standalone plain language summary filter. The generic
[abstract-section filter](https://github.com/pandoc-ext/abstract-section) moves the abstract
into metadata and leaves a separate summary in the body.

Quarto lists [AGU under journal formats](https://quarto.org/docs/extensions/listing-journals.html).
Its [LaTeX template](https://github.com/quarto-journals/agu/blob/main/_extensions/agu/partials/before-body.tex#L15-L24)
prints `plain-language-summary:` after the abstract. The [AGU extension](https://github.com/quarto-journals/agu/blob/main/_extensions/agu/_extension.yml#L14-L33)
loads that template only for PDF.

We built [plain-language-summary](https://github.com/seanthimons/quarto-plain-language-summary)
to handle this in HTML, Typst and Word. The [paper starter](../deck-to-paper/paper.qmd)
uses `# Plain language summary` between the abstract and introduction so it can include
computed results. The filter also accepts the YAML field as an alternative.

For CRediT, [CRediT Matrix](https://github.com/simonvanlierde/credit-matrix/tree/main/integrations/quarto)
provides a [standalone filter](https://github.com/simonvanlierde/credit-matrix/blob/main/integrations/quarto/_extensions/credit-matrix/_extension.yml)
that turns author `roles` into a contribution statement.
This project [bundles version 0.13.0](../_extensions/credit-matrix/_extension.yml) and
enables it in [the paper starter](../deck-to-paper/paper.qmd).
