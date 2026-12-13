-- The section filter already ran citeproc. Keep its formatted inlines so
-- Typst does not look up the section-specific keys in a global bibliography.
if FORMAT == "typst" then
  function Cite(cite)
    return cite.content
  end
end
