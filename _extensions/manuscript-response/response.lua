--- response.lua: `::: reviewer` (a reviewer's comment) and `::: excerpt` (revised manuscript
--- text) become the #reviewer / #excerpt blocks of response.typ. `::: notes` is dropped.

local BLOCKS = { reviewer = true, excerpt = true }

function Div(el)
  if el.classes:includes("notes") then return {} end
  for _, c in ipairs(el.classes) do
    if BLOCKS[c] then
      return pandoc.Blocks({ pandoc.RawBlock("typst", "#" .. c .. "[") }) .. el.content
        .. { pandoc.RawBlock("typst", "]") }
    end
  end
end
