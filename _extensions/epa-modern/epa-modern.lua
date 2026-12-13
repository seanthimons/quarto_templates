--- epa-modern.lua: the parametric EPA format.
---
--- Resolves the deck's `epa-modern:` YAML block with theme.lua, then:
--- * reveal.js: writes every colour, font and option as CSS custom properties (and the
---   reveal.js `--r-*` variables, so reveal's own link, heading and selection colours follow),
---   embeds the bundled fonts (Google Fonts only with `fonts: google: true`), adds the frame (logo, footer), and sets each slide's reveal background:
---   content slides get `background`, the title slide, `# Section` slides and `{.inverse}`
---   slides get the hero field (solid, gradient or image) and `data-state="m-hero"`, which
---   the stylesheet keys on. `# Section` titles get a "01" number unless
---   `section-numbers: false`.
--- * pptx: warns when the reference doc was not written for this theme by pptx-theme.lua.
--- * html (papers): the same CSS variables and bundled fonts, plus a logo/footer header bar.
--- * typst (papers): writes `#let m-theme = (...)` and epa-paper.typ into the header;
---   typst-show.typ applies epa-paper() to the document.
--- * html and typst drop `::: notes` (speaker notes belong to the deck).
--- * all: the grid and layout logic in components.lua.

EPA_MODERN_DIR = pandoc.path.directory(quarto.utils.resolve_path("theme.lua"))
local components = dofile(quarto.utils.resolve_path("components.lua"))
local theme_mod = dofile(quarto.utils.resolve_path("theme.lua"))
local pptx_tool = dofile(quarto.utils.resolve_path("pptx-theme.lua"))

local theme -- set by the first pass

local function warn(message)
  quarto.log.warning("[epa] " .. message)
end

local function doc_dir()
  return pandoc.path.directory(quarto.doc.input_file)
end

--- A file inside this extension, as a path relative to the deck.
local function ext_relative(name)
  return pandoc.path.make_relative(quarto.utils.resolve_path(name), doc_dir(), true)
end

local function read_file(path)
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local data = f:read("a")
  f:close()
  return data
end

local function resolve_theme(meta)
  theme = theme_mod.resolve(meta["epa-modern"], warn)
end

-- ---------------------------------------------------------------------------
-- reveal.js
-- ---------------------------------------------------------------------------

-- Bundled font files (fonts/, SIL Open Font License) by the id theme.lua uses.
local BUNDLED_FONTS = {
  ["public-sans"] = {
    { family = "Public Sans", style = "normal", weight = "100 900", file = "public-sans-latin-wght-normal.woff2" },
    { family = "Public Sans", style = "italic", weight = "100 900", file = "public-sans-latin-wght-italic.woff2" },
  },
  ["jetbrains-mono"] = {
    { family = "JetBrains Mono", style = "normal", weight = "100 800", file = "jetbrains-mono-latin-wght-normal.woff2" },
  },
}

local function css_variables()
  local c, f, o = theme.colors, theme.fonts, theme.options
  local lines = { ":root {" }
  local names = {}
  for name in pairs(c) do
    table.insert(names, name)
  end
  table.sort(names)
  for _, name in ipairs(names) do
    table.insert(lines, string.format("  --m-%s: %s;", name, c[name]))
  end
  local heading, body, code = f.css.heading, f.css.body, f.css.code
  local band = o.title_style == "band"
  for _, decl in ipairs({
    "--m-font-heading: " .. heading, "--m-font-body: " .. body, "--m-font-code: " .. code,
    "--m-radius: " .. o.radius .. "px",
    "--m-shadow: " .. (o.shadow == "soft" and "0 10px 30px rgba(0, 0, 0, .10), 0 2px 6px rgba(0, 0, 0, .06)" or "none"),
    "--m-rule-display: " .. (o.title_style == "rule" and "block" or "none"),
    "--m-band: " .. (band and c.hero or "transparent"),
    "--m-band-text: " .. (band and c["hero-text"] or c.text),
    "--m-band-pad: " .. (band and "36px" or "0px"),
    -- reveal.js theme variables, so reveal's own rules follow the theme.
    "--r-background-color: " .. c.background, "--r-main-color: " .. c.text,
    "--r-heading-color: " .. c.text, "--r-link-color: " .. c.strong,
    "--r-link-color-hover: " .. c.strong, "--r-link-color-dark: " .. c.strong,
    "--r-selection-background-color: " .. c.primary, "--r-selection-color: " .. c["on-primary"],
    "--r-main-font: " .. body, "--r-heading-font: " .. heading, "--r-code-font: " .. code,
    "--r-block-code-font: " .. code, "--r-inline-code-font: " .. code,
  }) do
    table.insert(lines, "  " .. decl .. ";")
  end
  table.insert(lines, "}")
  return table.concat(lines, "\n")
end

--- @font-face rules for the bundled fonts the theme uses, embedded as data URIs: the deck
--- needs no network and no font installed, and works as a single self-contained file.
local function bundled_font_faces()
  local rules = {}
  local ids = {}
  for id in pairs(theme.fonts.bundled) do
    table.insert(ids, id)
  end
  table.sort(ids)
  for _, id in ipairs(ids) do
    for _, face in ipairs(BUNDLED_FONTS[id] or {}) do
      local data = read_file(quarto.utils.resolve_path("fonts/" .. face.file))
      if data then
        table.insert(rules, string.format(
          '@font-face { font-family: "%s"; font-style: %s; font-weight: %s; font-display: block; '
          .. 'src: url(data:font/woff2;base64,%s) format("woff2"); }',
          face.family, face.style, face.weight, quarto.base64.encode(data)))
      else
        warn("epa-modern: bundled font file fonts/" .. face.file .. " is missing; reinstall the extension")
      end
    end
  end
  return table.concat(rules, "\n")
end

--- Google Fonts stylesheets, only for families a deck opted into with `fonts: google: true`.
local function google_fonts()
  local families = {}
  for name in pairs(theme.fonts.web) do
    table.insert(families, name)
  end
  table.sort(families)
  local links = {}
  -- Google rejects a whole request when a family lacks a requested weight, so each family gets
  -- a plain request (regular weight, always served) and a separate bold one, which fails
  -- harmlessly for single-weight families (the browser then synthesises bold).
  for _, name in ipairs(families) do
    local family = name:gsub("[^%w ]", function(ch)
      return string.format("%%%02X", ch:byte())
    end):gsub(" ", "+")
    for _, axis in ipairs({ "", ":wght@700" }) do
      table.insert(links, string.format(
        '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=%s%s&amp;display=swap">',
        family, axis))
    end
  end
  return table.concat(links, "\n")
end

local MIME = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif",
  svg = "image/svg+xml", webp = "image/webp" }

