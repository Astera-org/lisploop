-- Lua filter for the pandoc -> pdflatex documents (see Makefile).  Four jobs:
--
-- 1. Add header.tex (next to this file) to the LaTeX preamble.  It is appended
--    to the document's own `header-includes`; pandoc's -H flag would replace
--    them, which breaks documents such as architecture2.md that load tikz.
--
-- 2. Let long inline code wrap.  Inline code is typeset as an unbreakable
--    \texttt box, so long identifiers and paths (make-additive-residual-decoder,
--    milestones/corpus.lisp:722) overflow table cells and the right margin.
--    Split such code after a - / : _ that sits between two name characters
--    (so not after the colon of a keyword like :code), and after a . that
--    starts a name (frame.lisp, but not 7.5), and allow a line break there;
--    nothing is added to the visible text.  Headings are skipped so the PDF
--    bookmarks stay plain.
--
-- 3. Right-justify the left column of two-column tables so labels and terms
--    sit flush against the column gutter next to their descriptions.
--
-- 4. Auto-size table column widths from cell content so narrow columns (such
--    as Tag, #, Time, or Term) fit tightly instead of splitting the page into
--    equal slices, while wrapping prose columns share the remaining width.

if not FORMAT:match('latex') then
  return {}
end

local function add_header(meta)
  local path = pandoc.path.join{pandoc.path.directory(PANDOC_SCRIPT_FILE), 'header.tex'}
  local file = assert(io.open(path))
  local header = pandoc.RawBlock('latex', file:read('a'))
  file:close()
  local includes = meta['header-includes']
  if includes == nil then
    includes = pandoc.List{}
  elseif pandoc.utils.type(includes) ~= 'List' then
    includes = pandoc.List{includes}
  end
  includes:insert(header)
  meta['header-includes'] = includes
  return meta
end

local MIN = 3 -- keep at least this many characters on each side of a break

local function pieces(text)
  local out, start = {}, 1
  for i = 2, #text - 1 do
    local before, here, after = text:sub(i - 1, i - 1), text:sub(i, i), text:sub(i + 1, i + 1)
    if before:match('%w')
       and (here:match('[-/:_]') and after:match('%w') or here == '.' and after:match('%a'))
       and i - start + 1 >= MIN and #text - i >= MIN then
      out[#out + 1] = text:sub(start, i)
      start = i + 1
    end
  end
  out[#out + 1] = text:sub(start)
  return out
end

local function break_code(el)
  local parts = pieces(el.text)
  if #parts == 1 then
    return nil
  end
  local out = {}
  for i, part in ipairs(parts) do
    if i > 1 then
      out[#out + 1] = pandoc.RawInline('latex', '\\allowbreak{}')
    end
    out[#out + 1] = pandoc.Code(part, el.attr)
  end
  return out
end

local function ulen(s)
  return utf8.len(s) or #s
end

-- Estimate a cell's visible character width (total) and its widest unbreakable
-- token (max_tok), accounting for monospace/bold widths and the break points
-- that break_code will insert.
local function measure_inlines(inlines, scale, state)
  for _, el in ipairs(inlines) do
    local t = el.t
    if t == 'Str' then
      local w = ulen(el.text) * scale
      state.cur = state.cur + w
      state.total = state.total + w
      for seg in el.text:gmatch('[^-]+%-?') do
        local sw = ulen(seg) * scale
        if sw > state.max_tok then state.max_tok = sw end
      end
    elseif t == 'Space' or t == 'SoftBreak' then
      state.cur = state.cur + scale
      state.total = state.total + scale
    elseif t == 'LineBreak' then
      if state.cur > state.max_line then state.max_line = state.cur end
      state.cur = 0
    elseif t == 'Code' then
      local cs = scale * 1.15
      local w = ulen(el.text) * cs
      state.cur = state.cur + w
      state.total = state.total + w
      for word in el.text:gmatch('%S+') do
        for _, part in ipairs(pieces(word)) do
          local pw = ulen(part) * cs
          if pw > state.max_tok then state.max_tok = pw end
        end
      end
    elseif t == 'Math' then
      local approx = el.text:gsub('\\[a-zA-Z]+', 'X'):gsub('[{}]', '')
      local w = ulen(approx) * scale
      state.cur = state.cur + w
      state.total = state.total + w
      if w > state.max_tok then state.max_tok = math.min(w, 18) end
    elseif t == 'Strong' then
      measure_inlines(el.content, scale * 1.08, state)
    elseif t == 'Quoted' then
      state.cur = state.cur + 2 * scale
      state.total = state.total + 2 * scale
      measure_inlines(el.content, scale, state)
    elseif t == 'Superscript' or t == 'Subscript' then
      measure_inlines(el.content, scale * 0.75, state)
    elseif el.content then
      measure_inlines(el.content, scale, state)
    end
  end
end

local function measure_blocks(blocks, state)
  for _, blk in ipairs(blocks) do
    local t = blk.t
    if t == 'Plain' or t == 'Para' then
      state.cur = 0
      measure_inlines(blk.content, 1.0, state)
      if state.cur > state.max_line then state.max_line = state.cur end
    elseif t == 'CodeBlock' then
      for line in (blk.text .. '\n'):gmatch('(.-)\n') do
        local w = ulen(line) * 1.15
        if w > state.max_line then state.max_line = w end
        state.total = state.total + w
      end
    elseif blk.content and type(blk.content) == 'table' then
      if t == 'BulletList' or t == 'OrderedList' then
        for _, item in ipairs(blk.content) do
          measure_blocks(item, state)
        end
      else
        measure_blocks(blk.content, state)
      end
    end
  end
end

local function measure_cell(cell)
  local state = {cur = 0, max_line = 0, total = 0, max_tok = 0}
  measure_blocks(cell.contents, state)
  return state.max_line, state.total, state.max_tok
end

local function format_table(tbl)
  local colspecs = tbl.colspecs
  local ncols = #colspecs
  if ncols == 0 then return nil end

  -- Job 3: right-justify the left column of two-column tables.
  if ncols == 2 then
    colspecs[1] = {pandoc.AlignRight, colspecs[1][2]}
  end

  -- Job 4: auto-size column widths from cell content.
  local hdr_max, body_max, body_sum, body_n, max_tok = {}, {}, {}, {}, {}
  for j = 1, ncols do
    hdr_max[j], body_max[j], body_sum[j], body_n[j], max_tok[j] = 0, 0, 0, 0, 0
  end

  local function scan_rows(rows, is_head)
    for _, row in ipairs(rows) do
      local j = 1
      for _, cell in ipairs(row.cells) do
        local span = cell.col_span or 1
        if span == 1 and j <= ncols then
          local line_w, total_w, tok_w = measure_cell(cell)
          if tok_w > max_tok[j] then max_tok[j] = tok_w end
          if is_head then
            if line_w > hdr_max[j] then hdr_max[j] = line_w end
          else
            if line_w > body_max[j] then body_max[j] = line_w end
            body_sum[j] = body_sum[j] + total_w
            body_n[j] = body_n[j] + 1
          end
        end
        j = j + span
      end
    end
  end

  scan_rows(tbl.head.rows, true)
  for _, body in ipairs(tbl.bodies) do
    scan_rows(body.head, true)
    scan_rows(body.body, false)
  end
  scan_rows(tbl.foot.rows, false)

  -- Effective character capacity across the text block (12pt, 0.45in margins,
  -- subtracting pandoc's 2*(ncols-1)*\tabcolsep gutters).
  local line_chars = (547 - 12 * (ncols - 1)) / 6.1

  local nat, lo, weight = {}, {}, {}
  local sum_nat, sum_lo = 0, 0
  for j = 1, ncols do
    local mw = math.max(hdr_max[j], body_max[j])
    nat[j] = math.max(mw + 2.5, 3.5)
    lo[j] = math.min(nat[j], math.max(max_tok[j] + 1.5, 3.5))
    local bmean = body_n[j] > 0 and (body_sum[j] / body_n[j]) or 0
    -- Give long headers over narrow numeric columns enough weight to wrap in
    -- ~2-3 lines rather than stacking vertically, while letting body prose
    -- drive the split for prose columns.
    local demand = math.max(bmean, hdr_max[j] * 0.45, 2.0)
    weight[j] = demand ^ 0.5
    sum_nat = sum_nat + nat[j]
    sum_lo = sum_lo + lo[j]
  end

  local widths = {}
  if sum_nat <= line_chars then
    for j = 1, ncols do widths[j] = nat[j] / sum_nat end
  elseif sum_lo >= line_chars then
    for j = 1, ncols do widths[j] = lo[j] / sum_lo end
  else
    -- Bisect alpha so sum_j clamp(alpha * weight[j], lo[j], nat[j]) == line_chars.
    local a_lo, a_hi = 0.0, 0.0
    for j = 1, ncols do
      local need = nat[j] / weight[j]
      if need > a_hi then a_hi = need end
    end
    for _ = 1, 32 do
      local mid = 0.5 * (a_lo + a_hi)
      local s = 0.0
      for j = 1, ncols do
        local w = mid * weight[j]
        if w < lo[j] then w = lo[j] elseif w > nat[j] then w = nat[j] end
        s = s + w
      end
      if s < line_chars then a_lo = mid else a_hi = mid end
    end
    local alpha = 0.5 * (a_lo + a_hi)
    local total = 0.0
    for j = 1, ncols do
      local w = alpha * weight[j]
      if w < lo[j] then w = lo[j] elseif w > nat[j] then w = nat[j] end
      widths[j] = w
      total = total + w
    end
    for j = 1, ncols do widths[j] = widths[j] / total end
  end

  for j = 1, ncols do
    colspecs[j] = {colspecs[j][1], widths[j]}
  end
  tbl.colspecs = colspecs
  return tbl
end

local function prefer_vector_image(img)
  local src = img.src
  local base_dir = '.'
  if PANDOC_STATE and PANDOC_STATE.input_files and #PANDOC_STATE.input_files > 0 then
    base_dir = pandoc.path.directory(PANDOC_STATE.input_files[1])
  end
  local function exists(p)
    local f = io.open(p, 'rb')
    if f then f:close(); return true end
    return false
  end
  local resolved = src
  if not exists(resolved) then
    local cand = pandoc.path.normalize(pandoc.path.join{base_dir, src})
    if exists(cand) then resolved = cand end
  end
  local vec = resolved:gsub('%.png$', '.pdf')
  if vec ~= resolved and exists(vec) then
    img.src = vec
  else
    img.src = resolved
  end
  if not img.attributes['width'] then
    img.attributes['width'] = '100%'
  end
  return img
end

return {{
  traverse = 'topdown',
  Meta = add_header,
  Header = function(h) return h, false end,
  Table = format_table,
  Image = prefer_vector_image,
  Code = break_code,
}}
