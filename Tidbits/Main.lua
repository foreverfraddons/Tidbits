-- The bars: where blocks stand, the hover card, looks, and the settings.
local _, A = ...
local U, B = A.UI, A.B
local bars, jobs, fight = {}, {}, false
local GROUPS = { "left", "mid", "right" }
local EDGES = { { "BOTTOM", "Bottom edge" }, { "TOP", "Top edge" }, { "LEFT", "Left edge" }, { "RIGHT", "Right edge" }, { "FREE", "Anywhere (move it)" } }
local LOOKS = { { "strip", "Strip" }, { "islands", "Islands" }, { "quiet", "Quiet line" } }
local WHEN = { { "always", "Always" }, { "calm", "Not in a fight" }, { "fight", "Only in a fight" }, { "mouse", "When the mouse comes near" } }
local MAX = 8
local function newBar(edge) return { edge = edge or "BOTTOM", full = true, h = 34, font = 13, gap = 18, back = 0.92, look = "strip", when = "always", over = false, line = true, left = {}, mid = {}, right = {} } end
local start = newBar(); start.left = { "gold", "hour", "bags", "gear" }; start.mid = { "clock", "place" }; start.right = { "mail", "friends", "guild", "menu" }
local defaults = { bars = { start }, limits = { gear = 30, bags = 8, items = 5 }, bagsUsed = false, clock24 = true, clockServer = false, coords = true, items = {}, now = 1, put = { menu = false, bags = false } }
local function lookAll(l, h, back) return { bars = nil, l = l, h = h, back = back } end
local looks = {
  { id = "strip", name = "Strip", about = "One solid bar from edge to edge, experience along its inner edge.", values = {} },
  { id = "islands", name = "Islands", about = "Small boxes for each subject, a label above a bigger number.", values = {} },
  { id = "quiet", name = "Quiet line", about = "Only a thin line. A block rises when it needs you, the rest when your mouse comes near.", values = {} },
}
for _, l in ipairs(looks) do
  local b = A.Copy(start); b.look = l.id
  if l.id == "islands" then b.h = 42; b.gap = 8 elseif l.id == "quiet" then b.h = 30 end
  l.values = { bars = { b } }
