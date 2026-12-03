--- wireframe.lua: the content-first draft format.
---
--- * Placeholder slots. A Div or Span with class `.figure-slot`, `.image-slot`, `.chart-slot`,
---   `.logo-slot`, or `.slot` (label from `label="…"`) marks where a picture will go; its text
---   describes the picture. Optional `aspect="16/9"` (also "4:3", "1", "3/1"); default 16/9,
---   or 3/1 for logos.
---   - reveal.js: a dashed box with a cross, its label and the description.
---   - pptx: a Div becomes a real placeholder picture (assets/slot-*.png, the nearest of
---     16:9, 4:3, 1:1 and 3:1) captioned "[Label] description", so in PowerPoint you can
---     right-click > Change Picture. A Span becomes the text "[Label: description]".
--- * reveal.js frame: a dashed LOGO slot and footer placeholder on every slide, moved into the
---   slide box so it scales with the slides; grey field and `data-state="w-hero"` on the title
---   slide (set in _extension.yml), `# Section` slides and `{.inverse}` slides.
--- * Grid and pptx layout logic: components.lua (shared with epa-modern).

local components = dofile(quarto.utils.resolve_path("components.lua"))

local function warn(message)
  quarto.log.warning("[epa] " .. message)
end

local SLOT_LABELS = {
  ["figure-slot"] = "Figure", ["image-slot"] = "Image", ["chart-slot"] = "Chart",
  ["logo-slot"] = "Logo", ["slot"] = "Placeholder",
}

-- Placeholder pictures shipped for pptx, by aspect ratio.
local SLOT_IMAGES = {
  { ratio = 16 / 9, name = "16x9", label = "16:9" },
  { ratio = 4 / 3, name = "4x3", label = "4:3" },
  { ratio = 1, name = "1x1", label = "1:1" },
  { ratio = 3, name = "3x1", label = "3:1" },
}

--- The slot kind (a key of SLOT_LABELS) of an element, or nil.
local function slot_kind(el)
  for _, class in ipairs(el.classes) do
    if SLOT_LABELS[class] and class ~= "slot" then
      return class
    end
  end
  if el.classes:includes("slot") then
    return "slot"
  end
  return nil
end

--- "16/9", "16:9", "16 / 9", "1.5" -> a positive number, or nil.
local function parse_aspect(value)
  if not value then
    return nil
  end
  local ratio
  local w, h = value:match("^%s*([%d.]+)%s*[/:]%s*([%d.]+)%s*$")
  if w then
    w, h = tonumber(w), tonumber(h)
    ratio = (w and h and h > 0) and w / h or nil
  else
    ratio = tonumber(value)
  end
  return (ratio and ratio > 0) and ratio or nil
end

local function slot_info(el, kind)
  local label = el.attributes["label"] or SLOT_LABELS[kind]
  local raw = el.attributes["aspect"]
  local ratio = parse_aspect(raw)
  if raw and not ratio then
    warn("wireframe: aspect='" .. raw .. "' is not a ratio like \"16/9\"; using the default")
  end
  ratio = ratio or (kind == "logo-slot" and 3 or 16 / 9)
  return label, ratio, raw
end

local function strip_slot_attrs(el)
  el.attributes["label"] = nil
  el.attributes["aspect"] = nil
end

-- ---------------------------------------------------------------------------
-- reveal.js
-- ---------------------------------------------------------------------------

local function html_slot_div(el)
  local kind = slot_kind(el)
  if not kind then
    return nil
  end
  local label, ratio = slot_info(el, kind)
  strip_slot_attrs(el)
  if not el.classes:includes("slot") then
    el.classes:insert("slot")
  end
  local style = el.attributes["style"]
  local prefix = (style and style ~= "") and (style:gsub(";?%s*$", "; ")) or ""
  el.attributes["style"] = prefix .. string.format("--slot-aspect: %.4f;", ratio)
  local content = pandoc.Blocks({ pandoc.Div(pandoc.Plain(pandoc.Str(label)), pandoc.Attr("", { "slot-label" })) })
  if #el.content > 0 then
    content:insert(pandoc.Div(el.content, pandoc.Attr("", { "slot-text" })))
  end
  el.content = content
  return el
end

