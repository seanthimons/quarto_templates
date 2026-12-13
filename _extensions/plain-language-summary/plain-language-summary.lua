-- Keep the summary in the body so the output template does not need a special field.
local key = "plain-language-summary"

local function as_blocks(value)
  local kind = pandoc.utils.type(value)
  if kind == "Blocks" then return value end
  assert(kind == "Inlines" or kind == "string",
    "plain-language-summary: use Markdown text or a YAML block scalar (|).")
  return pandoc.Blocks({ pandoc.Para(value) })
end

-- A template abstract precedes the body. If the abstract is still a Markdown
-- section, put the summary after it, including any subsections.
local function placement(blocks)
  local abstract_level
  for i, block in ipairs(blocks) do
    if block.t == "Header" then
      if not abstract_level then
        if block.identifier ~= "abstract" then return 1, block.level end
        abstract_level = block.level
      elseif block.level <= abstract_level then
        return i, abstract_level
      end
    elseif abstract_level and block.t == "HorizontalRule" then
      return i + 1, abstract_level
    end
  end
  return abstract_level and #blocks + 1 or 1, abstract_level or 1
end

function Pandoc(doc)
  local value = doc.meta[key]
  local title = doc.meta[key .. "-title"]
  -- Consume the field so a template cannot also print the same text.
  doc.meta[key] = nil
  doc.meta[key .. "-title"] = nil
  local summary = value and as_blocks(value)
  local has_text = summary and #summary > 0 and pandoc.utils.stringify(summary):match("%S")

  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.identifier == key then
      assert(not has_text,
        "plain-language-summary: use either the YAML field or the Markdown section, not both.")
      if not block.classes:includes("unnumbered") then
        block.classes:insert("unnumbered")
      end
      return doc
    end
  end

  if has_text then
    local pos, level = placement(doc.blocks)
    local heading = pandoc.Header(level, title or "Plain language summary",
      pandoc.Attr(key, { "unnumbered" }))
    doc.blocks:insert(pos, heading)
    for i, block in ipairs(summary) do doc.blocks:insert(pos + i, block) end
  end
  return doc
end