local function logo_html()
  local logo = theme.options.logo
  if logo == "none" then
    return ""
  end
  if logo == "epa" then
    local svg = read_file(quarto.utils.resolve_path("assets/epa-mark.svg"))
    return '<span class="m-logo m-logo-mark">' .. (svg or ""):gsub("%s+$", "") .. "</span>"
  end
  local path = pandoc.path.is_absolute(logo) and logo or pandoc.path.join({ doc_dir(), logo })
  local data = read_file(path)
  local ext = (logo:match("%.(%w+)$") or ""):lower()
  if not data or not MIME[ext] then
    warn("epa-modern: logo '" .. logo .. "' is not a readable image (png, jpg, svg, gif, webp)")
    return ""
  end
  return string.format('<span class="m-logo m-logo-image"><img src="data:%s;base64,%s" alt=""></span>',
    MIME[ext], quarto.base64.encode(data))
end

local function frame_html()
  local footer = theme.options.footer
  return '<div class="m-frame" aria-hidden="true">' .. logo_html()
    .. (footer ~= "" and ('<span class="m-footer">' .. pptx_tool.xml_escape(footer) .. "</span>") or "")
    .. "</div>"
    -- Move the frame into the slide box so it scales with the slides.
    .. "<script>(function(){var f=document.querySelector('.m-frame'),s=document.querySelector('.reveal .slides');"
    .. "if(f&&s)s.appendChild(f);})();</script>"
end

