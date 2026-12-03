--- components.lua: grid and pptx layout logic shared by the `wireframe` and
--- `epa-modern` filters. Copied from _extensions/epa/epa.lua (everything except
--- that file's slide backgrounds), plus pptx_check_pictures. Both extensions ship an identical copy, since an
--- installed extension must be self-contained; the render-check workflow fails
--- if the copies differ. Edit one, then copy it over the other.
---
--- Runs after prism (pre-ast) has resolved format-prefixed attributes, and
--- after Quarto has resolved `.content-visible` / `.content-hidden`, so a
--- grid only counts the children that survive for this format.
---
--- Grid components: `.cards`, `.stats`, and `.columns`. Their optional `cols`
--- attribute sets how many columns the grid uses; write it per format with
--- prism, e.g. `revealjs:cols="4" pptx:cols="2"`.
---
--- * pptx: pandoc lays out at most two `.column` divs and silently drops the
---   rest, so grids are repacked into `cols` columns (1 or 2, default 2),
---   keeping every child in source order. `.columns` with two or fewer
---   children and no `cols` is left for pandoc.
---   Within a column, text is moved ahead of images and tables, because
---   pandoc drops column text that follows a picture. A slide whose body has
---   anything besides its two-column grid gets a warning.
--- * HTML formats (revealjs): `cols` becomes the CSS variable `--cols`, which
---   the stylesheet uses for the grid width.

local GRID_CLASSES = { cards = true, stats = true, columns = true }

local function grid_kind(el)
  for _, class in ipairs(el.classes) do
    if GRID_CLASSES[class] then
      return class
    end
  end
  return nil
end

--- Blocks of one grid child: a Div contributes its content, anything else itself.
local function child_blocks(block)
  if block.t == "Div" then
    return block.content
  end
  return { block }
end

local function column(children)
  local blocks = pandoc.Blocks({})
  for _, child in ipairs(children) do
    blocks:extend(child_blocks(child))
  end
  return pandoc.Div(blocks, pandoc.Attr("", { "column" }))
end

local function pptx_grid(el)
  local kind = grid_kind(el)
  if not kind then
    return nil
  end

  local requested = el.attributes["cols"]
  local cols = tonumber(requested) or 2
  if cols > 2 then
    quarto.log.warning(string.format(
      "[epa] pptx slides hold at most two columns; using 2 for cols=%s on .%s", requested, kind))
    cols = 2
  end
  cols = math.max(math.floor(cols), 1)

  local children = {}
  for _, block in ipairs(el.content) do
    table.insert(children, block)
  end
  if kind == "columns" and #children <= 2 and requested == nil then
    return nil
  end

  if cols == 1 or #children <= 1 then
    return column(children).content
  end

  local split = math.ceil(#children / 2)
  local left, right = {}, {}
  for i, child in ipairs(children) do
    table.insert(i <= split and left or right, child)
  end
  return pandoc.Div({ column(left), column(right) }, pandoc.Attr("", { "columns" }))
end

--- A block pandoc's pptx writer lays out as a picture rather than text.
local function is_visual(block)
  if block.t == "Figure" or block.t == "Table" then
    return true
  end
  if block.t == "Para" or block.t == "Plain" then
    local has_image = false
    for _, inline in ipairs(block.content) do
      if inline.t == "Image" then
        has_image = true
      elseif inline.t ~= "Space" and inline.t ~= "SoftBreak" and inline.t ~= "LineBreak" then
        return false
      end
    end
    return has_image
  end
  if block.t == "Div" and #block.content > 0 then
    for _, child in ipairs(block.content) do
      if not is_visual(child) then
        return false
      end
    end
    return true
  end
  return false
end

--- In a pptx column pandoc keeps text *before* an image or table (it goes in
--- the Comparison layout's caption box) but drops text *after* it. Move a
--- column's text ahead of its visuals, keeping each group in source order.
local function pptx_column_order(el)
  if not el.classes:includes("column") then
    return nil
  end
  local text, visuals, text_after_visual = pandoc.Blocks({}), pandoc.Blocks({}), false
  for _, block in ipairs(el.content) do
    if is_visual(block) then
      visuals:insert(block)
    else
      text:insert(block)
      text_after_visual = text_after_visual or #visuals > 0
    end
  end
  if not text_after_visual then
    return nil
  end
  text:extend(visuals)
  el.content = text
  return el
end

--- Pandoc's pptx writer gives a two-column slide no room for other body
--- content: text before or after `.columns` lands on an untitled extra slide.
--- Warn so the author can move it into a column or use `pptx:cols="1"`.
local function pptx_check_slides(doc)
  local slide_level = tonumber(PANDOC_WRITER_OPTIONS.slide_level) or 2
  local title, has_columns, other = nil, false, 0

  local function flush()
    if has_columns and other > 0 then
      quarto.log.warning(string.format(
        "[epa] pptx: slide '%s' has content outside its two-column grid; " ..
        "pandoc moves it to an untitled extra slide. Put it in a column or use pptx:cols=\"1\".",
        title or "(untitled)"))
    end
    title, has_columns, other = nil, false, 0
  end

  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level <= slide_level then
      flush()
      title = pandoc.utils.stringify(block)
    elseif block.t == "HorizontalRule" then
      flush()
    elseif block.t == "Div" and block.classes:includes("columns") then
      has_columns = true
    elseif not (block.t == "Div" and (block.classes:includes("notes") or block.classes:includes("hidden"))) then
      -- `hidden` divs are Quarto internals that pandoc does not write.
      other = other + 1
    end
  end
  flush()
end

--- Pandoc's pptx writer lays out one picture per slide body or column; more pile up on top
--- of each other. Warn per slide. Runs after pptx_grid has repacked grids into columns.
local function pptx_check_pictures(doc)
  local slide_level = tonumber(PANDOC_WRITER_OPTIONS.slide_level) or 2
  local title, body = nil, 0

  local function count(blocks)
    local n = 0
    for _, block in ipairs(blocks) do
      if block.t == "Figure" or (is_visual(block) and block.t ~= "Div") then
        n = n + 1
      elseif block.t == "Div" and not block.classes:includes("notes") then
        n = n + count(block.content)
      end
    end
    return n
  end

  local function report(n, where)
    if n > 1 then
      quarto.log.warning(string.format(
        "[epa] pptx: %s on slide '%s' holds %d pictures; pandoc lays out one and stacks the " ..
        "rest on top of it. Split the slide or give each picture its own column.",
        where, title or "(untitled)", n))
    end
  end

  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level <= slide_level then
      report(body, "the body")
      title, body = pandoc.utils.stringify(block), 0
    elseif block.t == "HorizontalRule" then
      report(body, "the body")
      title, body = nil, 0
    elseif block.t == "Div" and block.classes:includes("columns") then
      for _, col in ipairs(block.content) do
        report(count({ col }), "a column")
      end
    elseif not (block.t == "Div" and block.classes:includes("notes")) then
      body = body + count({ block })
    end
  end
  report(body, "the body")
end

local CARD_CLASSES = { card = true, stat = true }

--- HTML grids: `cols` -> CSS variable `--cols`. Headings inside a card or
--- stat become `.card-title` divs; left as headings, pandoc would wrap the card
--- in its own <section>, which reveal.js treats as a nested slide.
local function html_grid(el)
  local changed = false
  local cols = el.attributes["cols"]
  if grid_kind(el) and cols ~= nil then
    el.attributes["cols"] = nil
    local style = el.attributes["style"]
    local prefix = (style and style ~= "") and (style:gsub(";?%s*$", "; ")) or ""
    el.attributes["style"] = prefix .. "--cols: " .. cols .. ";"
    changed = true
  end

  for _, class in ipairs(el.classes) do
    if CARD_CLASSES[class] then
      el.content = el.content:walk({
        Header = function(h)
          return pandoc.Div(pandoc.Plain(h.content),
            pandoc.Attr(h.identifier, { "card-title" },
              { role = "heading", ["aria-level"] = tostring(h.level) }))
        end,
      })
      changed = true
      break
    end
  end
  return changed and el or nil
end

return {
  pptx = { { Div = pptx_grid }, { Div = pptx_column_order }, { Pandoc = pptx_check_slides },
    { Pandoc = pptx_check_pictures } },
  html = { { Div = html_grid } },
  is_visual = is_visual,
}
