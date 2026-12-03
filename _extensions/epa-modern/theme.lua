--- theme.lua: resolve the `epa-modern:` YAML block into concrete colours, fonts and options.
---
--- Shared by the render filter (epa-modern.lua) and the PowerPoint recolour tool
--- (pptx-theme.lua, run with `quarto pandoc lua`), so both outputs use identical values. It
--- needs only pandoc's Lua API: no `quarto` global, since the tool runs outside Quarto.
---
--- resolve(meta_value, warn) takes the raw `epa-modern` metadata value (or nil) and a
--- `warn(message)` function, and returns a table:
---   colors   hex strings (#RRGGBB) for every role, including derived ones
---   fonts    heading, body, code (names), css (CSS stacks per role), bundled (set of
---            bundled font ids to embed), web (set of Google Fonts families), google, pptx
---   options  preset, hero, hero_image, content_image, title_style, logo, footer, radius,
---            shadow, section_numbers
---   stamp    short hash of everything the pptx reference doc depends on

local M = {}

-- ---------------------------------------------------------------------------
-- Presets. Each sets the base roles; anything missing is derived below.
-- ---------------------------------------------------------------------------
M.DEFAULT_PRESET = "forest"

M.PRESETS = {
  -- EPA dark green on white: the default, close to the `epa` and `epa-clean` themes.
  forest = {
    primary = "#00673E", secondary = "#0B6E99", accent = "#E7A33E",
    background = "#FFFFFF", text = "#13241B", hero = "#00673E", ["hero-end"] = "#004D47",
    logo = "#00673E",
  },
  -- Office of Water blues with an EPA green second colour.
  water = {
    primary = "#0B5E8E", secondary = "#00673E", accent = "#F2A541",
    background = "#FFFFFF", text = "#0F2233", hero = "#0B4F7A", ["hero-end"] = "#0E7490",
  },
  -- Neutral blue-grey for technical or internal decks.
  slate = {
    primary = "#334E68", secondary = "#00673E", accent = "#D9822B",
    background = "#F7F8FA", text = "#1F2933", hero = "#243B53", ["hero-end"] = "#334E68",
  },
  -- Warm earth tones.
  sunrise = {
    primary = "#A8431D", secondary = "#00673E", accent = "#E7A33E",
    background = "#FFFCF7", text = "#2B1D14", hero = "#7A2E12", ["hero-end"] = "#A8431D",
  },
  -- Dark content slides with a green field for titles and sections.
  night = {
    primary = "#5CC58A", secondary = "#6FB7D9", accent = "#F2B84B",
    background = "#0F1A15", text = "#E6EFEA", hero = "#00673E", ["hero-end"] = "#0B3D2C",
    surface = "#18271F",
  },
}

-- Colour roles a deck may set under `colors:`.
M.COLOR_KEYS = {
  "primary", "secondary", "accent", "background", "surface", "text", "muted", "rule",
  "hero", "hero-end", "hero-text", "logo", "logo-hero",
}

local OPTION_KEYS = {
  preset = true, colors = true, hero = true, ["hero-image"] = true, ["content-image"] = true,
  ["title-style"] = true, fonts = true, logo = true, footer = true, radius = true,
  shadow = true, ["section-numbers"] = true,
}

local CHOICES = {
  hero = { solid = true, gradient = true, image = true },
  ["title-style"] = { rule = true, band = true, plain = true },
  shadow = { soft = true, none = true },
}

M.DEFAULT_FONTS = {
  heading = "Public Sans",
  body = "Public Sans",
  code = "JetBrains Mono",
  pptx = "Aptos",
}

-- Fonts a deck may name without `google: true`. Viewers cannot be assumed to have any font,
-- so every entry is either bundled with this extension (embedded in the reveal.js page, no
-- network needed) or installed with Microsoft Office, with a reveal.js fallback stack of
-- look-alike fonts for machines without Office. `bundled` names the files in fonts/;
-- `office` marks fonts PowerPoint can use (a .pptx cannot embed fonts).
M.FONTS = {
  ["Public Sans"] = { bundled = "public-sans", stack = 'system-ui, -apple-system, "Segoe UI", Roboto, Arial, sans-serif' },
  ["JetBrains Mono"] = { bundled = "jetbrains-mono", mono = true, stack = 'Consolas, Menlo, "DejaVu Sans Mono", monospace' },
  ["Aptos"] = { office = true, stack = '"Segoe UI", system-ui, -apple-system, Roboto, Arial, sans-serif' },
  ["Calibri"] = { office = true, stack = 'Carlito, "Segoe UI", system-ui, Arial, sans-serif' },
  ["Arial"] = { office = true, stack = '"Liberation Sans", Arimo, Helvetica, sans-serif' },
  ["Segoe UI"] = { office = true, stack = 'system-ui, -apple-system, Roboto, Arial, sans-serif' },
  ["Verdana"] = { office = true, stack = '"DejaVu Sans", sans-serif' },
  ["Tahoma"] = { office = true, stack = 'Verdana, "DejaVu Sans", sans-serif' },
  ["Georgia"] = { office = true, stack = 'Gelasio, "DejaVu Serif", serif' },
  ["Cambria"] = { office = true, stack = 'Caladea, Georgia, serif' },
  ["Times New Roman"] = { office = true, stack = '"Liberation Serif", Tinos, Times, serif' },
  ["Consolas"] = { office = true, mono = true, stack = 'Menlo, "DejaVu Sans Mono", monospace' },
  ["Courier New"] = { office = true, mono = true, stack = '"Liberation Mono", Cousine, Courier, monospace' },
}

--- The catalogue entry and canonical name for `name` (case-insensitive), or nil.
function M.find_font(name)
  local wanted = tostring(name):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  for canonical, entry in pairs(M.FONTS) do
    if canonical:lower() == wanted then
      return entry, canonical
    end
  end
  return nil
end

local function font_names(filter)
  local names = {}
  for name, entry in pairs(M.FONTS) do
    if filter(entry) then
      table.insert(names, name)
    end
  end
  table.sort(names)
  return table.concat(names, ", ")
end

-- ---------------------------------------------------------------------------
-- Colour maths
-- ---------------------------------------------------------------------------

--- "#abc", "abc", "#AABBCC" or "AABBCC" -> "#AABBCC"; anything else -> nil.
function M.normalize_hex(value)
  if type(value) ~= "string" then
    return nil
  end
  local hex = value:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^#", "")
  if hex:match("^%x%x%x$") then
    hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2)
  end
  if not hex:match("^%x%x%x%x%x%x$") then
    return nil
  end
  return "#" .. hex:upper()