--- Reveal background attributes for a hero field or a content slide.
local function backgrounds(hero)
  local c, o = theme.colors, theme.options
  if not hero then
    local attrs = { ["background-color"] = c.background }
    if o.content_image then
      attrs["background-image"] = o.content_image
      attrs["background-size"] = "cover"
    end
    return attrs
  end
  local attrs = { ["background-color"] = c.hero }
  if o.hero == "gradient" then
    attrs["background-gradient"] = string.format("linear-gradient(135deg, %s 0%%, %s 100%%)", c.hero, c["hero-end"])
  elseif o.hero == "image" then
    -- reveal draws the image over background-color; the opacity lets the hero colour tint it.
    attrs["background-image"] = o.hero_image
    attrs["background-size"] = "cover"
    attrs["background-opacity"] = "0.35"
  end
  return attrs
end

local function add_state(existing, state)
  if existing and existing ~= "" then
    return existing .. " " .. state
  end
  return state
end

local function revealjs_meta(meta)
  quarto.doc.include_text("in-header", google_fonts() .. "\n<style>\n" .. bundled_font_faces() .. "\n"
    .. css_variables() .. "\n</style>")
  quarto.doc.include_text("after-body", frame_html())

  -- The title slide is built from metadata, not from a heading: set its background here.
  local attrs = meta["title-slide-attributes"] or pandoc.MetaMap({})
  local function has(key)
    return attrs[key] ~= nil
  end
  if not (has("data-background-color") or has("data-background-image") or has("data-background-gradient")) then
    for key, value in pairs(backgrounds(true)) do
      attrs["data-" .. key] = pandoc.MetaString(value)
    end
  end
  local state = has("data-state") and pandoc.utils.stringify(attrs["data-state"]) or nil
  attrs["data-state"] = pandoc.MetaString(add_state(state, "m-hero m-title"))
  meta["title-slide-attributes"] = attrs
  return meta
end

local function revealjs_headers()
  local slide_level = tonumber(PANDOC_WRITER_OPTIONS.slide_level) or 2
  local section = 0
  return {
    Header = function(h)
      if h.level > slide_level then
        return nil
      end
      local attrs = h.attributes
      local hero = h.level < slide_level or h.classes:includes("inverse")
      if hero then
        attrs["state"] = add_state(attrs["state"], "m-hero")
      end
      if h.level < slide_level and theme.options.section_numbers then
        section = section + 1
        h.content:insert(1, pandoc.Span(string.format("%02d", section), pandoc.Attr("", { "m-secnum" })))
      end
      if not (attrs["background-image"] or attrs["background-color"] or attrs["background-iframe"]
          or attrs["background-video"] or attrs["background-gradient"]) then
        for key, value in pairs(backgrounds(hero)) do
          attrs[key] = value
        end
      end
      return h
    end,
  }
end

-- ---------------------------------------------------------------------------
-- pptx
-- ---------------------------------------------------------------------------

--- Warn when the reference doc's stamp does not match this deck's theme.
local function pptx_check_reference()
  local ref = PANDOC_WRITER_OPTIONS.reference_doc
  if not ref then
    return
  end
  local data = read_file(ref)
  if not data and not pandoc.path.is_absolute(ref) then
    data = read_file(pandoc.path.join({ doc_dir(), ref }))
  end
  if not data then
    return
  end
  local stamp = pptx_tool.read_stamp(data)
  if stamp == theme.stamp then
    return
  end
  local deck = pandoc.path.filename(quarto.doc.input_file)
  warn(string.format("epa-modern: the pptx reference doc (%s) was not made for this deck's "
    .. "epa-modern theme, so PowerPoint colours, fonts, logo or footer will not match. Run "
    .. "`quarto pandoc lua %s %s` in the deck's folder, then set `reference-doc: %s-theme.pptx` "
    .. "under `epa-modern-pptx:`.", pandoc.path.filename(ref), ext_relative("pptx-theme.lua"),
    deck, pandoc.path.split_extension(deck)))
end

-- ---------------------------------------------------------------------------
-- Papers (html, typst)
-- ---------------------------------------------------------------------------

local drop_notes = {
  Div = function(el)
    if el.classes:includes("notes") then
      return {}
    end
  end,
}

