--- pptx-theme.lua: write a PowerPoint reference doc in a deck's `epa-modern` colours.
---
---   quarto pandoc lua _extensions/epa-modern/pptx-theme.lua deck.qmd [out.pptx]
---
--- Reads the `epa-modern:` block from the deck's YAML front matter, resolves it with theme.lua
--- (the same code the render filter uses), and writes a copy of modern-reference.pptx with:
---   * the theme colour scheme: dk1 text, lt1 background, dk2 hero, lt2 hero text,
---     accent1 primary, accent2 secondary, accent3 accent, accent4 surface, accent5 muted,
---     accent6 rule. The master and layouts use only these scheme colours.
---   * the `fonts: pptx` font (default Aptos) as both theme fonts. A .pptx cannot embed fonts,
---     so only fonts installed with Office are accepted;
---   * the logo, recoloured (the EPA mark is a palette PNG, so recolouring rewrites only its
---     palette), replaced by your own PNG, or removed;
---   * the footer text;
---   * a stamp of the resolved theme in the colour scheme name, which the render filter
---     checks so a stale reference doc gets a warning.
--- Default output: <deck>-theme.pptx next to the deck. Then set, in the deck's YAML:
---   format:
---     epa-modern-pptx:
---       reference-doc: <deck>-theme.pptx
---
--- Limits: only the deck's own front matter is read (not _quarto.yml); a custom logo must be
--- a PNG.
---
--- Also loaded as a module by scripts/build-reference.lua (which builds the shipped reference
--- docs); then it only returns its functions.

local M = {}

-- Run as a script, `pandoc lua` sets arg[0] (PANDOC_SCRIPT_FILE is unset for the main script).
-- Loaded from a filter, PANDOC_SCRIPT_FILE is that filter. Callers that load this file from
-- another folder set EPA_MODERN_DIR to this extension's folder first.
local self_path = (arg and arg[0]) or PANDOC_SCRIPT_FILE or ""
local script_dir = EPA_MODERN_DIR or pandoc.path.directory(self_path)

local function warn(message)
  io.stderr:write("[epa] " .. message .. "\n")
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

local function write_file(path, data)
  local f = assert(io.open(path, "wb"))
  f:write(data)
  f:close()
end
M.read_file, M.write_file = read_file, write_file

-- ---------------------------------------------------------------------------
-- PNG helpers: CRC32, chunk walking, palette recolour
-- ---------------------------------------------------------------------------

local CRC_TABLE = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    if c & 1 == 1 then
      c = 0xEDB88320 ~ (c >> 1)
    else
      c = c >> 1
    end
  end
  CRC_TABLE[i] = c
end

local function crc32(s)
  local c = 0xFFFFFFFF
  for i = 1, #s do
    c = CRC_TABLE[(c ~ s:byte(i)) & 0xFF] ~ (c >> 8)
  end
  return c ~ 0xFFFFFFFF
end