end

local function rgb(hex)
  return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

local function to_hex(r, g, b)
  local function clamp(x)
    return math.max(0, math.min(255, math.floor(x + 0.5)))
  end
  return string.format("#%02X%02X%02X", clamp(r), clamp(g), clamp(b))
end

--- Mix `a` into `b`: weight 1 gives `a`, 0 gives `b`.
function M.mix(a, b, weight)
  local ar, ag, ab = rgb(a)
  local br, bg, bb = rgb(b)
  return to_hex(br + (ar - br) * weight, bg + (ag - bg) * weight, bb + (ab - bb) * weight)
end

function M.luminance(hex)
  local function channel(c)
    c = c / 255
    return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
  end
  local r, g, b = rgb(hex)
  return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
end

function M.contrast(a, b)
  local la, lb = M.luminance(a), M.luminance(b)
  if la < lb then
    la, lb = lb, la
  end
  return (la + 0.05) / (lb + 0.05)
end

--- The first candidate with at least `minimum` contrast on `bg`, else the best one.
local function readable(bg, candidates, minimum)
  local best, best_ratio = candidates[1], 0
  for _, c in ipairs(candidates) do
    local ratio = M.contrast(c, bg)
    if ratio >= minimum then
      return c
    end
    if ratio > best_ratio then
      best, best_ratio = c, ratio
    end
  end
  return best
end