local function html_slot_span(el)
  local kind = slot_kind(el)
  if not kind then
    return nil
  end
  local label = el.attributes["label"] or SLOT_LABELS[kind]
  strip_slot_attrs(el)
  if not el.classes:includes("slot") then
    el.classes:insert("slot")
  end
  local content = pandoc.Inlines({ pandoc.Span(pandoc.Str(label), pandoc.Attr("", { "slot-label" })) })
  if #el.content > 0 then
    content:insert(pandoc.Span(el.content, pandoc.Attr("", { "slot-text" })))
  end
  el.content = content
  return el
end

local function asset(name)
  local file = quarto.utils.resolve_path("assets/" .. name)
  local doc_dir = pandoc.path.directory(quarto.doc.input_file)
  return pandoc.path.make_relative(file, doc_dir, true)
end

local FRAME = '<div class="w-frame" aria-hidden="true"><span class="w-logo">LOGO</span>'
  .. '<span class="w-footer">Footer text</span></div>'
  .. "<script>(function(){var f=document.querySelector('.w-frame'),s=document.querySelector('.reveal .slides');"
  .. "if(f&&s)s.appendChild(f);})();</script>"

local HERO = "#E9E9E9"
local CONTENT = "#FFFFFF"

local function revealjs_frame()
  local slide_level = tonumber(PANDOC_WRITER_OPTIONS.slide_level) or 2
  return {
    Header = function(h)
      if h.level > slide_level then
        return nil
      end
      local attrs = h.attributes
      local hero = h.level < slide_level or h.classes:includes("inverse")
      if hero then
        attrs["state"] = ((attrs["state"] and attrs["state"] ~= "") and (attrs["state"] .. " ") or "") .. "w-hero"
      end
      if not (attrs["background-image"] or attrs["background-color"] or attrs["background-iframe"]
          or attrs["background-video"] or attrs["background-gradient"]) then
        attrs["background-color"] = hero and HERO or CONTENT
      end
      return h
    end,
    Pandoc = function(doc)
      quarto.doc.include_text("after-body", FRAME)
      return doc
    end,
  }
end

-- ---------------------------------------------------------------------------
-- pptx
-- ---------------------------------------------------------------------------

local function nearest_image(ratio, raw)
  local best, best_distance = SLOT_IMAGES[1], math.huge
  for _, image in ipairs(SLOT_IMAGES) do
    local distance = math.abs(math.log(ratio / image.ratio))
    if distance < best_distance then
      best, best_distance = image, distance
    end
  end
  if raw and best_distance > 0.02 then
    warn(string.format("wireframe: no %s placeholder picture for pptx; using %s", raw, best.label))
  end
  return best
end

local function pptx_slot_div(el)
  local kind = slot_kind(el)
  if not kind then
    return nil
  end
  local label, ratio, raw = slot_info(el, kind)
  local image = nearest_image(ratio, raw)
  local caption = pandoc.Inlines({ pandoc.Str("[" .. label .. "]") })
  local text = pandoc.utils.stringify(el.content)
  if text ~= "" then
    caption:insert(pandoc.Space())
    caption:extend(pandoc.utils.blocks_to_inlines(el.content))
  end
  local img = pandoc.Image(caption, asset("slot-" .. image.name .. ".png"))
  return pandoc.Figure(pandoc.Plain({ img }), { long = { pandoc.Plain(caption) } })
end

local function pptx_slot_span(el)
  local kind = slot_kind(el)
  if not kind then
    return nil
  end
  local label = el.attributes["label"] or SLOT_LABELS[kind]
  local text = pandoc.utils.stringify(el.content)
  return pandoc.Str("[" .. label .. (text ~= "" and (": " .. text) or "") .. "]")
end

-- ---------------------------------------------------------------------------

local filters = {}
local function extend(list)
  for _, f in ipairs(list) do
    table.insert(filters, f)
  end
end

if quarto.doc.is_format("pptx") then
  -- Slots first: they become figures, which the grid and column logic then place.
  table.insert(filters, { Div = pptx_slot_div, Span = pptx_slot_span })
  extend(components.pptx)
elseif quarto.doc.is_format("revealjs") then
  table.insert(filters, { Div = html_slot_div, Span = html_slot_span })
  extend(components.html)
  table.insert(filters, revealjs_frame())
elseif quarto.doc.is_format("html") then
  table.insert(filters, { Div = html_slot_div, Span = html_slot_span })
  extend(components.html)
end
return filters