local function png_chunk(kind, data)
  return string.pack(">I4", #data) .. kind .. data .. string.pack(">I4", crc32(kind .. data))
end

--- Width and height of a PNG, or nil if `data` is not a PNG.
function M.png_size(data)
  if not data or data:sub(1, 8) ~= "\137PNG\r\n\26\n" or data:sub(13, 16) ~= "IHDR" then
    return nil
  end
  return string.unpack(">I4I4", data, 17)
end

--- Recolour a palette PNG whose palette entries all share one colour (alpha lives in tRNS):
--- replace every palette entry with `hex`.
function M.recolor_png(data, hex)
  local r, g, b = tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
  local out, pos = { data:sub(1, 8) }, 9
  while pos <= #data do
    local len, kind = string.unpack(">I4c4", data, pos)
    local body = data:sub(pos + 8, pos + 7 + len)
    if kind == "PLTE" then
      table.insert(out, png_chunk("PLTE", string.char(r, g, b):rep(len // 3)))
    else
      table.insert(out, data:sub(pos, pos + 11 + len))
    end
    pos = pos + 12 + len
  end
  return table.concat(out)
end

-- A 1x1 fully transparent PNG, for `logo: none`.
M.EMPTY_PNG = "\137PNG\r\n\26\n" .. png_chunk("IHDR", string.pack(">I4I4BBBBB", 1, 1, 8, 6, 0, 0, 0))
  .. png_chunk("IDAT", "\120\1\1\5\0\250\255\0\0\0\0\0\0\5\0\1")
  .. png_chunk("IEND", "")

-- ---------------------------------------------------------------------------
-- XML helpers
-- ---------------------------------------------------------------------------

function M.xml_escape(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

--- Replace the first match of `pattern` (a Lua pattern) in `s` with `replacement` (as in
--- string.gsub: a string may use %1 captures, so escape any literal %). Errors if there is no
--- match, so a changed base file fails loudly instead of being half-edited.
function M.sub1(s, pattern, replacement, what)
  local out, n = s:gsub(pattern, replacement, 1)
  if n == 0 then
    error("pptx-theme: could not find " .. (what or pattern))
  end
  return out
end

local function srgb(hex)
  return '<a:srgbClr val="' .. hex:sub(2) .. '"/>'
end

--- The theme colour scheme for a resolved theme (see the header for the role mapping).
function M.color_scheme(c, name)
  return '<a:clrScheme name="' .. M.xml_escape(name) .. '">'
    .. "<a:dk1>" .. srgb(c.text) .. "</a:dk1>"
    .. "<a:lt1>" .. srgb(c.background) .. "</a:lt1>"
    .. "<a:dk2>" .. srgb(c.hero) .. "</a:dk2>"
    .. "<a:lt2>" .. srgb(c["hero-text"]) .. "</a:lt2>"
    .. "<a:accent1>" .. srgb(c.primary) .. "</a:accent1>"
    .. "<a:accent2>" .. srgb(c.secondary) .. "</a:accent2>"
    .. "<a:accent3>" .. srgb(c.accent) .. "</a:accent3>"
    .. "<a:accent4>" .. srgb(c.surface) .. "</a:accent4>"
    .. "<a:accent5>" .. srgb(c.muted) .. "</a:accent5>"
    .. "<a:accent6>" .. srgb(c.rule) .. "</a:accent6>"
    .. "<a:hlink>" .. srgb(c.primary) .. "</a:hlink>"
    .. "<a:folHlink>" .. srgb(c.secondary) .. "</a:folHlink>"
    .. "</a:clrScheme>"
end

--- Set the colour scheme and the major (heading) / minor (body) Latin fonts in theme1.xml.
function M.set_theme(theme_xml, colors, fonts, scheme_name)
  theme_xml = M.sub1(theme_xml, "<a:clrScheme.-</a:clrScheme>",
    M.color_scheme(colors, scheme_name), "theme colour scheme")
  theme_xml = M.sub1(theme_xml, '(<a:majorFont><a:latin typeface=")[^"]*(")',
    "%1" .. M.xml_escape(fonts.heading):gsub("%%", "%%%%") .. "%2", "major font")
  theme_xml = M.sub1(theme_xml, '(<a:minorFont><a:latin typeface=")[^"]*(")',
    "%1" .. M.xml_escape(fonts.body):gsub("%%", "%%%%") .. "%2", "minor font")
  return theme_xml
end

--- The stamp written into the colour scheme name, or nil.
function M.read_stamp(pptx_data)
  local ok, archive = pcall(pandoc.zip.Archive, pptx_data)
  if not ok then
    return nil
  end
  for _, entry in ipairs(archive.entries) do
    if entry.path == "ppt/theme/theme1.xml" then
      return entry:contents():match('<a:clrScheme name="epa%-modern ([%x]+)"')
    end
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- Apply a resolved theme to a reference doc
-- ---------------------------------------------------------------------------

local LOGO, LOGO_HERO = "ppt/media/image-epa-logo.png", "ppt/media/image-epa-logo-hero.png"
M.LOGO, M.LOGO_HERO = LOGO, LOGO_HERO

--- Resize every picture named `name` (in the master and layouts) to the logo's aspect ratio,
--- keeping its height.
local function fit_logo(xml, name, width, height)
  return (xml:gsub('(<p:pic><p:nvPicPr><p:cNvPr id="%d+" name="' .. name .. '"/>.-<a:ext )cx="%d+" cy="(%d+)"',
    function(prefix, cy)
      local cx = math.floor(tonumber(cy) * width / height + 0.5)
      return prefix .. 'cx="' .. cx .. '" cy="' .. cy .. '"'
    end))
end

--- `pptx_data`: the base reference doc. `theme`: theme.resolve() output. `deck_dir`: where a
--- custom logo path is resolved from. Returns the new pptx bytes.
function M.apply(pptx_data, theme, deck_dir)
  local c, fonts, opts = theme.colors, theme.fonts, theme.options
  local archive = pandoc.zip.Archive(pptx_data)

  local logo, logo_hero
  if opts.logo == "epa" then
    local mark = assert(read_file(pandoc.path.join({ script_dir, "assets", "epa-mark.png" })),
      "pptx-theme: assets/epa-mark.png is missing")
    logo, logo_hero = M.recolor_png(mark, c.logo), M.recolor_png(mark, c["logo-hero"])
  elseif opts.logo == "none" then
    logo, logo_hero = M.EMPTY_PNG, M.EMPTY_PNG
  else
    local path = opts.logo
    if not pandoc.path.is_absolute(path) then
      path = pandoc.path.join({ deck_dir or ".", path })
    end
    local data = read_file(path)
    if not M.png_size(data) then
      warn("epa-modern: logo '" .. opts.logo .. "' is not a readable PNG; the pptx gets no logo")
      data = M.EMPTY_PNG
    end
    logo, logo_hero = data, data
  end
  local logo_w, logo_h = M.png_size(logo)

  local entries = {}
  for _, entry in ipairs(archive.entries) do
    local path, data = entry.path, entry:contents()
    if path == "ppt/theme/theme1.xml" then
      data = M.set_theme(data, c, { heading = fonts.pptx, body = fonts.pptx }, "epa-modern " .. theme.stamp)
    elseif path == LOGO then
      data = logo
    elseif path == LOGO_HERO then
      data = logo_hero
    elseif path:match("^ppt/slideMasters/slideMaster%d+%.xml$")
      or path:match("^ppt/slideLayouts/slideLayout%d+%.xml$") then
      data = fit_logo(data, "Logo", logo_w, logo_h)
      data = fit_logo(data, "Logo Hero", logo_w, logo_h)
      data = data:gsub('(<p:sp><p:nvSpPr><p:cNvPr id="%d+" name="Footer Text"/>.-<a:t>)(.-)(</a:t>)',
        function(open, _, close)
          return open .. M.xml_escape(opts.footer) .. close
        end)
    end
    table.insert(entries, pandoc.zip.Entry(path, data, entry.modtime))
  end
  return pandoc.zip.Archive(entries):bytestring()
end

-- ---------------------------------------------------------------------------
-- Command line
-- ---------------------------------------------------------------------------

--- The `epa-modern` value from a .qmd's YAML front matter. Only the YAML block is parsed, so
--- Quarto-only syntax in the body cannot break it.
function M.read_deck_theme(qmd_path)
  local text = assert(read_file(qmd_path), "cannot read " .. qmd_path)
  text = text:gsub("^\239\187\191", ""):gsub("\r\n", "\n")
  local yaml = text:match("^%-%-%-\n(.-\n)%-%-%-%s*\n") or text:match("^%-%-%-\n(.-\n)%-%-%-%s*$")
  if not yaml then
    return nil
  end
  local doc = pandoc.read("---\n" .. yaml .. "---\n", "markdown")
  return doc.meta["epa-modern"]
end

local function main(args)
  local deck = args[1]
  if not deck or deck == "-h" or deck == "--help" then
    io.stderr:write("usage: quarto pandoc lua _extensions/epa-modern/pptx-theme.lua deck.qmd [out.pptx]\n")
    os.exit(deck and 0 or 2)
  end
  local theme_mod = dofile(pandoc.path.join({ script_dir, "theme.lua" }))
  local theme = theme_mod.resolve(M.read_deck_theme(deck), warn)
  local deck_dir = pandoc.path.directory(deck)
  local out = args[2]
    or pandoc.path.join({ deck_dir, pandoc.path.split_extension(pandoc.path.filename(deck)) .. "-theme.pptx" })

  local base = assert(read_file(pandoc.path.join({ script_dir, "modern-reference.pptx" })),
    "pptx-theme: modern-reference.pptx is missing next to this script")
  write_file(out, M.apply(base, theme, deck_dir))

  local rel = pandoc.path.make_relative(out, deck_dir)
  io.stdout:write(string.format("wrote %s (preset %s, stamp %s)\n", out, theme.options.preset, theme.stamp))
  io.stdout:write("In the deck's YAML, set:\n  format:\n    epa-modern-pptx:\n      reference-doc: "
    .. rel .. "\n")
end

-- Run as a script only; the render filter and build-reference.lua load it as a module.
if pandoc.path.filename(self_path) == "pptx-theme.lua" then
  main(arg or {})
end

return M
