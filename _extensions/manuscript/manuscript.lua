--- manuscript.lua: turn a deck/paper source into a plain journal manuscript (typst, docx).
---
--- * drops `::: notes`;
--- * unwraps the component Divs (cards, columns, boxes, steps, ...) to their text, and
---   turns `.stats` into a bullet list, one item per stat;
--- * builds the title page from Quarto's normalised authors: names with affiliation numbers,
---   the affiliations, the corresponding author, ORCID links, the abstract and keywords, then a
---   page break. The title page is not indented (body paragraphs are).
---   Pandoc's docx writer shows author names only, and Quarto's Typst title block has no
---   affiliation numbers, so both formats get this one.

local UNWRAP = { "cards", "card", "columns", "column", "epa-box",
  "steps", "flow", "ladder" }

local function has_any(classes, list)
  for _, c in ipairs(list) do
    if classes:includes(c) then return true end
  end
  return false
end

local function flatten(el)
  if el.classes:includes("notes") then return {} end
  if el.classes:includes("stats") then
    local items = {}
    for _, b in ipairs(el.content) do table.insert(items, b.t == "Div" and b.content or { b }) end
    return pandoc.BulletList(items)
  end
  if not has_any(el.classes, UNWRAP) then return nil end
  return el.content
end

local str = pandoc.utils.stringify

local function page_break()
  if FORMAT:match("typst") then return pandoc.RawBlock("typst", "#pagebreak()") end
  return pandoc.RawBlock("openxml", '<w:p><w:r><w:br w:type="page"/></w:r></w:p>')
end

local function as_blocks(v)
  if pandoc.utils.type(v) == "Blocks" then return v end
  return pandoc.Blocks({ pandoc.Para(v) })
end

local function title_page(meta)
  local front = pandoc.Blocks({})
  local authors = meta["by-author"] or {}

  -- Corresponding authors: those marked `corresponding: true`, else those with an email.
  local corr = {}
  for _, a in ipairs(authors) do
    if a.attributes and a.attributes.corresponding then table.insert(corr, a) end
  end
  if #corr == 0 then
    for _, a in ipairs(authors) do
      if a.email then table.insert(corr, a) end
    end
  end
  local is_corr = {}
  for _, a in ipairs(corr) do is_corr[a] = true end

  if #authors > 0 then
    local line = pandoc.Inlines({})
    for i, a in ipairs(authors) do
      if i > 1 then line:extend({ pandoc.Str(","), pandoc.Space() }) end
      line:extend(pandoc.Inlines(a.name.literal))
      local marks = {}
      for _, af in ipairs(a.affiliations or {}) do table.insert(marks, str(af.number)) end
      if is_corr[a] then table.insert(marks, "*") end
      if #marks > 0 then line:insert(pandoc.Superscript(table.concat(marks, ","))) end
    end
    front:insert(pandoc.Para(line))
  end

  for _, af in ipairs(meta["by-affiliation"] or {}) do
    local parts = {}
    for _, key in ipairs({ "department", "name", "address", "city", "region", "country" }) do
      if af[key] then table.insert(parts, str(af[key])) end
    end
    front:insert(pandoc.Para({ pandoc.Superscript(str(af.number)), pandoc.Str(table.concat(parts, ", ")) }))
  end

  for _, a in ipairs(corr) do
    local inl = pandoc.Inlines({ pandoc.Superscript("*"), pandoc.Str("Corresponding author:"), pandoc.Space() })
    inl:extend(pandoc.Inlines(a.name.literal))
    if a.email then inl:extend({ pandoc.Str(","), pandoc.Space(), pandoc.Str(str(a.email)) }) end
    front:insert(pandoc.Para(inl))
  end

  -- ORCID as a plain link: no icon font, nothing fetched at render time.
  for _, a in ipairs(authors) do
    if a.orcid then
      local url = "https://orcid.org/" .. str(a.orcid):gsub("^https?://orcid%.org/", "")
      local inl = pandoc.Inlines(a.name.literal)
      inl:extend({ pandoc.Str(":"), pandoc.Space(), pandoc.Link(url, url) })
      front:insert(pandoc.Para(inl))
    end
  end

  if meta.abstract then
    front:insert(pandoc.Para({ pandoc.Strong("Abstract") }))
    front:extend(as_blocks(meta.abstract))
  end

  if meta.keywords then
    local words = {}
    for _, k in ipairs(meta.keywords) do table.insert(words, str(k)) end
    front:insert(pandoc.Para({ pandoc.Strong("Keywords:"), pandoc.Space(), pandoc.Str(table.concat(words, "; ")) }))
  end

  return front
end

function Pandoc(doc)
  doc.blocks = doc.blocks:walk({ Div = flatten })
  local front = title_page(doc.meta)
  if #front > 0 then
    if FORMAT:match("typst") then
      front = pandoc.Blocks({ pandoc.RawBlock("typst", "#[#set par(first-line-indent: 0pt)") }) .. front
      front:insert(pandoc.RawBlock("typst", "]"))
    else
      front = pandoc.Blocks({ pandoc.Div(front, { ["custom-style"] = "Title Page" }) })
    end
    front:insert(page_break())
    doc.blocks = front .. doc.blocks
  end
  -- The title page above replaces the writers' own author and abstract blocks.
  for _, key in ipairs({ "author", "authors", "by-author", "by-affiliation", "affiliations", "abstract" }) do
    doc.meta[key] = nil
  end
  return doc
end
