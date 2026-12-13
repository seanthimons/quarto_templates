--- build-reference.lua: build the reference .pptx files for the `wireframe` and `epa-modern`
--- extensions from pandoc's own default reference.pptx.
---
---   quarto pandoc lua scripts/build-reference.lua
---
--- Writes _extensions/wireframe/wireframe-reference.pptx,
--- _extensions/epa-modern/modern-reference.pptx and (from pandoc's reference.docx)
--- _extensions/manuscript/manuscript-reference.docx. Run it after changing this file or
--- _extensions/epa-modern/theme.lua defaults, and commit all three outputs.
---
--- Why pandoc's default: it already has every layout name pandoc's pptx writer looks for and
--- a notes master with a slide-number field, and its master and layouts use only theme
--- (scheme) colours, so recolouring the theme recolours the whole deck. This script resizes it
--- to 13.33 x 7.5 in (the EPA master's size), sets the type, and adds the frame: a title rule,
--- footer, logo and slide number. Title Slide and Section Header get the hero field (dk2) with
--- hero text (lt2).

local IN = 914400 -- EMU per inch
local function emu(inches)
  return math.floor(inches * IN + 0.5)
end

-- `pandoc lua` sets arg[0] to the script; PANDOC_SCRIPT_FILE is unset for the main script.
local script = arg[0]
if not pandoc.path.is_absolute(script) then
  script = pandoc.path.join({ pandoc.system.get_working_directory(), script })
end
local repo = pandoc.path.directory(pandoc.path.directory(pandoc.path.normalize(script)))
EPA_MODERN_DIR = pandoc.path.join({ repo, "_extensions", "epa-modern" })
local tool = dofile(pandoc.path.join({ EPA_MODERN_DIR, "pptx-theme.lua" }))
local theme_mod = dofile(pandoc.path.join({ EPA_MODERN_DIR, "theme.lua" }))
local sub1, esc = tool.sub1, tool.xml_escape

-- ---------------------------------------------------------------------------
-- XML building blocks
-- ---------------------------------------------------------------------------

local function xfrm(x, y, w, h)
  return string.format('<a:xfrm><a:off x="%d" y="%d"/><a:ext cx="%d" cy="%d"/></a:xfrm>',
    emu(x), emu(y), emu(w), emu(h))
end

local function fill(scheme)
  return '<a:solidFill><a:schemeClr val="' .. scheme .. '"/></a:solidFill>'
end

local function rect(id, name, x, y, w, h, scheme)
  return string.format('<p:sp><p:nvSpPr><p:cNvPr id="%d" name="%s"/><p:cNvSpPr/><p:nvPr userDrawn="1"/></p:nvSpPr>'
    .. '<p:spPr>%s<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>%s<a:ln><a:noFill/></a:ln></p:spPr></p:sp>',
    id, name, xfrm(x, y, w, h), fill(scheme))
end

--- A text box. `runs` is the inner XML of one paragraph's runs (text or a field).
local function textbox(id, name, x, y, w, h, align, size, scheme, runs, extra_sppr)
  return string.format('<p:sp><p:nvSpPr><p:cNvPr id="%d" name="%s"/><p:cNvSpPr txBox="1"/><p:nvPr userDrawn="1"/></p:nvSpPr>'
    .. '<p:spPr>%s<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>%s</p:spPr>'
    .. '<p:txBody><a:bodyPr wrap="none" lIns="0" tIns="0" rIns="0" bIns="0" anchor="ctr"><a:noAutofit/></a:bodyPr><a:lstStyle/>'
    .. '<a:p><a:pPr algn="%s"/>%s</a:p></p:txBody></p:sp>',
    id, name, xfrm(x, y, w, h), extra_sppr or '<a:noFill/>', align,
    runs(string.format('<a:rPr lang="en-US" sz="%d" dirty="0">%s<a:latin typeface="+mn-lt"/></a:rPr>', size, fill(scheme))))
end

local function text_run(text)
  return function(rpr)
    return "<a:r>" .. rpr .. "<a:t>" .. esc(text) .. "</a:t></a:r>"
  end
end

local function slide_number_run(rpr)
  return '<a:fld id="{B6F15528-21DE-4FAA-801E-634DDDAF4B2B}" type="slidenum">' .. rpr .. "<a:t>‹#›</a:t></a:fld>"
end

local function picture(id, name, rid, x, y, h, aspect)
  return string.format('<p:pic><p:nvPicPr><p:cNvPr id="%d" name="%s"/><p:cNvPicPr><a:picLocks noChangeAspect="1"/></p:cNvPicPr><p:nvPr userDrawn="1"/></p:nvPicPr>'
    .. '<p:blipFill><a:blip r:embed="%s"/><a:stretch><a:fillRect/></a:stretch></p:blipFill>'
    .. '<p:spPr>%s<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>',
    id, name, rid, xfrm(x, y, h * aspect, h))
end

--- The wireframe's logo slot: a dashed box labelled LOGO.
local function logo_box(id, name, x, y, w, h)
  return textbox(id, name, x, y, w, h, "ctr", 1000, "accent5", text_run("LOGO"),
    '<a:noFill/><a:ln w="12700">' .. fill("accent5") .. '<a:prstDash val="dash"/></a:ln>')
end

local function hero_background()
  return '<p:bg><p:bgPr>' .. fill("tx2") .. '<a:effectLst/></p:bgPr></p:bg>'
end

local function add_relationship(rels, id, target)
  return (rels:gsub("</Relationships>", '<Relationship Id="' .. id
    .. '" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="'
    .. target .. '"/></Relationships>'))
end

--- Apply `fn` to the one <p:sp> whose placeholder matches `ph` (a plain string).
local function edit_placeholder(xml, ph, fn)
  local done = false
  local out = xml:gsub("<p:sp>.-</p:sp>", function(sp)
    if not done and sp:find(ph, 1, true) then
      done = true
      return fn(sp)
    end
  end)
  if not done then
    error("build-reference: placeholder " .. ph .. " not found")
  end
  return out
end

local function set_xfrm(sp, x, y, w, h)
  if sp:find("<p:spPr/>", 1, true) then
    return (sp:gsub("<p:spPr/>", "<p:spPr>" .. xfrm(x, y, w, h) .. "</p:spPr>", 1))
  end
  return sub1(sp, "<a:xfrm>.-</a:xfrm>", xfrm(x, y, w, h), "placeholder xfrm")
end

local function replace_list_style(sp, lst)
  if sp:find("<a:lstStyle/>", 1, true) then
    return (sp:gsub("<a:lstStyle/>", lst, 1))
  end
  return sub1(sp, "<a:lstStyle>.-</a:lstStyle>", lst, "list style")
end

local function set_anchor(sp, anchor)
  if sp:find("<a:bodyPr/>", 1, true) then
    return (sp:gsub("<a:bodyPr/>", '<a:bodyPr anchor="' .. anchor .. '"><a:normAutofit/></a:bodyPr>', 1))
  end
  sp = sp:gsub('(<a:bodyPr[^>]-) anchor="%a+"', "%1", 1)
  return (sp:gsub("<a:bodyPr", '<a:bodyPr anchor="' .. anchor .. '"', 1))
end

local function scale_geometry(xml, factor)
  xml = xml:gsub('<a:off x="(%d+)" y="(%d+)"/>', function(x, y)
    return string.format('<a:off x="%d" y="%d"/>', math.floor(x * factor + 0.5), math.floor(y * factor + 0.5))
  end)
  return (xml:gsub('<a:ext cx="(%d+)" cy="(%d+)"/>', function(x, y)
    return string.format('<a:ext cx="%d" cy="%d"/>', math.floor(x * factor + 0.5), math.floor(y * factor + 0.5))
  end))
end

-- Master text styles. Body text matches the EPA reference: 24pt full width (20pt in the two
-- content layouts, set below).
local TITLE_STYLE = '<p:titleStyle><a:lvl1pPr algn="l" defTabSz="914400" rtl="0" eaLnBrk="1" latinLnBrk="0" hangingPunct="1">'
  .. '<a:lnSpc><a:spcPct val="90000"/></a:lnSpc><a:spcBef><a:spcPct val="0"/></a:spcBef><a:buNone/>'
  .. '<a:defRPr sz="3600" b="1" kern="1200">' .. fill("tx1")
  .. '<a:latin typeface="+mj-lt"/><a:ea typeface="+mj-ea"/><a:cs typeface="+mj-cs"/></a:defRPr></a:lvl1pPr></p:titleStyle>'

local function body_level(level, size, indent)
  local mar = 285750 + (level - 1) * 400050
  return string.format('<a:lvl%dpPr marL="%d" indent="%d" algn="l" defTabSz="914400" rtl="0" eaLnBrk="1" latinLnBrk="0" hangingPunct="1">'
    .. '<a:lnSpc><a:spcPct val="100000"/></a:lnSpc><a:spcBef><a:spcPts val="%d"/></a:spcBef>'
    .. '<a:buClr><a:schemeClr val="accent1"/></a:buClr><a:buFont typeface="Arial"/><a:buChar char="%s"/>'
    .. '<a:defRPr sz="%d" kern="1200">%s<a:latin typeface="+mn-lt"/><a:ea typeface="+mn-ea"/><a:cs typeface="+mn-cs"/></a:defRPr></a:lvl%dpPr>',
    level, mar, indent, level == 1 and 1000 or 500, level == 1 and "•" or "–", size, fill("tx1"), level)
end

local BODY_STYLE = "<p:bodyStyle>" .. body_level(1, 2400, -285750) .. body_level(2, 2000, -285750)
  .. body_level(3, 1800, -285750) .. body_level(4, 1600, -285750) .. body_level(5, 1600, -285750)
  .. "</p:bodyStyle>"

-- ---------------------------------------------------------------------------
-- Build
-- ---------------------------------------------------------------------------

local function default_reference()
  return pandoc.pipe("quarto", { "pandoc", "--print-default-data-file", "reference.pptx" }, "")
end

--- `variant`: "modern" (logo pictures) or "wireframe" (dashed logo boxes).
local function build(variant)
  local modern = variant == "modern"
  local archive = pandoc.zip.Archive(default_reference())
  local files, order = {}, {}
  for _, entry in ipairs(archive.entries) do
    files[entry.path] = entry:contents()
    table.insert(order, entry.path)
  end
  local function layout_path(name)
    for _, path in ipairs(order) do
      if path:match("^ppt/slideLayouts/slideLayout%d+%.xml$")
        and files[path]:find('<p:cSld name="' .. name .. '"', 1, true) then
        return path
      end
    end
    error("build-reference: layout '" .. name .. "' not found")
  end
  local function rels_of(path)
    return path:gsub("([^/]+)$", "_rels/%1.rels")
  end

  -- 10 x 5.625 in -> 13.333 x 7.5 in.
  files["ppt/presentation.xml"] = sub1(files["ppt/presentation.xml"], '<p:sldSz [^>]*/>',
    '<p:sldSz cx="12192000" cy="6858000"/>', "slide size")
  for _, path in ipairs(order) do
    if path:match("^ppt/slideMasters/.+%.xml$") or path:match("^ppt/slideLayouts/.+%.xml$") then
      files[path] = scale_geometry(files[path], 4 / 3)
    end
  end

  -- Master: title, body, text styles, frame.
  local master = "ppt/slideMasters/slideMaster1.xml"
  local m = files[master]
  m = edit_placeholder(m, '<p:ph type="title"/>', function(sp)
    return set_anchor(set_xfrm(sp, 0.6, 0.4, 12.13, 1.0), "b")
  end)
  m = edit_placeholder(m, '<p:ph type="body" idx="1"/>', function(sp)
    return set_xfrm(sp, 0.6, 1.75, 12.13, 4.75)
  end)
  m = sub1(m, "<p:titleStyle>.-</p:titleStyle>", TITLE_STYLE, "title style")
  m = sub1(m, "<p:bodyStyle>.-</p:bodyStyle>", BODY_STYLE, "body style")

  local logo_aspect = 1200 / 367
  local frame = rect(100, "Title Rule", 0.7, 1.48, 0.8, 0.06, "accent1")
    .. rect(101, "Footer Rule", 0.7, 6.72, 11.93, 0.01, "accent6")
    .. textbox(103, "Footer Text", 1.95, 6.82, 8.0, 0.4, "l", 1100, "accent5",
      text_run(modern and "Office of Water" or "Footer text"))
    .. textbox(104, "Slide Number", 11.63, 6.82, 1.0, 0.4, "r", 1100, "accent5", slide_number_run)
  if modern then
    frame = frame .. picture(102, "Logo", "rIdEpaLogo", 0.7, 6.87, 0.3, logo_aspect)
    files[rels_of(master)] = add_relationship(files[rels_of(master)], "rIdEpaLogo", "../media/image-epa-logo.png")
  else
    frame = frame .. logo_box(102, "Logo", 0.7, 6.84, 1.05, 0.36)
  end
  files[master] = sub1(m, "</p:spTree>", frame .. "</p:spTree>", "master shape tree")

  -- Title Slide and Section Header: hero field, no master frame, logo top left.
  local hero_title = '<a:lstStyle><a:lvl1pPr algn="l"><a:lnSpc><a:spcPct val="90000"/></a:lnSpc>'
    .. '<a:defRPr sz="%d" b="1" cap="none">' .. fill("bg2") .. '</a:defRPr></a:lvl1pPr></a:lstStyle>'
  local hero_body = '<a:lstStyle><a:lvl1pPr marL="0" indent="0" algn="l"><a:buNone/>'
    .. '<a:defRPr sz="%d" b="0">' .. fill("bg2") .. '</a:defRPr></a:lvl1pPr>'
    .. '<a:lvl2pPr marL="0" indent="0" algn="l"><a:buNone/><a:defRPr sz="%d">' .. fill("bg2")
    .. '</a:defRPr></a:lvl2pPr></a:lstStyle>'

  local function hero_layout(name, title_ph, title_box, title_size, body_ph, body_box, body_size)
    local path = layout_path(name)
    local x = files[path]
    x = x:gsub("<p:sldLayout ", '<p:sldLayout showMasterSp="0" ', 1)
    x = sub1(x, '(<p:cSld name="' .. name .. '">)', "%1" .. hero_background(), "layout cSld")
    x = edit_placeholder(x, title_ph, function(sp)
      sp = set_anchor(set_xfrm(sp, table.unpack(title_box)), "b")
      return replace_list_style(sp, string.format(hero_title, title_size))
    end)
    x = edit_placeholder(x, body_ph, function(sp)
      sp = set_anchor(set_xfrm(sp, table.unpack(body_box)), "t")
      return replace_list_style(sp, string.format(hero_body, body_size, body_size))
    end)
    local logo
    if modern then
      logo = picture(110, "Logo Hero", "rIdEpaLogoHero", 0.7, 0.7, 0.55, logo_aspect)
      files[rels_of(path)] = add_relationship(files[rels_of(path)], "rIdEpaLogoHero", "../media/image-epa-logo-hero.png")
    else
      logo = logo_box(110, "Logo Hero", 0.7, 0.7, 1.8, 0.55)
    end
    files[path] = sub1(x, "</p:spTree>", logo .. "</p:spTree>", "layout shape tree")
  end
  hero_layout("Title Slide", '<p:ph type="ctrTitle"/>', { 0.6, 2.3, 11.6, 2.0 }, 5400,
    '<p:ph type="subTitle" idx="1"/>', { 0.6, 4.45, 11.6, 2.2 }, 2400)
  hero_layout("Section Header", '<p:ph type="title"/>', { 0.6, 2.6, 11.6, 1.9 }, 5400,
    '<p:ph type="body" idx="1"/>', { 0.6, 4.6, 11.6, 1.2 }, 2400)

  -- Content with Caption (pandoc's layout for text beside an image, e.g. code with its
  -- output): the master's title, caption text on the left, the picture on the right.
  local caption = layout_path("Content with Caption")
  local cx = files[caption]
  cx = edit_placeholder(cx, '<p:ph type="title"/>', function(sp)
    sp = set_anchor(set_xfrm(sp, 0.6, 0.4, 12.13, 1.0), "b")
    return replace_list_style(sp, "<a:lstStyle/>")
  end)
  cx = edit_placeholder(cx, '<p:ph type="body" sz="half" idx="2"/>', function(sp)
    sp = set_xfrm(sp, 0.6, 1.75, 4.6, 4.75)
    return (sp:gsub('<a:defRPr sz="%d+"', '<a:defRPr sz="2000"', 1))
  end)
  cx = edit_placeholder(cx, '<p:ph idx="1"/>', function(sp)
    return set_xfrm(sp, 5.6, 1.75, 7.13, 4.75)
  end)
  files[caption] = cx

  -- Two Content: 20pt per column, like the EPA reference.
  local two = layout_path("Two Content")
  files[two] = files[two]:gsub('<a:lvl1pPr><a:defRPr sz="2100"/></a:lvl1pPr>', '<a:lvl1pPr><a:defRPr sz="2000"/></a:lvl1pPr>')

  if modern then
    local mark = assert(tool.read_file(pandoc.path.join({ EPA_MODERN_DIR, "assets", "epa-mark.png" })))
    files[tool.LOGO], files[tool.LOGO_HERO] = mark, mark
    table.insert(order, tool.LOGO)
    table.insert(order, tool.LOGO_HERO)
  end
  local ct = files["[Content_Types].xml"]
  if not ct:find('Extension="png"', 1, true) then
    files["[Content_Types].xml"] = ct:gsub("<Types([^>]*)>", '<Types%1><Default Extension="png" ContentType="image/png"/>', 1)
  end

  local entries = {}
  for _, path in ipairs(order) do
    table.insert(entries, pandoc.zip.Entry(path, files[path], 0))
  end
  return pandoc.zip.Archive(entries):bytestring()
end

-- Wireframe: greys only, Arial, light grey hero field with dark text.
local WIREFRAME = {
  colors = {
    text = "#1A1A1A", background = "#FFFFFF", hero = "#E9E9E9", ["hero-text"] = "#1A1A1A",
    primary = "#5F5F5F", secondary = "#8C8C8C", accent = "#A6A6A6", surface = "#F2F2F2",
    muted = "#6E6E6E", rule = "#CFCFCF",
  },
  fonts = { heading = "Arial", body = "Arial" },
}

local function write_wireframe()
  local data = build("wireframe")
  local archive = pandoc.zip.Archive(data)
  local entries = {}
  for _, entry in ipairs(archive.entries) do
    local contents = entry:contents()
    if entry.path == "ppt/theme/theme1.xml" then
      contents = tool.set_theme(contents, WIREFRAME.colors, WIREFRAME.fonts, "wireframe")
    end
    table.insert(entries, pandoc.zip.Entry(entry.path, contents, 0))
  end
  local out = pandoc.path.join({ repo, "_extensions", "wireframe", "wireframe-reference.pptx" })
  tool.write_file(out, pandoc.zip.Archive(entries):bytestring())
  print("wrote " .. out)
end

local function write_modern()
  local theme = theme_mod.resolve(nil, function(msg) io.stderr:write("[epa] " .. msg .. "\n") end)
  local out = pandoc.path.join({ EPA_MODERN_DIR, "modern-reference.pptx" })
  tool.write_file(out, tool.apply(build("modern"), theme, repo))
  print("wrote " .. out .. " (stamp " .. theme.stamp .. ")")
end

-- Journal manuscript (docx): pandoc's default reference.docx (12pt body) with Times New Roman,
-- double spacing, continuous line numbers, a centred page number, US Letter, 1in margins.
-- Pandoc keeps the reference doc's last sectPr (page setup, line numbers, footer reference).
local FOOTER = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
  .. '<w:ftr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
  .. '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>'
  .. '<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
  .. '<w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r>'
  .. '</w:p></w:ftr>'

local function write_manuscript()
  local docx = pandoc.pipe("quarto", { "pandoc", "--print-default-data-file", "reference.docx" }, "")
  local entries = {}
  for _, entry in ipairs(pandoc.zip.Archive(docx).entries) do
    local path, contents = entry.path, entry:contents()
    if path == "word/theme/theme1.xml" then
      -- Styles name theme fonts (body: minor, headings: major), so set the font here.
      contents = sub1(contents, '<a:latin typeface="Aptos Display" panose="%d+"/>', '<a:latin typeface="Times New Roman"/>')
      contents = sub1(contents, '<a:latin typeface="Aptos" panose="%d+"/>', '<a:latin typeface="Times New Roman"/>')
    elseif path == "word/styles.xml" then
      contents = sub1(contents, '<w:spacing w:after="200" />', '<w:spacing w:after="0" w:line="480" w:lineRule="auto" />')
      -- Indent the first line of body paragraphs, but not the first after a heading, compact
      -- (list/table) text, or the title page the filter writes in the TitlePage style.
      contents = sub1(contents, '(w:styleId="BodyText">.-<w:pPr>)', '%1<w:ind w:firstLine="720" />')
      contents = sub1(contents, '(w:styleId="FirstParagraph">.-<w:qFormat />)', '%1<w:pPr><w:ind w:firstLine="0" /></w:pPr>')
      contents = sub1(contents, '(w:styleId="Compact">.-<w:pPr>)', '%1<w:ind w:firstLine="0" />')
      contents = sub1(contents, "</w:styles>", '<w:style w:type="paragraph" w:customStyle="1" w:styleId="TitlePage">'
        .. '<w:name w:val="Title Page" /><w:basedOn w:val="Normal" /><w:qFormat />'
        .. '<w:pPr><w:spacing w:before="180" w:after="180" /></w:pPr></w:style></w:styles>')
    elseif path == "word/document.xml" then
      contents = sub1(contents, "<w:sectPr>", '<w:sectPr><w:footerReference w:type="default" r:id="rIdMsFooter" />'
        .. '<w:pgSz w:w="12240" w:h="15840" /><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="720" w:footer="720" w:gutter="0" />'
        .. '<w:lnNumType w:countBy="1" w:restart="continuous" />')
    elseif path == "word/_rels/document.xml.rels" then
      contents = sub1(contents, "</Relationships>", '<Relationship Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Id="rIdMsFooter" Target="footer1.xml" /></Relationships>')
    elseif path == "[Content_Types].xml" then
      contents = sub1(contents, "</Types>", '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml" /></Types>')
    end
    table.insert(entries, pandoc.zip.Entry(path, contents, 0))
  end
  table.insert(entries, pandoc.zip.Entry("word/footer1.xml", FOOTER, 0))
  local out = pandoc.path.join({ repo, "_extensions", "manuscript", "manuscript-reference.docx" })
  tool.write_file(out, pandoc.zip.Archive(entries):bytestring())
  print("wrote " .. out)
end

write_wireframe()
write_modern()
write_manuscript()