function M.is_dark(hex)
  return M.luminance(hex) < 0.18
end

-- ---------------------------------------------------------------------------
-- Metadata -> plain Lua values
-- ---------------------------------------------------------------------------

--- Convert a pandoc metadata value to plain Lua (strings, booleans, tables).
local function plain(value)
  local kind = pandoc.utils.type(value)
  if kind == "boolean" or kind == "string" or kind == "number" or kind == "nil" then
    return value
  end
  if kind == "Inlines" or kind == "Blocks" or kind == "Inline" or kind == "Block" then
    return pandoc.utils.stringify(value)
  end
  if kind == "List" then
    local out = {}
    for i, item in ipairs(value) do
      out[i] = plain(item)
    end
    return out
  end
  if kind == "table" then
    local out = {}
    for k, item in pairs(value) do
      out[k] = plain(item)
    end
    return out
  end
  return pandoc.utils.stringify(value)
end
M.plain = plain

local function is_true(value, default)
  if value == nil then
    return default
  end
  if type(value) == "boolean" then
    return value
  end
  local s = tostring(value):lower()
  return not (s == "false" or s == "no" or s == "off" or s == "0")
end

-- ---------------------------------------------------------------------------
-- Resolve
-- ---------------------------------------------------------------------------

function M.resolve(meta_value, warn)
  warn = warn or function() end
  local cfg = plain(meta_value) or {}
  if type(cfg) ~= "table" then
    warn("epa-modern: expected a map of options, got '" .. tostring(cfg) .. "'; using defaults")
    cfg = {}
  end
  for key in pairs(cfg) do
    if not OPTION_KEYS[key] then
      warn("epa-modern: unknown option '" .. tostring(key) .. "' (ignored)")
    end
  end

  local preset_name = cfg.preset and tostring(cfg.preset) or M.DEFAULT_PRESET
  local preset = M.PRESETS[preset_name]
  if not preset then
    local names = {}
    for name in pairs(M.PRESETS) do
      table.insert(names, name)
    end
    table.sort(names)
    warn(string.format("epa-modern: unknown preset '%s'; use one of %s. Using '%s'.",
      preset_name, table.concat(names, ", "), M.DEFAULT_PRESET))
    preset_name = M.DEFAULT_PRESET
    preset = M.PRESETS[preset_name]
  end

  -- Colours given in YAML. `primary: #00673E` without quotes is a YAML comment, which leaves
  -- the key empty: catch that explicitly, because it fails silently otherwise.
  local given = {}
  local known = {}
  for _, key in ipairs(M.COLOR_KEYS) do
    known[key] = true
  end
  local colors_cfg = cfg.colors
  if colors_cfg ~= nil and type(colors_cfg) ~= "table" then
    warn("epa-modern: `colors` must be a map of role: \"#RRGGBB\" (ignored)")
    colors_cfg = {}
  end
  for key, value in pairs(colors_cfg or {}) do
    if not known[key] then
      warn("epa-modern: unknown colour role '" .. tostring(key) .. "' (ignored)")
    else
      local hex = M.normalize_hex(value)
      if hex then
        given[key] = hex
      elseif value == nil or value == "" or (type(value) == "table" and next(value) == nil) then
        warn(string.format("epa-modern: colour '%s' is empty. Quote hex colours in YAML: "
          .. "%s: \"#00673E\" (a bare # starts a comment).", key, key))
      else
        warn(string.format("epa-modern: colour '%s' = '%s' is not a hex colour like \"#00673E\" "
          .. "(ignored)", key, tostring(value)))
      end
    end
  end

  local function pick(key)
    return given[key] or preset[key]
  end

  local c = {}
  c.primary = pick("primary")
  c.secondary = pick("secondary")
  c.accent = pick("accent")
  c.background = pick("background")
  c.text = pick("text")
  c.hero = given.hero or preset.hero or c.primary
  -- A custom hero without a custom gradient end gets a darker shade of itself, not the
  -- preset's end colour.
  c["hero-end"] = given["hero-end"] or (given.hero and M.mix(c.hero, "#000000", 0.7))
    or preset["hero-end"] or M.mix(c.hero, "#000000", 0.7)
  c.surface = pick("surface") or M.mix(c.primary, c.background, 0.07)
  c.rule = pick("rule") or M.mix(c.text, c.background, 0.16)
  c.muted = pick("muted") or M.mix(c.text, c.background, 0.70)
  c["hero-text"] = pick("hero-text") or readable(c.hero, { "#FFFFFF", c.text, "#000000" }, 4.5)
  c["hero-muted"] = M.mix(c["hero-text"], c.hero, 0.80)
  -- Text on a primary or secondary fill (pills, flow stages, ladder bars).
  c["on-primary"] = readable(c.primary, { "#FFFFFF", c.text, "#000000" }, 4.5)
  c["on-secondary"] = readable(c.secondary, { "#FFFFFF", c.text, "#000000" }, 4.5)
  c["on-accent"] = readable(c.accent, { c.text, "#000000", "#FFFFFF" }, 4.5)
  -- Titles and numbers in `primary` only where it reads on the background.
  c.strong = readable(c.background, { c.primary, c.text }, 3)
  c.logo = pick("logo") or readable(c.background, { c.text }, 3)
  c["logo-hero"] = pick("logo-hero") or c["hero-text"]
  -- Code blocks stay light even on dark slides: pandoc's syntax colours are dark-on-light.
  c["code-bg"] = M.is_dark(c.background) and "#F3F5F4" or M.mix(c.text, c.background, 0.04)
  c["code-text"] = M.is_dark(c.background) and "#13241B" or c.text
  c.console = M.is_dark(c.background) and M.mix("#000000", c.background, 0.35)
    or M.mix(c.text, "#000000", 0.55)
  -- Ladder: a five-step ramp from primary toward the surface.
  for i = 1, 5 do
    c["ramp-" .. i] = M.mix(c.primary, c.surface, 1 - (i - 1) * 0.2)
    c["on-ramp-" .. i] = readable(c["ramp-" .. i], { "#FFFFFF", c.text, "#000000" }, 4.5)
  end

  -- Contrast checks (WCAG AA for body text: 4.5:1).
  local function check(fg, bg, what, minimum)
    local ratio = M.contrast(c[fg], c[bg])
    if ratio < minimum then
      warn(string.format("epa-modern: %s %s on %s %s has contrast %.1f:1 (needs %.1f:1)",
        what, c[fg], bg, c[bg], ratio, minimum))
    end
  end
  check("text", "background", "text", 4.5)
  check("muted", "background", "muted text", 4.5)
  check("hero-text", "hero", "hero text", 4.5)
  check("text", "surface", "text", 4.5)

  -- Fonts. Only catalogue fonts unless `google: true`; anything else warns and falls back,
  -- because an unknown font fails silently for whoever opens the deck.
  local fonts_cfg = cfg.fonts
  if fonts_cfg ~= nil and type(fonts_cfg) ~= "table" then
    warn("epa-modern: `fonts` must be a map (heading, body, code, pptx, google); using defaults")
    fonts_cfg = {}
  end
  fonts_cfg = fonts_cfg or {}
  for key in pairs(fonts_cfg) do
    if not ({ heading = true, body = true, code = true, pptx = true, google = true })[key] then
      warn("epa-modern: unknown fonts option '" .. tostring(key) .. "' (ignored)")
    end
  end
  local google = is_true(fonts_cfg.google, false)
  local fonts = { google = google, css = {}, bundled = {}, web = {} }

  --- A font setting as a trimmed name with single inner spaces, or nil if unset or blank.
  local function font_setting(key)
    local value = fonts_cfg[key]
    if value == nil or type(value) == "table" then
      return nil
    end
    value = tostring(value):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    return value ~= "" and value or nil
  end

  local warned = {}
  local function pick_font(role, default)
    local value = font_setting(role) or (role == "heading" and font_setting("body")) or default
    local entry, canonical = M.find_font(value)
    if entry then
      return canonical, entry
    end
    if google and value:match("^[%w %-]+$") then
      return value, nil
    end
    if warned[value] then
      return default, M.FONTS[default]
    end
    warned[value] = true
    if google then
      warn(string.format("epa-modern: font '%s' is not a Google Fonts family name (letters, digits, "
        .. "spaces and hyphens only); using %s.", value, default))
      return default, M.FONTS[default]
    end
    warn(string.format("epa-modern: font '%s' is not bundled or installed with Office, so most "
      .. "viewers would not see it; using %s. Choose one of: %s. Or set `google: true` under "
      .. "`fonts:` to load any Google Fonts family (the deck then needs internet when shown).",
      value, default, font_names(function() return true end)))
    return default, M.FONTS[default]
  end

  for _, role in ipairs({ "heading", "body", "code" }) do
    local name, entry = pick_font(role, M.DEFAULT_FONTS[role])
    fonts[role] = name
    local fallback = entry and entry.stack
      or (role == "code" and M.FONTS["JetBrains Mono"].stack or M.FONTS["Public Sans"].stack)
    fonts.css[role] = '"' .. name:gsub('"', "") .. '", ' .. fallback
    if entry and entry.bundled then
      fonts.bundled[entry.bundled] = true
    elseif not entry then
      fonts.web[name] = true
    end
  end

  -- Pandoc's .pptx carries no fonts: only Office fonts, so every machine shows the same deck.
  local pptx = font_setting("pptx") or M.DEFAULT_FONTS.pptx
  local pptx_entry, pptx_name = M.find_font(pptx)
  if not (pptx_entry and pptx_entry.office and not pptx_entry.mono) then
    warn(string.format("epa-modern: fonts: pptx: '%s' is not a text font installed with Office; "
      .. "using %s. Choose one of: %s.", pptx, M.DEFAULT_FONTS.pptx,
      font_names(function(e) return e.office and not e.mono end)))
    pptx_name = M.DEFAULT_FONTS.pptx
  end
  fonts.pptx = pptx_name

  -- Options
  local function choice(key, default)
    local value = cfg[key]
    if value == nil then
      return default
    end
    value = tostring(value)
    if not CHOICES[key][value] then
      local names = {}
      for name in pairs(CHOICES[key]) do
        table.insert(names, name)
      end
      table.sort(names)
      warn(string.format("epa-modern: %s: '%s' is not one of %s; using '%s'",
        key, value, table.concat(names, ", "), default))
      return default
    end
    return value
  end

  local options = {
    preset = preset_name,
    hero = choice("hero", "gradient"),
    hero_image = cfg["hero-image"] and tostring(cfg["hero-image"]) or nil,
    content_image = cfg["content-image"] and tostring(cfg["content-image"]) or nil,
    title_style = choice("title-style", "rule"),
    logo = cfg.logo == nil and "epa" or (cfg.logo == false and "none" or tostring(cfg.logo)),
    footer = cfg.footer == nil and "Office of Water"
      or (cfg.footer == false and "" or tostring(cfg.footer)),
    radius = tonumber(cfg.radius) or 14,
    shadow = choice("shadow", "soft"),
    section_numbers = is_true(cfg["section-numbers"], true),
  }
  if options.hero == "image" and not options.hero_image then
    warn("epa-modern: hero: image needs `hero-image: path/to/image`; using gradient")
    options.hero = "gradient"
  end

  -- What the PowerPoint reference doc depends on. Keep this list in step with
  -- pptx-theme.lua; the render filter compares it with the stamp in the reference doc.
  local stamp_parts = {
    "v2", c.text, c.background, c.hero, c["hero-text"], c.primary, c.secondary, c.accent,
    c.surface, c.muted, c.rule, c.logo, c["logo-hero"], fonts.pptx,
    options.logo, options.footer,
  }
  local stamp = pandoc.utils.sha1(table.concat(stamp_parts, "|")):sub(1, 12)

  return { colors = c, fonts = fonts, options = options, stamp = stamp }
end

return M