local function html_doc_meta()
  quarto.doc.include_text("in-header", google_fonts() .. "\n<style>\n" .. bundled_font_faces() .. "\n"
    .. css_variables() .. "\n</style>")
  local footer = theme.options.footer
  quarto.doc.include_text("before-body", '<div class="m-doc-bar" aria-hidden="true">' .. logo_html()
    .. (footer ~= "" and ('<span class="m-footer">' .. pptx_tool.xml_escape(footer) .. "</span>") or "")
    .. "</div>")
end

local function typst_string(s)
  local escaped = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r?\n", "\\n")
  return '"' .. escaped .. '"'
end

--- The EPA mark recoloured, or the deck's own logo, as a Typst image expression.
local typst_logo_warned = false
local function typst_logo(color)
  local logo = theme.options.logo
  if logo == "none" then
    return "none"
  end
  if logo == "epa" then
    local svg = read_file(quarto.utils.resolve_path("assets/epa-mark.svg")) or ""
    svg = svg:gsub("currentColor", color)
    return "image(bytes(" .. typst_string(svg) .. '), format: "svg", height: 100%)'
  end
  -- Typst resolves the path from the generated .typ file, which sits next to the document, and
  -- refuses absolute paths and paths outside the project root.
  if pandoc.path.is_absolute(logo) or ("/" .. logo:gsub("\\", "/") .. "/"):find("/%.%./") or not read_file(pandoc.path.join({ doc_dir(), logo })) then
    if not typst_logo_warned then -- called for logo and logo-hero: warn once
      typst_logo_warned = true
      warn("epa-modern: logo '" .. logo .. "' is not a readable file under the document's folder; the PDF shows no logo")
    end
    return "none"
  end
  return "image(" .. typst_string(logo) .. ", height: 100%)"
end

local function typst_meta()
  local c, f, o = theme.colors, theme.fonts, theme.options
  local names = {}
  for name in pairs(c) do
    table.insert(names, name)
  end
  table.sort(names)
  local lines = { "#let m-theme = (" }
  for _, name in ipairs(names) do
    table.insert(lines, string.format('  %s: rgb("%s"),', name, c[name]))
  end
  -- A font Typst cannot find falls back to the bundled one (fonts/ttf).
  table.insert(lines, string.format("  font-body: (%s, \"Public Sans\"),", typst_string(f.body)))
  table.insert(lines, string.format("  font-heading: (%s, \"Public Sans\"),", typst_string(f.heading)))
  table.insert(lines, string.format("  font-code: (%s, \"JetBrains Mono\"),", typst_string(f.code)))
  table.insert(lines, string.format("  radius: %.1fpt,", o.radius * 0.4))
  table.insert(lines, "  footer: " .. typst_string(o.footer) .. ",")
  table.insert(lines, "  logo-image: " .. typst_logo(c.logo) .. ",")
  table.insert(lines, "  logo-hero-image: " .. typst_logo(c["logo-hero"]) .. ",")
  table.insert(lines, ")")
  local paper = read_file(quarto.utils.resolve_path("epa-paper.typ"))
  if not paper then
    warn("epa-modern: epa-paper.typ is missing; reinstall the extension")
    paper = ""
  end
  quarto.doc.include_text("in-header", table.concat(lines, "\n") .. "\n\n" .. paper)
end

-- ---------------------------------------------------------------------------

local filters = { { Meta = resolve_theme } }
local function extend(list)
  for _, f in ipairs(list) do
    table.insert(filters, f)
  end
end

if quarto.doc.is_format("pptx") then
  table.insert(filters, { Pandoc = function() pptx_check_reference() end })
  extend(components.pptx)
elseif quarto.doc.is_format("revealjs") then
  extend(components.html)
  table.insert(filters, revealjs_headers())
  table.insert(filters, { Meta = revealjs_meta })
elseif quarto.doc.is_format("html") then
  table.insert(filters, drop_notes)
  extend(components.html)
  table.insert(filters, { Meta = html_doc_meta })
elseif quarto.doc.is_format("typst") then
  table.insert(filters, drop_notes)
  extend(components.typst)
  table.insert(filters, { Meta = typst_meta })
end
return filters