end
-- bars someone shared or that got damaged: only shapes we know
local function check(db)
  local o = {}
  for i = 1, MAX do
    local b = db.bars[i]
    if type(b) == "table" then
      local n = newBar()
      for k, v in pairs(n) do if type(b[k]) == type(v) then n[k] = b[k] end end
      n.h, n.font, n.gap, n.back = A.Clamp(n.h, 14, 60), A.Clamp(n.font, 9, 24), A.Clamp(n.gap, 2, 60), A.Clamp(n.back, 0, 1)
      for _, set in ipairs({ { "edge", EDGES }, { "look", LOOKS }, { "when", WHEN } }) do local ok; for _, c in ipairs(set[2]) do ok = ok or c[1] == n[set[1]] end if not ok then n[set[1]] = set[2][1][1] end end
      for _, g in ipairs(GROUPS) do local l = {}; for _, id in ipairs(n[g]) do if type(id) == "string" then l[#l + 1] = id end end n[g] = l end
      o[#o + 1] = n
    end
  end
  if #o == 0 then o[1] = A.Copy(start) end
  db.bars = o
end

-- ---------------------------------------------------------------- the hover card: one, shared
local card
local function closeCard() if card then card:Hide() end GameTooltip:Hide() end
local function openCard(x)
  local b = x.block
  if b.enter then local t = A.Try(b.enter, x); if t then t:ClearAllPoints(); t:SetPoint("BOTTOM", x, "TOP", 0, 6); t:Show() end return end
  if not card then
    card = U.Panel(UIParent, "bg", "accent"); card:SetFrameStrata("TOOLTIP"); card:SetClampedToScreen(true)
    card.title = U.Text(card, 14, "accent", true); card.title:SetPoint("TOPLEFT", 12, -10); card.rows = {}
  end
  local n, w = 0, card.title:GetStringWidth() or 0
  card.title:SetText(b.name); w = card.title:GetStringWidth() or 0
  local function add(l, r, col)
    n = n + 1
    local q = card.rows[n]
    if not q then q = { U.NameText(card, 13), U.NameText(card, 13) }; q[1]:SetPoint("TOPLEFT", 12, -14 - n * 18); q[2]:SetPoint("TOPRIGHT", -12, -14 - n * 18); card.rows[n] = q end
    q[1]:SetText(l); q[2]:SetText(r or ""); q[1]:SetTextColor(U.Hex(col or "ffffff")); q[1]:Show(); q[2]:Show()
    w = math.max(w, (q[1]:GetStringWidth() or 0) + ((r or "") ~= "" and (q[2]:GetStringWidth() or 0) + 26 or 0))
  end
  if b.card then A.Try(b.card, add) end
  for i = n + 1, #card.rows do card.rows[i][1]:Hide(); card.rows[i][2]:Hide() end
  card:SetSize(math.max(w, 120) + 24, 40 + n * 18)
  card:ClearAllPoints()
  local _, y = x:GetCenter()
  if (y or 0) > UIParent:GetHeight() / 2 then card:SetPoint("TOP", x, "BOTTOM", 0, -6) else card:SetPoint("BOTTOM", x, "TOP", 0, 6) end
  card:Show()
end

-- ---------------------------------------------------------------- one block on a bar
local function newCell(bar)
  local x = CreateFrame("Button", nil, bar)
  x.bg = U.Round(x, "bg", 0.9); x.bg:SetAllPoints(); x.edge = U.Round(x, "line", 1, "BORDER", "edge"); x.edge:SetAllPoints()
  x.fill = U.Flat(x, "accent", 0.25, "BORDER"); x.fill:SetPoint("TOPLEFT", 1, -1); x.fill:SetPoint("BOTTOMLEFT", 1, 1)
  x.icon = x:CreateTexture(nil, "ARTWORK"); x.icon:SetSize(14, 14); x.icon:SetPoint("LEFT", 6, 0)
  x.small = U.Text(x, 9, "soft"); x.text = U.NameText(x, 13)
  A:Part(x, "icon", "Icon", x.icon); A:Part(x, "small", "Small word", x.small, { text = true }); A:Part(x, "text", "What it says", x.text, { text = true })
  x:RegisterForClicks("AnyUp")
  x:SetScript("OnEnter", function() if not x.example then openCard(x) end end)
  x:SetScript("OnLeave", closeCard)
  x:SetScript("OnClick", function(_, btn) if not x.example and x.block.click then closeCard(); A.Try(x.block.click, btn, x) end end)
  return x
end
local STATE = { soon = "f0c060", now = "ff5c4d" }
local EXAMPLE = { gold = "123|cfff0c060g|r 45|cffc7c7cfs|r", friends = "3|cffa6a6a6 friends|r", guild = "12|cffa6a6a6 in guild|r" }
local function fillCell(x, c)
  local b = x.block
  local text, state, share = A.Try(b.read)
  if text ~= nil then x.last = text; x.old = nil elseif x.last then text, x.old = x.last, true end          -- (hidden right now: the old number, greyed)
  x.state = state
  x.text:SetFont(STANDARD_TEXT_FONT, c.look == "islands" and c.font + 1 or c.font, "")
  x.text:SetText(text or "-")
  x.text:SetTextColor(U.Hex(STATE[state] or x.old and "8a8a8a" or "ffffff"))
  local isl = c.look == "islands"
  x.bg:SetShown(isl or c.look == "quiet"); x.edge:SetShown(isl)
  x.small:SetShown(isl); x.small:SetText(b.name)
  x.icon:SetShown(b.icon ~= nil and not isl); if b.icon then x.icon:SetTexture(b.icon) end
  x.text:ClearAllPoints(); x.small:ClearAllPoints()
  local w = x.text:GetStringWidth() or 20
  if isl then x.small:SetPoint("TOPLEFT", 9, -5); x.text:SetPoint("BOTTOMLEFT", 9, 5); w = math.max(w, x.small:GetStringWidth() or 0) + 18
  else x.text:SetPoint("LEFT", b.icon and 24 or 6, 0); w = w + (b.icon and 30 or 12) end
  x.want = math.ceil(w)
  x.share = share
  x.fill:SetShown(isl and share ~= nil); if isl and share then x.fill:SetWidth(math.max(1, (x.want - 2) * A.Clamp(share, 0, 1))) end
end
-- all blocks of one bar next to each other; what doesn't fit goes under "more"
local function arrange(bar, c)
  local up = c.edge == "LEFT" or c.edge == "RIGHT"
  local quiet = c.look == "quiet" and not bar.open and not A.arranging and not bar.example
  local long = up and (bar:GetHeight() or 0) or (bar:GetWidth() or 0)
  local used, n = {}, 0
  local cells = {}
  for gi, g in ipairs(GROUPS) do
    cells[gi] = {}
    for _, id in ipairs(c[g]) do
      if B.by[id] then
        n = n + 1
        local x = bar.cells[n]
        if not x then x = newCell(bar); bar.cells[n] = x end
        if x.block ~= B.by[id] then x.last, x.old = nil, nil end
        x.block, x.example = B.by[id], bar.example
        fillCell(x, c); A:Fit(x, "block")
        local show = not quiet or x.state ~= nil
        x:SetShown(show)
        x:SetSize(up and math.max(c.h, 10) or x.want, up and 24 or (c.look == "islands" and c.h - 2 or c.h))
        if show then table.insert(cells[gi], x) end
      end
    end
  end
  for i = n + 1, #bar.cells do bar.cells[i]:Hide() end
  local size = {}
  for gi = 1, 3 do local s = 0; for i, x in ipairs(cells[gi]) do s = s + (up and 24 or x.want) + (i > 1 and c.gap or 0) end size[gi] = s end
  if not c.full and not up then
    long = 16
    for gi = 1, 3 do if size[gi] > 0 then long = long + size[gi] + c.gap end end
    if not (bar.IsProtected and bar:IsProtected() and InCombatLockdown()) then bar:SetWidth(math.max(long, 60)) end
  end
  local tail = 0
  local more = 0
  local function lay(gi, from, stop, back)
    local at = from
    for i = back and #cells[gi] or 1, back and 1 or #cells[gi], back and -1 or 1 do
      local x = cells[gi][i]
      local w = up and 24 or x.want
      if back and at - w < stop or not back and at + w > stop then x:Hide(); more = more + 1 else
        x:ClearAllPoints()
        if back then at = at - w end
        if up then x:SetPoint("TOP", bar, "TOP", 0, -at) else x:SetPoint("LEFT", bar, "LEFT", at, 0) end
        at = back and at - c.gap or at + w + c.gap
      end
    end
    return at
  end
  if c.full or up then
    local r = lay(3, long - 8, long / 2, true)
    local l = lay(1, 8, math.max(r, 8))
    local m = math.max((long - size[2]) / 2, l)
    lay(2, m, r + c.gap)
  else local at = 8; for gi = 1, 3 do if size[gi] > 0 then at = lay(gi, at, long + 1) end end end
  bar.more:SetShown(more > 0)
  bar.hidden = more
  if more > 0 then bar.more.text:SetText(more .. " more") end
end
local function shape(bar, c, i)
  local up = c.edge == "LEFT" or c.edge == "RIGHT"
  bar.bg:SetShown(c.look == "strip" or c.look == "quiet" and bar.open or false); U.Wear(bar.bg, "bg", c.back, "flat")
  bar.rim:SetShown(c.look == "strip")
  bar.rim:ClearAllPoints()
  if c.edge == "TOP" then bar.rim:SetPoint("BOTTOMLEFT"); bar.rim:SetPoint("BOTTOMRIGHT"); bar.rim:SetHeight(1) elseif c.edge == "LEFT" then bar.rim:SetPoint("TOPRIGHT"); bar.rim:SetPoint("BOTTOMRIGHT"); bar.rim:SetWidth(1) elseif c.edge == "RIGHT" then bar.rim:SetPoint("TOPLEFT"); bar.rim:SetPoint("BOTTOMLEFT"); bar.rim:SetWidth(1) else bar.rim:SetPoint("TOPLEFT"); bar.rim:SetPoint("TOPRIGHT"); bar.rim:SetHeight(1) end
  local _, _, s = B.by.xp.read()
  local on = c.line and not up and s ~= nil and c.look ~= "islands"
  bar.xp:SetShown(on)
  if on then bar.xp:ClearAllPoints(); local p = c.edge == "TOP" and "BOTTOM" or "TOP"; bar.xp:SetPoint(p .. "LEFT", 0, 0); bar.xp:SetPoint(p .. "RIGHT", 0, 0); bar.xp:SetHeight(c.look == "quiet" and 3 or 2); bar.xp:SetValue(s) end
end
local function make(parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar.cells = {}
  bar.bg = U.Flat(bar, "bg", 0.92); bar.bg:SetAllPoints()
  bar.rim = U.Flat(bar, "line", 1, "BORDER")
  bar.xp = U.Bar(bar, "accent", 0.5)
  bar.more = U.Button(bar, "", 62, function()
    local o = {}
    for _, x in ipairs(bar.cells) do if x.block and not x:IsShown() then o[#o + 1] = { x, x.block.name .. ": " .. tostring(x.last or "-"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") } end end
    U.Menu(bar.more, o, nil, function(x) if x.block.click then x.block.click("LeftButton", x) end end)
  end, 20)
  bar.more:SetPoint("RIGHT", -4, 0); bar.more:SetFrameLevel(bar:GetFrameLevel() + 5); bar.more:Hide()
  return bar
end
local function shown(bar, c)
  if A.arranging then return true end
  if c.when == "calm" then return not fight elseif c.when == "fight" then return fight elseif c.when == "mouse" then return bar.open == true end
  return true
end
local function paintBar(i)
  local bar, c = bars[i], A.db.bars[i]
  if not (bar and c) then return end
  shape(bar, c, i); arrange(bar, c); bar:SetShown(shown(bar, c))
end
-- mouse near: a strip along the edge that only listens for the mouse arriving, and one slow look while it is open
local function near(bar, c)
  local need = c.when == "mouse" or c.look == "quiet"
  if not bar.zone then
    bar.zone = CreateFrame("Frame", nil, UIParent); bar.zone:SetFrameStrata("BACKGROUND"); bar.zone:EnableMouse(true)
    if bar.zone.SetMouseClickEnabled then bar.zone:SetMouseClickEnabled(false) end
    bar.zone:SetScript("OnEnter", function()
      bar.open = true; paintBar(bar.i)
      bar.job = bar.job or A:Every(0.4, function() if not (bar:IsMouseOver() or bar.zone:IsMouseOver() or U.MenuOpen and U.MenuOpen()) then bar.open = nil; bar.job = A:Stop(bar.job); paintBar(bar.i) end end)
    end)
  end
  bar.zone:ClearAllPoints(); bar.zone:SetPoint("TOPLEFT", bar, -4, 8); bar.zone:SetPoint("BOTTOMRIGHT", bar, 4, -8)
  bar.zone:SetShown(need)
  if not need then bar.open = nil end
end
local function place(bar, c, i)
  bar:ClearAllPoints()
  local up = c.edge == "LEFT" or c.edge == "RIGHT"
  -- bars on the same edge stand behind each other
  local off = 0
  for j = 1, i - 1 do local o = A.db.bars[j]; if o.edge == c.edge then off = off + o.h end end
  if c.edge == "FREE" then
    bar:SetSize(math.max(bar:GetWidth() or 0, c.full and 700 or 200), c.h)
    A:Place("bar" .. i)
  else
    if up then bar:SetWidth(math.max(c.h, 60)); bar:SetPoint("TOP" .. c.edge, UIParent, "TOP" .. c.edge, (c.edge == "LEFT" and 1 or -1) * off, 0); bar:SetPoint("BOTTOM" .. c.edge, UIParent, "BOTTOM" .. c.edge, (c.edge == "LEFT" and 1 or -1) * off, 0)
    else
      bar:SetHeight(c.h)
      local y = (c.edge == "TOP" and -1 or 1) * off
      if c.full then bar:SetPoint(c.edge .. "LEFT", UIParent, c.edge .. "LEFT", 0, y); bar:SetPoint(c.edge .. "RIGHT", UIParent, c.edge .. "RIGHT", 0, y) else bar:SetPoint(c.edge, UIParent, c.edge, 0, y) end
    end
  end
  bar:SetFrameStrata(c.over and "HIGH" or "LOW")
end
local evf = CreateFrame("Frame")
local dirty
evf:SetScript("OnEvent", function(_, e) if dirty then return end dirty = true; C_Timer.After(0.1, function() dirty = nil; if A:Live() then for i in ipairs(A.db.bars) do paintBar(i) end end end) end)
local function listen()
  evf:UnregisterAllEvents()
  for k, j in pairs(jobs) do jobs[k] = A:Stop(j) end
  if not A:Live() then return end
  local ev, clocks = {}, {}
  local function use(id) local b = B.by[id]; if not b then return end for _, e in ipairs(b.events or {}) do ev[e] = true end if b.every then clocks[b.every] = true end end
  for _, c in ipairs(A.db.bars) do for _, g in ipairs(GROUPS) do for _, id in ipairs(c[g]) do use(id) end end if c.line then use("xp") end end
  for e in pairs(ev) do pcall(evf.RegisterEvent, evf, e) end
  for s in pairs(clocks) do
    jobs[s] = A:Every(s, function()
      for i, bar in ipairs(bars) do if bar:IsShown() and A.db.bars[i] then for _, x in ipairs(bar.cells) do if x:IsShown() and x.block.every == s then local was = x.want; fillCell(x, A.db.bars[i]); if x.want ~= was then arrange(bar, A.db.bars[i]) end end end end end
    end)
  end
end
function A.OnRefresh()
  A.M.Away("menu", A.db.put.menu); A.M.Away("bags", A.db.put.bags)
  for i = 1, math.max(#bars, #A.db.bars) do
    local c = A.db.bars[i]
    if c then
      if not bars[i] then bars[i] = make(UIParent); bars[i].i = i; A:Piece("bar" .. i, bars[i], "Tidbits bar " .. i, 0, -460 + i * 44, { on = function() return A.db.bars[i] ~= nil and A.db.bars[i].edge == "FREE" end, docked = function() local c = A.db.bars[i]; return type(c) ~= "table" or c.edge ~= "FREE" end }) end
      place(bars[i], c, i); near(bars[i], c); paintBar(i)
    elseif bars[i] then bars[i]:Hide(); if bars[i].zone then bars[i].zone:Hide() end end
  end
  listen()
end
function A.OnOn() fight = InCombatLockdown() end
function A.OnOff() A.M.Away("menu", false); A.M.Away("bags", false); listen(); for _, b in ipairs(bars) do b:Hide(); b.job = A:Stop(b.job); b.open = nil; if b.zone then b.zone:Hide() end end closeCard() end
function A.OnArrange() A.OnRefresh() end
A:On("PLAYER_REGEN_DISABLED", function() fight = true; for i in ipairs(bars) do paintBar(i) end end)
A:On("PLAYER_REGEN_ENABLED", function() fight = false; for i in ipairs(bars) do paintBar(i) end end)
A:On("PLAYER_MONEY", B.Note)
A:On("PLAYER_XP_UPDATE", B.XP)
A:On("ENCOUNTER_END", function(_, _, _, _, won) if A.Plain(won) == 1 then B.login.kills = B.login.kills + 1 end end)
A:On("MERCHANT_SHOW", function() if CanMerchantRepair() then local c = A.Plain((GetRepairAllCost()), 0); if c > 0 then A.sv.global.repair = c end end end)
local feeding
A:Listen("FEED", function() if feeding or not A:Live() then return end feeding = true; C_Timer.After(0.25, function() feeding = nil; if A:Live() then for i in ipairs(A.db.bars) do paintBar(i) end end end) end)
A.bars = bars

-- ---------------------------------------------------------------- settings
local function now() if not A.db.bars[A.db.now] then A.db.now = 1 end return A.db.now, A.db.bars[A.db.now] end
local function opt(kind, key, label, ...)            -- (a setting of the chosen bar)
  local rest = { ... }
  return { line = { kind, { function() local _, c = now(); return c[key] end, function(v) local _, c = now(); c[key] = v; A.db.look = "custom"; A:Changed("bars") end }, label, unpack(rest) }, "custom", 40, function(row)
    local t = U.Text(row, 13); t:SetPoint("LEFT", 14, 0); t:SetText(label)
    local function get() local _, c = now(); return c[key] end
    local function set(v) local _, c = now(); c[key] = v; A.db.look = "custom"; A:Changed("bars") end
    local c = kind == "toggle" and U.Check(row, get, set) or kind == "choice" and U.Choice(row, 210, rest[1], get, set) or U.Slider(row, 250, rest[1], rest[2], rest[3], get, set, rest[4])
    c:SetPoint("RIGHT", -14, 0)
    return c
  end }
end
local function where(id) for _, g in ipairs(GROUPS) do local _, c = now(); for i, q in ipairs(c[g]) do if q == id then return c, g, i end end end end
function A.PutBlock(id, g, at)                       -- g nil = off the bar
  local c, was, i = where(id)
  if c then table.remove(c[was], i); if g == was and at and at > i then at = at - 1 end end
  if g then local _, b = now(); table.insert(b[g], A.Clamp(at or #b[g] + 1, 1, #b[g] + 1), id) end
  A.db.look = "custom"
  A:Changed("bars")
end
local function board(row)
  local r = { chips = {}, cols = {} }
  for i, n in ipairs({ "Left", "Middle", "Right", "Not on this bar" }) do local p = U.Panel(row, "bg", "line"); p.t = U.Text(p, 12, "accent", true); p.t:SetPoint("TOPLEFT", 10, -7); p.t:SetText(n); r.cols[i] = p end
  local function chip(i)
    local b = U.Button(row, "", 100, nil, 24); r.chips[i] = b
    b:SetFrameLevel(row:GetFrameLevel() + 6)
    b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 9, 0); b.text:SetPoint("RIGHT", -6, 0); b.text:SetWordWrap(false)
    b:RegisterForDrag("LeftButton"); b:SetMovable(true)
    b:SetScript("OnDragStart", function() b:SetFrameStrata("TOOLTIP"); b:StartMoving() end)
    b:SetScript("OnDragStop", function()
      b:StopMovingOrSizing(); b:SetFrameStrata("HIGH")
      local x, y = b:GetCenter()
      for ci, p in ipairs(r.cols) do
        local l, bt, w, h = p:GetRect()
        if l and x and x >= l and x <= l + w and y >= bt - 40 and y <= bt + h + 40 then
          local g = GROUPS[ci]
          local at = 1
          if g then local _, c = now(); at = A.Clamp(math.floor((bt + h - 26 - y) / 27) + 1, 1, #c[g] + 1) end
          A.PutBlock(b.id, g, at); return
        end
      end
      r:Read()
    end)
    b:SetScript("OnClick", function()
      local c, g, at = where(b.id)
      local o = {}
      for gi, n in ipairs({ "Left", "Middle", "Right" }) do if GROUPS[gi] ~= g then o[#o + 1] = { GROUPS[gi], "Put it " .. n:lower() } end end
      if g then if at > 1 then o[#o + 1] = { "up", "Earlier" } end if at < #c[g] then o[#o + 1] = { "down", "Later" } end o[#o + 1] = { "off", "Take it off" } end
      U.Menu(b, o, nil, function(v) if v == "up" then A.PutBlock(b.id, g, at - 1) elseif v == "down" then A.PutBlock(b.id, g, at + 2) elseif v == "off" then A.PutBlock(b.id) else A.PutBlock(b.id, v) end end)
    end)
    U.Hint(b, "Drag it", "To another column, or up and down. A click offers the same.")
    return b
  end
  function r:Read()
    local w = (math.max(row:GetWidth() or 0, 400) - 28 - 24) / 4
    local _, c = now()
    local on, lists, n, most = {}, { c.left, c.mid, c.right, {} }, 0, 4
    for i = 1, 3 do for _, id in ipairs(lists[i]) do on[id] = true end end
    for _, b in ipairs(B.list) do if not on[b.id] then table.insert(lists[4], b.id) end end
    for i, l in ipairs(lists) do
      local k = 0
      for _, id in ipairs(l) do
        if B.by[id] then
          n, k = n + 1, k + 1
          local b = r.chips[n] or chip(n)
          b.id = id; b.text:SetText(B.by[id].name); b:SetWidth(w - 12); b:ClearAllPoints(); b:SetPoint("TOPLEFT", row, "TOPLEFT", 14 + (i - 1) * (w + 8) + 6, -30 - (k - 1) * 27); b:Show()
        end
      end
      most = math.max(most, k)
    end
    for i = n + 1, #r.chips do r.chips[i]:Hide() end
    for i, p in ipairs(r.cols) do p:ClearAllPoints(); p:SetPoint("TOPLEFT", 14 + (i - 1) * (w + 8), -4); p:SetSize(w, 34 + most * 27) end
    r.h = 44 + most * 27
  end
  function r:Height() r:Read(); return r.h end
  return r
end
local function pickBar(row)
  local r = { b = {} }
  local add = U.Button(row, "Another bar", 104, function() if #A.db.bars < MAX then local n = newBar("TOP"); table.insert(A.db.bars, n); A.db.now = #A.db.bars; A.db.look = "custom"; A:Changed("bars") end end)
  local del = U.Button(row, "Remove", 80, function() if #A.db.bars > 1 then table.remove(A.db.bars, (now())); A.db.now = 1; A.db.look = "custom"; A:Changed("bars") else A:Print("one bar stays. Switch Tidbits off to hide it.") end end)
  del:SetPoint("RIGHT", -14, 0); add:SetPoint("RIGHT", del, "LEFT", -6, 0)
  for i = 1, MAX do local b = U.Button(row, "Bar " .. i, 58, function() A.db.now = i; A:Changed("now") end); b:SetPoint("LEFT", 14 + (i - 1) * 63, 0); r.b[i] = b end
  function r:Read() for i, b in ipairs(r.b) do b:SetShown(i <= #A.db.bars); b:Mark(i == now()) end end
  return r
end
local pages = {
  { name = "Blocks", { "custom", 42, pickBar }, { "custom", 300, board } },
  { name = "The bar", covered = true, { line = { "choice", { function() return (now()) end, function(v) A.db.now = v; A:Changed("now") end }, "Which bar", function() local o = {}; for i = 1, #A.db.bars do o[i] = { i, "Bar " .. i } end return o end }, "custom", 42, pickBar }, opt("choice", "look", "Look", LOOKS), opt("choice", "edge", "Where", EDGES), opt("toggle", "full", "From edge to edge"), opt("choice", "when", "Shows", WHEN), opt("slider", "h", "Thickness", 18, 46, 1), opt("slider", "font", "Letters", 9, 20, 1), opt("slider", "gap", "Space between blocks", 2, 40, 1),
    opt("slider", "back", "Strength of the background", 0, 1, 0.05, function(v) return ("%d%%"):format(v * 100 + 0.5) end), opt("toggle", "line", "Thin line with your experience"), opt("toggle", "over", "In front of everything else") },
  { name = "Details", { "text", "The word Menu on a bar opens all the game's menu buttons, with their keys. Then its own row can go." , show = function() return not A.M.Ruled() end }, { "toggle", "put.menu", "Put the game's menu buttons away", show = function() return not A.M.Ruled() end }, { "toggle", "put.bags", "Put the game's bag buttons away", show = function() return not A.M.Ruled() end }, { "head", "Speak up when" }, { "slider", "limits.gear", "Gear is under", 5, 90, 5, function(v) return v .. "%" end }, { "slider", "limits.bags", "Free bag spaces are", 0, 30, 1 }, { "slider", "limits.items", "Ammo or reagents are", 1, 200, 1 },
    { "head", "How they read" }, { "toggle", "bagsUsed", "Bags: used instead of free" }, { "toggle", "clock24", "Clock with 24 hours" }, { "toggle", "clockServer", "Server time" }, { "toggle", "coords", "Coordinates behind the place" },
    { "edit", function(v) local id = tonumber(v); if id and C_Item.GetItemInfoInstant(id) then table.insert(A.db.items, id); A:Changed("items") else A:Print("that isn't an item number.") end end, "Count another item", "Item number, then Enter" },
    { "button", function() wipe(A.db.items); A:Changed("items") end, "Forget the items you added", "Forget" } },
}
local function preview(box)
  local bar = make(box); bar.example = true
  return function()
    local _, c = now()
    c = A.Copy(c); if c.edge == "LEFT" or c.edge == "RIGHT" then c.edge = "BOTTOM" end
    bar:ClearAllPoints()
    local top = c.edge == "TOP"
    bar:SetPoint(top and "TOPLEFT" or c.edge == "FREE" and "LEFT" or "BOTTOMLEFT", c.edge == "FREE" and 60 or 1, c.edge == "BOTTOM" and 1 or top and -1 or 0)
    if c.full then bar:SetPoint(top and "TOPRIGHT" or c.edge == "FREE" and "RIGHT" or "BOTTOMRIGHT", c.edge == "FREE" and -60 or -1, c.edge == "BOTTOM" and 1 or top and -1 or 0) end
    bar:SetHeight(c.h); bar.open = true
    shape(bar, c); arrange(bar, c)
  end
end
local editor = { grip = function(_, id) local _, c = now(); return id == "*" and { h = { function() return c.h end, function(v) c.h = v; A.db.look = "custom"; A:Changed("bars") end, 18, 46 } } or nil end, part = function(_, id) local o = {}; for _, r in ipairs(pages[2]) do if type(r.line) == "table" and ({ text = { Letters = 1, Thickness = 1 }, small = { Letters = 1 }, icon = { Thickness = 1, ["Space between blocks"] = 1 } })[id][r.line[3]] then o[#o + 1] = r.line end end
  if id == "text" then for _, r in ipairs(pages[3]) do if r[1] == "toggle" then o[#o + 1] = r end end end return o end, kinds = { { "block", "A block" } }, make = function(h) local x = newCell(h); x.example = true; x:SetPoint("CENTER"); return x end, size = function() local _, c = now(); return 120, c.h end,
  draw = function(x) local _, c = now(); x.block = B.by.gold or B.by.time or select(2, next(B.by)); fillCell(x, c); x:SetSize(x.want or 100, c.h); A:Fit(x, "block") end }
A:Setup({ editor = editor, name = "Tidbits", slug = "tidbits", rev = 6, version = "0.4.0", rivals = { "EllesmereUIDataBars" }, slash = { "tidbits" }, defaults = defaults, looks = looks, pages = pages, preview = preview, previewHeight = 110, open = { bars = true, items = true }, check = check,
  start = function() B.Login(); B.Feeds() end })
