-- Edit mode: everything but the bars goes dark, and the bars are set up right where they are.
-- Drag widgets on, off, around and to another bar; pull one wider or bigger; move, stretch and thicken the bar itself.
local _, A = ...
local U, B, T, hub = A.UI, A.B, A.T, A.hub
local Edit = {}
A.Edit = Edit
B.by["*"] = { id = "*", name = "", read = function() return "" end }          -- (the free place while you drag; never in the list)
local GROUPS, bars = T.GROUPS, A.bars
local ui, drag, sel, hot, undo, slideJob, dragJob, hotJob, back = nil, nil, nil, nil, {}, nil, nil, nil, nil
local function mouse() local x, y = GetCursorPosition(); local s = UIParent:GetEffectiveScale(); return x / s, y / s end
local function screen() return UIParent:GetWidth(), UIParent:GetHeight() end
local function upright(c) return c.edge == "LEFT" or c.edge == "RIGHT" end
local function same(p, i, id) return p ~= nil and p.i == i and p.id == id end
local function cellOf(p) local bar = p and bars[p.i]; if not bar then return end for _, x in ipairs(bar.cells) do if x:IsShown() and x.block and x.block.id == p.id then return x end end end
local function paintAll() for i in ipairs(A.db.bars) do T.paint(i) end end
local function whole() for i, c in ipairs(A.db.bars) do if bars[i] then T.place(bars[i], c, i) end end paintAll() end
local function changed() A:Changed("bars") end

-- ---------------------------------------------------------------- one step back
local function shot() return { bars = A.Copy(A.db.bars), pos = A.Copy(A.db.pos), ties = A.Copy(A.db.ties), ed = A.Copy(A.db.ed), look = A.db.look, now = A.db.now } end
local function mark(s) undo[#undo + 1] = s or shot(); if #undo > 40 then table.remove(undo, 1) end A.db.look = "custom" end
Edit.Mark = mark
function Edit.Undo()
  local s = table.remove(undo); if not s then return end
  A.db.bars, A.db.pos, A.db.ties, A.db.ed, A.db.look, A.db.now = s.bars, s.pos, s.ties, s.ed, s.look, s.now
  sel, hot = nil, nil; changed()
end
for _, m in ipairs({ "PROFILE", "LOOK" }) do A:Listen(m, function() wipe(undo); sel, hot = nil, nil end) end
local lastPull = 0
local function markOnce() if GetTime() - lastPull > 1 then mark() end lastPull = GetTime() end          -- (one pull at a slider is one step)

-- ---------------------------------------------------------------- what the bars ask while they draw
function Edit.Lit(x) local i, id = x:GetParent().i, x.block.id; return id == "*" or same(sel, i, id) or same(hot, i, id) end
-- the bar as it would be if you let go now
function Edit.View(i, c)
  local d = drag; if not (d and d.kind == "block" and d.moved) then return c end
  local v = {}; for k, x in pairs(c) do v[k] = x end
  for _, g in ipairs(GROUPS) do v[g] = {}; for _, id in ipairs(c[g]) do if not (id == d.id and (d.i == i or d.to and d.to.i == i)) then table.insert(v[g], id) end end end
  if d.to and d.to.i == i then
    table.insert(v[d.to.g], A.Clamp(d.to.at, 1, #v[d.to.g] + 1), "*")
    v.own = {}; for k, x in pairs(c.own) do v.own[k] = x end v.own["*"] = { w = d.long, v = d.long, label = false }
  end
  return v
end
local function put(x, at) x:ClearAllPoints(); local bar = x:GetParent(); if x.up then x:SetPoint("TOP", bar, "TOP", 0, -at) else x:SetPoint("LEFT", bar, "LEFT", at, 0) end end
local function sliding(dt)
  local busy
  for _, bar in ipairs(bars) do for _, x in ipairs(bar.cells) do
    local id = x.block and x.block.id; local at = id and bar.slide and bar.slide[id]
    if at and x:IsShown() and at ~= x.at then
      at = at + (x.at - at) * math.min(1, dt * 16); if math.abs(x.at - at) < 0.5 then at = x.at else busy = true end
      bar.slide[id] = at; put(x, at)
    end
  end end
  if not busy then slideJob = A:Stop(slideJob) end
end
function Edit.Slide(bar, x, up)
  bar.slide = bar.slide or {}; local id = x.block.id
  local at = id ~= "*" and bar.slide[id] or x.at
  if x.up ~= up then at = x.at end
  x.up = up; bar.slide[id] = at; put(x, at)
  if math.abs(at - x.at) > 0.5 then slideJob = slideJob or A:Every(0, sliding) end
end

-- ---------------------------------------------------------------- where a widget would land
local function spot(id)
  local mx, my = mouse()
  for i, c in ipairs(A.db.bars) do
    local bar = bars[i]; local l, b, w, h; if bar and bar:IsShown() then l, b, w, h = bar:GetRect() end
    if l and mx > l - 26 and mx < l + w + 26 and my > b - 30 and my < b + h + 30 then
      local up = upright(c); local at, long = up and b + h - my or mx - l, up and h or w
      local list = {}; for _, x in ipairs(bar.cells) do if x:IsShown() and x.block and x.block.id ~= "*" and x.block.id ~= id and x.at then list[#list + 1] = x end end
      local g
      if c.full or up or (c.len or 0) > 0 then g = at < long / 3 and "left" or at < long * 2 / 3 and "mid" or "right"
      else for _, x in ipairs(list) do if not g and x.at + x.long / 2 > at then g = x.group end end g = g or list[#list] and list[#list].group or "left" end          -- (as long as it needs: one row, no thirds)
      local n = 1; for _, x in ipairs(list) do if x.group == g and x.at + x.long / 2 < at then n = n + 1 end end
      return { i = i, g = g, at = n }
    end
  end
end
local function landed(a, b) return a == b or a and b and a.i == b.i and a.g == b.g and a.at == b.at end
local function take(i, id) local c = A.db.bars[i]; for _, g in ipairs(GROUPS) do for n = #c[g], 1, -1 do if c[g][n] == id then table.remove(c[g], n) end end end end
function Edit.Off(i, id) mark(); take(i, id); if same(sel, i, id) then sel = nil end changed() end
function Edit.Add(id) local c = A.db.bars[A.db.now]; mark(); take(A.db.now, id); table.insert(c.right, 1, id); changed() end

-- ---------------------------------------------------------------- dragging: one job looks where the mouse is until you let go
local finish
local function follow()
  local d = drag; if not d then dragJob = A:Stop(dragJob) return end
  if not IsMouseButtonDown("LeftButton") then finish() return end
  local mx, my = mouse()
  if not d.moved then if math.abs(mx - d.x) < 4 and math.abs(my - d.y) < 4 then return end d.moved = true; d.before = shot(); if d.kind == "block" then sel = nil elseif d.kind ~= "own" then sel = nil end if d.start then d.start() end end
  if mx == d.lx and my == d.ly then return end d.lx, d.ly = mx, my
  d.move(mx, my)
end
local function begin(d) if drag or not A.editing then return end d.x, d.y = mouse(); drag = d; U.CloseMenu(); dragJob = dragJob or A:Every(0, follow) end
function finish()
  local d = drag; drag = nil; dragJob = A:Stop(dragJob)
  if ui then ui.ghost:Hide(); ui.tray:SetAlpha(1); for _, z in ipairs(ui.edges) do z:Hide() end end
  if not d then return end
  if d.moved then if d.drop then d.drop(d) end if d.keep ~= false then mark(d.before) end changed() elseif d.click then d.click() end
  if A.editing then paintAll() end
end
Edit.Finish = function() if drag then finish() end end
local function block(id, i, long)
  local b = B.by[id]
  return { kind = "block", id = id, i = i, long = math.max(24, long or 80), move = function(mx, my)
      local d = drag; local to = spot(id)
      local g = ui.ghost; g:ClearAllPoints(); g:SetPoint("CENTER", UIParent, "BOTTOMLEFT", mx, my + 34); g:Show()
      g.t:SetText(b.name); g.w:SetText(to and "Goes here" or i and "Let go to take it off" or "Drag it onto a bar"); U.Wear(g.edge, to and "gold" or i and "bad" or "accent", 1, "tint")
      g:SetWidth(math.max(g.t:GetStringWidth() or 0, g.w:GetStringWidth() or 0) + 24)
      U.Wear(ui.tray.edge, i and not to and "bad" or "line", 1, "tint")
      if not d.drawn or not landed(d.to, to) then d.drawn = true; d.to = to; paintAll() end
    end, drop = function(d)
      local to = d.to
      if not to then if i then take(i, id) else d.keep = false end return end
      if i then
        local c, own = A.db.bars[i], A.db.bars[i].own[id]; if i ~= to.i then c.own[id] = nil; A.db.bars[to.i].own[id] = own end
        take(i, id)
      end
      take(to.i, id); local l = A.db.bars[to.i][to.g]; table.insert(l, A.Clamp(to.at, 1, #l + 1), id); A.db.now = to.i
    end }
end
function Edit.Over(x) if not drag and not same(hot, x:GetParent().i, x.block.id) then hot = { i = x:GetParent().i, id = x.block.id }; paintAll()
  hotJob = hotJob or A:Every(0.15, function() local c = cellOf(hot); if drag or c and (c:IsMouseOver() or ui.pull.side:IsMouseOver() or ui.pull.corner:IsMouseOver()) then return end hot = nil; hotJob = A:Stop(hotJob); if A.editing then paintAll() end end) end end
function Edit.Grab(x)
  local i, id = x:GetParent().i, x.block.id; if id == "*" then return end
  local d = block(id, i, x.long); d.click = function() sel = not same(sel, i, id) and { i = i, id = id } or nil; if A.db.now ~= i then A.db.now = i; A:Changed("now") end paintAll() end
  begin(d)
end

-- the bar itself: to an edge, or anywhere
local function pullBar(i)
  local c = A.db.bars[i]; local bar = bars[i]; local l0, b0, w0, h0 = bar:GetRect(); if not l0 then return end
  local c0 = A.Copy(c); local mx0, my0 = mouse(); local was
  begin({ kind = "bar", start = function() ui.tray:SetAlpha(0.35); A.db.now = i end, move = function(mx, my)
    local W, H = screen()
    local e = my < 70 and "BOTTOM" or my > H - 70 and "TOP" or mx < 80 and "LEFT" or mx > W - 80 and "RIGHT" or "FREE"
    for _, z in ipairs(ui.edges) do z:Show(); local me = z.e == e; U.Wear(z.bg, me and "gold" or "panel", me and 0.35 or 0.35, "tint"); U.Wear(z.edge, me and "gold" or "soft", 1, "tint"); U.Wear(z.t, me and "gold" or "soft") end
    c.edge = e
    if e == "FREE" then
      local w = c0.edge == "FREE" and w0 or (c0.full or upright(c0)) and math.min(W * 0.56, 900) or w0
      c.full, c.len = false, (c0.full or upright(c0) or c0.len > 0) and math.floor(w + 0.5) or 0
      local left, top = c0.edge == "FREE" and mx - (mx0 - l0) or mx - 26, c0.edge == "FREE" and my + (b0 + h0 - my0) or my + c.h / 2
      left, top = A.Clamp(left, 0, math.max(W - w, 0)), A.Clamp(top, c.h, H)
      A.db.pos["bar" .. i] = { A.Round(left + w / 2 - W / 2), A.Round(top - c.h / 2 - H / 2) }; A.db.ties["bar" .. i] = nil
    elseif c0.edge == "FREE" and (c0.len > 0 or c0.full) then c.full, c.len = true, 0 else c.full, c.len = c0.full, c0.len end
    if e ~= was then was = e; bar.slide = nil; whole() else T.place(bar, c, i) end
  end })
end
-- its thickness (side = false) and its length (side = true)
local function pullEnd(i, side)
  local c, bar = A.db.bars[i], bars[i]; local up = upright(c); local l0, b0, w0, h0 = bar:GetRect(); if not l0 then return end
  local th0, mx0, my0 = c.h, mouse(); local W, H = screen()
  begin({ kind = "size", start = function() A.db.now = i end, move = function(mx, my)
    local dx, dy = mx - mx0, my - my0; local w, h, most = w0, h0, up and H or W
    if side then
      local free = c.edge == "FREE"; local long = up and h0 - dy * 2 or w0 + dx * (free and 1 or 2)
      long = A.Clamp(math.floor(long + 0.5), 160, free and W - l0 or most)
      if not free and long > most - 30 then c.full, c.len = true, 0 else c.full, c.len = false, long end
      if up then h = long else w = long end
    else
      local d = c.edge == "BOTTOM" and dy or c.edge == "LEFT" and dx / 2.9 or c.edge == "RIGHT" and -dx / 2.9 or -dy
      c.h = A.Clamp(math.floor(th0 + d + 0.5), 18, 74); if not up then h = c.h end
      if c.edge == "FREE" and c.len == 0 and not c.full then w = nil end
    end
    if c.edge == "FREE" then local at = A.db.pos["bar" .. i]; local cx = w and l0 + w / 2 - W / 2 or at and at[1] or 0; A.db.pos["bar" .. i] = { A.Round(cx), A.Round(b0 + h0 - h / 2 - H / 2) } end
    whole()
  end })
end
-- one widget: wider (its side), or all of it bigger (its corner)
local function pullOwn(corner)
  local x, p = ui.pull.x, ui.pull.p; if not (x and p) then return end
  local c = A.db.bars[p.i]; local up = upright(c); local sign = x.group == "right" and -1 or 1
  local mx0, my0 = mouse(); local o0 = A.Copy(c.own[p.id] or {}); local k = up and "v" or "w"; local long, z0 = x.want, o0.z or 1
  sel = { i = p.i, id = p.id }
  begin({ kind = "own", move = function(mx, my)
    local dx, dy = mx - mx0, my - my0; local along = (up and -dy or dx) * sign
    local o = A.Copy(o0)
    if corner then
      local across = up and dx or dy; local far = math.abs(along) > math.abs(across) and along or across
      local z = A.Clamp(math.floor(z0 * (1 + far / math.max(long, 70)) * 20 + 0.5) / 20, 0.5, 2)
      o.z = z ~= 1 and z or nil; if o0[k] then o[k] = A.Clamp(math.floor(o0[k] * z / z0 + 0.5), 20, 600) end
    else o[k] = A.Clamp(math.floor(long + along + 0.5), 20, 600) end
    c.own[p.id] = next(o) and o or nil; paintAll()
  end, click = function() paintAll() end })
end

-- ---------------------------------------------------------------- the handles on a bar, drawn again with it
local function nub(parent, w, h) local b = CreateFrame("Button", nil, parent); b:SetSize(w, h); b.t = U.Round(b, "gold", 1, "OVERLAY"); b.t:SetAllPoints(); b:SetScript("OnEnter", function() U.Wear(b.t, "text", 1, "tint") end); b:SetScript("OnLeave", function() U.Wear(b.t, "gold", 1, "tint") end); return b end
local function down(b, fn) b:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then A.Try(fn) end end) end
function Edit.Frame(bar, c, i)
  local f = bar.ed
  if not f then
    f = CreateFrame("Frame", nil, bar); bar.ed = f; f:SetAllPoints(); f.edge = U.Edge(f, "accent", 1)
    f.grip = U.Button(f, "", 38, nil, 20); f.grip.bg:SetAlpha(1); for _, z in ipairs({ { 14, 2 }, { 2, 14 } }) do local t = U.Flat(f.grip, "gold", 1, "OVERLAY"); t:SetSize(z[1], z[2]); t:SetPoint("CENTER") end
    down(f.grip, function() pullBar(i) end); U.Hint(f.grip, "Move the bar", "Drag it to an edge of the screen, or leave it anywhere.")
    f.thick = nub(f, 52, 10); down(f.thick, function() pullEnd(i, false) end); U.Hint(f.thick, "Thicker or thinner", "Pull it.")
    f.tip = nub(f, 10, 20); down(f.tip, function() pullEnd(i, true) end); U.Hint(f.tip, "Longer or shorter", "Pull it. All the way to the edge and the bar fills the whole side.")
    f.zones = {}; for n = 1, 3 do local z = U.Panel(f, "bg", "accent", 0); f.zones[n] = z end
  end
  local up, now = upright(c), A.db.now == i
  f:SetFrameLevel(bar:GetFrameLevel()); f:Show(); f.edge:Key(now and "accent" or "line")
  f.grip:SetFrameLevel(bar:GetFrameLevel() + 8); f.thick:SetFrameLevel(bar:GetFrameLevel() + 9); f.tip:SetFrameLevel(bar:GetFrameLevel() + 9)
  f.grip:ClearAllPoints(); f.thick:ClearAllPoints(); f.tip:ClearAllPoints()
  local W, H = bar:GetWidth() or 100, bar:GetHeight() or 30
  if up then
    f.grip:SetSize(math.max(W - 8, 20), 40); f.grip:SetPoint("TOP", 0, -4); f.thick:SetSize(10, 52); f.thick:SetPoint("CENTER", bar, c.edge == "LEFT" and "RIGHT" or "LEFT"); f.tip:SetSize(52, 10); f.tip:SetPoint("BOTTOM", 0, 3)
  else
    f.grip:SetSize(38, math.max(H - 6, 12)); f.grip:SetPoint("LEFT", 5, 0); f.thick:SetSize(52, 10); f.thick:SetPoint("CENTER", bar, c.edge == "BOTTOM" and "TOP" or "BOTTOM"); f.tip:SetSize(10, math.max(H - 8, 10)); f.tip:SetPoint("RIGHT", -4, 0)
  end
  local d = drag and drag.kind == "block" and drag.moved and drag or nil; local third = c.full or up or (c.len or 0) > 0
  local long = up and H or W
  for n, z in ipairs(f.zones) do
    z:SetShown(d ~= nil and third)
    if d and third then z:ClearAllPoints(); local s = (long - 4) / 3; if up then z:SetSize(W - 4, s - 4); z:SetPoint("TOP", 0, -2 - (n - 1) * s) else z:SetSize(s - 4, H - 4); z:SetPoint("LEFT", 2 + (n - 1) * s, 0) end z:SetFrameLevel(bar:GetFrameLevel()); local me = d.to and d.to.i == i and GROUPS[n] == d.to.g; U.Wear(z.edge, me and "accent" or "line", 1, "tint") end
  end
  if bar.slide then local on = {}; for _, x in ipairs(bar.cells) do if x:IsShown() and x.block then on[x.block.id] = true end end for id in pairs(bar.slide) do if not on[id] or id == "*" then bar.slide[id] = nil end end end
  if i == #A.db.bars then Edit.Read() end
end

-- ---------------------------------------------------------------- the tools round it
local function build()
  ui = CreateFrame("Frame", nil, UIParent); ui:SetAllPoints(); ui:SetFrameStrata("FULLSCREEN"); ui:EnableMouse(true); ui:EnableMouseWheel(true); ui:Hide()
  local dark = ui:CreateTexture(nil, "BACKGROUND"); dark:SetAllPoints(); dark:SetColorTexture(0.03, 0.04, 0.045, 0.86)
  ui:SetScript("OnMouseWheel", function() end)
  ui:SetScript("OnMouseDown", function() if sel then sel = nil; paintAll() end end)
  ui:SetScript("OnKeyDown", function(_, key) if InCombatLockdown() then return end ui:SetPropagateKeyboardInput(key ~= "ESCAPE"); if key == "ESCAPE" then Edit.Stop(true) end end)
  -- at the top
  local top = U.Panel(ui, "bg", "line"); ui.top = top; top:SetFrameStrata("FULLSCREEN_DIALOG"); top:EnableMouse(true); top:SetHeight(46)
  local t = U.Text(top, 17, "accent", true); t:SetPoint("LEFT", 14, 0); t:SetText("Tidbits")
  local x = 14 + (t:GetStringWidth() or 50) + 16
  local function add(w, gap) w:SetPoint("LEFT", x, 0); x = x + w:GetWidth() + (gap or 5) return w end
  local function btn(label, w, fn, tip, gap) local b = add(U.Button(top, label, w, fn, 30), gap); if tip then U.Hint(b, label, tip) end return b end
  ui.which = add(U.Choice(top, 84, function() local o = {}; for i = 1, #A.db.bars do o[i] = { i, "Bar " .. i } end return o end, function() return A.db.now end, function(v) A.db.now = v; sel = nil; A:Changed("now") end)); ui.which:SetHeight(30)
  btn("Add a bar", 78, function() if #A.db.bars < T.MAX then mark(); local n = T.newBar("TOP"); n.left = { "clock" }; table.insert(A.db.bars, n); A.db.now = #A.db.bars; sel = nil; changed() else A:Print("that is as many bars as there can be.") end end, "Another bar, at the top. Then drag it where you want it.")
  btn("Remove", 66, function() if #A.db.bars < 2 then A:Print("one bar stays. Switch Tidbits off to hide it.") return end
    mark(); local i = A.db.now; table.remove(A.db.bars, i); for n = i, T.MAX do A.db.pos["bar" .. n] = A.db.pos["bar" .. (n + 1)]; A.db.ties["bar" .. n] = nil end A.db.now = 1; sel = nil; changed() end, "Takes the chosen bar away, with what is on it.", 16)
  ui.looks = {}
  for i, l in ipairs(T.LOOKS) do ui.looks[i] = btn(l[2], i == 3 and 82 or 64, function() local c = A.db.bars[A.db.now]; if c.look == l[1] then return end mark(); c.look = l[1]; if l[1] == "islands" and c.h < 38 then c.h = 42 end changed() end, ({ "One solid bar.", "Small boxes, a word above a number.", "Only a thin line until you come near." })[i], i == 3 and 16 or 5) end
  ui.more = btn("Settings", 72, function() ui.side:SetShown(not ui.side:IsShown()); Edit.Read() end, "Letters, colours, spaces, and when the bar shows.")
  ui.undo = btn("Undo", 54, Edit.Undo, "One step back.")
  btn("Start over", 80, function() mark(); A.db.bars = { A.Copy(T.start) }; for n = 1, T.MAX do A.db.pos["bar" .. n], A.db.ties["bar" .. n] = nil, nil end A.db.now, sel = 1, nil; changed() end, "One bar, as it came. Undo brings yours back.", 16)
  local done = btn("Done", 66, function() Edit.Stop(true) end, nil, 9); done:Mark(true); top:SetWidth(x)
  -- the widgets
  local tray = U.Panel(ui, "bg", "line"); ui.tray = tray; tray:SetFrameStrata("FULLSCREEN_DIALOG"); tray:SetFrameLevel(20); tray:SetSize(660, 330); tray:SetPoint("CENTER", 0, 30); tray:EnableMouse(true); tray:SetMovable(true); tray:SetClampedToScreen(true); tray:RegisterForDrag("LeftButton")
  tray:SetScript("OnDragStart", tray.StartMoving); tray:SetScript("OnDragStop", tray.StopMovingOrSizing)
  tray.t = U.Text(tray, 16, "accent", true); tray.t:SetPoint("TOPLEFT", 16, -13); tray.t:SetText("Widgets")
  tray.s = U.Text(tray, 13, "text"); tray.s:SetPoint("LEFT", tray.t, "RIGHT", 12, -1)
  tray.w = U.Scroll(tray); tray.w:SetPoint("TOPLEFT", 14, -44); tray.w:SetPoint("BOTTOMRIGHT", -8, 12); tray.b = {}
  -- what follows the mouse
  local g = U.Panel(ui, "bg", "gold"); ui.ghost = g; g:SetFrameStrata("TOOLTIP"); g:SetSize(140, 42); g.t = U.Text(g, 14, "text", true); g.t:SetPoint("TOP", 0, -6); g.w = U.Text(g, 11, "soft"); g.w:SetPoint("BOTTOM", 0, 6); g:Hide()
  -- the four edges while you move a bar
  ui.edges = {}
  for i, e in ipairs({ { "BOTTOM", "Bottom edge" }, { "TOP", "Top edge" }, { "LEFT", "Left edge" }, { "RIGHT", "Right edge" } }) do
    local z = U.Panel(ui, "panel", "soft", 0.35); ui.edges[i] = z; z.e = e[1]; z.t = U.Text(z, 14, "soft", true); z.t:SetPoint("CENTER"); z.t:SetText(e[2]); z:Hide()
    if i < 3 then z:SetHeight(60); z:SetPoint(e[1] .. "LEFT", 90, 0); z:SetPoint(e[1] .. "RIGHT", -90, 0) else z:SetWidth(76); z:SetPoint("TOP" .. e[1], 0, -70); z:SetPoint("BOTTOM" .. e[1], 0, 70); z.t:SetWidth(66); z.t:SetWordWrap(true); z.t:SetJustifyH("CENTER") end
  end
  -- the handles on the widget you point at or chose
  local p = CreateFrame("Frame", nil, ui); ui.pull = p; p:SetFrameStrata("FULLSCREEN_DIALOG"); p:SetFrameLevel(600); p:SetSize(1, 1); p:SetPoint("CENTER")
  p.side = nub(p, 8, 20); down(p.side, function() pullOwn(false) end); p.corner = nub(p, 13, 13); down(p.corner, function() pullOwn(true) end)
  U.Hint(p.side, "Wider or narrower", "Pull it."); U.Hint(p.corner, "Bigger or smaller", "Pull it: letters and all.")
  -- everything about the chosen widget
  local q = U.Panel(ui, "bg", "accent"); ui.pop = q; q:SetFrameStrata("FULLSCREEN_DIALOG"); q:SetFrameLevel(700); q:SetSize(286, 214); q:EnableMouse(true)
  q.t = U.Text(q, 15, "accent", true); q.t:SetPoint("TOPLEFT", 14, -13); q.t:SetPoint("RIGHT", -44, 0); q.t:SetWordWrap(false)
  local x2 = U.Button(q, "", 26, function() sel = nil; paintAll() end, 26); x2:SetPoint("TOPRIGHT", -9, -8); U.Pic(x2, "cross", 12, "button"):SetPoint("CENTER")
  local function key() local c = sel and A.db.bars[sel.i]; return c and upright(c) and "v" or "w" end
  local function own(k) local c = sel and A.db.bars[sel.i]; local o = c and c.own[sel.id]; return o and o[k] end
  local function set(k, v) if not sel or own(k) == v then return end markOnce(); local c = A.db.bars[sel.i]; local o = c.own[sel.id] or {}; o[k] = v; c.own[sel.id] = next(o) and o or nil; changed() end
  local function line(label, y) local l = U.Text(q, 12, "soft"); l:SetPoint("TOPLEFT", 14, y); l:SetText(label) end
  line("Size", -44); q.z = U.Slider(q, 258, 0.5, 2, 0.05, function() return own("z") or 1 end, function(v) set("z", v ~= 1 and v or nil) end, function(v) return ("%d%%"):format(v * 100 + 0.5) end); q.z:SetPoint("TOPLEFT", 14, -58)
  local long = U.Text(q, 12, "soft"); long:SetPoint("TOPLEFT", 14, -86); q.long = long; q.w = U.Slider(q, 258, 15, 600, 5, function() return own(key()) or 15 end, function(v) set(key(), v > 15 and v or nil) end, function(v) return v <= 15 and "As needed" or tostring(v) end); q.w.slider:SetWidth(176); q.w:SetPoint("TOPLEFT", 14, -100)
  q.lt = U.Text(q, 13, "text"); q.lt:SetPoint("TOPLEFT", 14, -136); q.lt:SetText("Its name beside the number")
  local function labelled() local v = own("label"); if v == nil then local c = sel and A.db.bars[sel.i]; v = c ~= nil and (c.look == "islands" or upright(c)) end return v end
  q.l = U.Check(q, labelled, function(v) set("label", v) end); q.l:SetPoint("TOPRIGHT", -14, -133)
  q.back = U.Button(q, "As it came", 124, function() if sel and A.db.bars[sel.i].own[sel.id] then mark(); A.db.bars[sel.i].own[sel.id] = nil; changed() end end); q.back:SetPoint("BOTTOMLEFT", 14, 14)
  q.off = U.Button(q, "Take it off", 124, function() if sel then Edit.Off(sel.i, sel.id) end end); q.off:SetPoint("BOTTOMRIGHT", -14, 14)
  -- the settings of the bar, at the side
  local s = U.Panel(ui, "bg", "line"); ui.side = s; s:SetFrameStrata("FULLSCREEN_DIALOG"); s:SetFrameLevel(650); s:SetSize(276, 470); s:SetPoint("RIGHT", -110, 20); s:EnableMouse(true); s:Hide()
  s.t = U.Text(s, 15, "accent", true); s.t:SetPoint("TOPLEFT", 14, -13); s.t:SetText("The bar and its letters")
  s.w = U.Scroll(s); s.w:SetPoint("TOPLEFT", 14, -42); s.w:SetPoint("BOTTOMRIGHT", -8, 12); s.l = A.E.Lines(s.w, 250, function() changed() end); s.l.fold = true; s.l.before = function() markOnce() end; s.l.sized = function(h) s:SetHeight(math.min(520, h + 58)) end
end
-- the lines at the side: those of the bar, then what the letters look like
local function lines()
  local o = {}
  for _, r in ipairs(T.pages[2]) do if type(r.line) == "table" and r.line[3] ~= "Which bar" and r.line[3] ~= "Look" then o[#o + 1] = r.line end end
  table.insert(o, 1, { "head", "The bar" })
  local cell; for _, b in ipairs(bars) do cell = cell or b.cells[1] end
  if cell then for _, p in ipairs(cell.parts) do if p.o.text then local first = true; for _, l in ipairs(A.E.Style("block", p.id, p)) do if l[1] == "head" and first then first = nil; l = { "head", p.id == "text" and "The letters" or "The small words" } end o[#o + 1] = l end end end end
  o[#o + 1] = { "button", function() markOnce(); A.db.ed = {}; changed() end, "Letters as they came" }
  return o
end
function Edit.Panel(i)          -- (what a bar offers in the Layout Editor)
  local o = { { "button", function() A.db.now = i; Edit.Start() end, "Edit mode: what is on it" } }
  for _, l in ipairs(lines()) do if l[1] == "head" and l[2] ~= "The bar" then break end if l[1] ~= "head" then local q = A.Copy(l); if type(l[2]) == "table" then local key = l[2]; q[2] = { function() A.db.now = i; return key[1]() end, function(v) A.db.now = i; key[2](v) end } end o[#o + 1] = q end end
  return o
end
function Edit.Read()
  if not (ui and A.editing) then return end
  local c = A.db.bars[A.db.now] or A.db.bars[1]; local W, H = screen()
  ui.which:Read(); ui.undo:SetAlpha(#undo > 0 and 1 or 0.45)
  for i, b in ipairs(ui.looks) do b:Mark(T.LOOKS[i][1] == c.look) end
  local high = 0; for _, q in ipairs(A.db.bars) do if q.edge == "TOP" then high = high + q.h end end
  ui.top:ClearAllPoints(); ui.top:SetPoint("TOP", 0, -high - 24)
  -- the widgets
  local on, tight = {}, nil; for _, g in ipairs(GROUPS) do for _, id in ipairs(c[g]) do on[id] = true end end
  for i in ipairs(A.db.bars) do if bars[i] and bars[i].tight then tight = i end end
  local d = drag and drag.kind == "block" and drag.moved and drag
  ui.tray.s:SetText(d and d.i and "Let go anywhere off the bar to take it off." or tight and "Bar " .. tight .. " is full: the last ones will wait under \"more\"." or "Drag one onto a bar, or click it."); U.Wear(ui.tray.s, tight and not d and "gold" or "text")
  if not d then U.Wear(ui.tray.edge, "line", 1, "tint") end
  local w = (660 - 14 - 20 - 3 * 7) / 4
  for i, b in ipairs(B.list) do
    local x = ui.tray.b[i]
    if not x then
      x = U.Button(ui.tray.w.child, "", w, nil, 46); ui.tray.b[i] = x; x.text:Hide(); x:SetPoint("TOPLEFT", (i - 1) % 4 * (w + 7), -math.floor((i - 1) / 4) * 53)
      x.n = U.Text(x, 12, "accent"); x.n:SetPoint("TOPLEFT", 10, -7); x.n:SetPoint("RIGHT", -8, 0); x.n:SetWordWrap(false); x.v = U.NameText(x, 13); x.v:SetPoint("BOTTOMLEFT", 10, 7); x.v:SetPoint("RIGHT", -8, 0); x.v:SetWordWrap(false)
      x:SetScript("OnClick", nil)
      x:SetScript("OnMouseDown", function(_, btn) if btn ~= "LeftButton" or x.used then return end local q = block(x.id, nil, 110); q.click = function() Edit.Add(x.id) end; begin(q) end)
    end
    x.id, x.used = b.id, on[b.id]; x.n:SetText(b.name); x.v:SetText(x.used and "On the bar" or A.Try(b.read) or "-"); x:SetAlpha(x.used and 0.5 or 1); U.Wear(x.n, x.used and "soft" or "accent")
  end
  local rows = math.ceil(#B.list / 4); ui.tray.w.child:SetHeight(rows * 53); ui.tray:SetHeight(math.min(rows, 7) * 53 + 58); ui.tray.w.Draw()
  -- the handles of the widget
  local p = ui.pull; local now = drag and drag.kind == "own" and sel or not drag and (hot or sel) or nil; local x = cellOf(now); p.x, p.p = x, now
  p.side:SetShown(x ~= nil); p.corner:SetShown(x ~= nil)
  if x then
    local up, last = upright(A.db.bars[now.i]), x.group == "right"; p.side:ClearAllPoints(); p.corner:ClearAllPoints()
    if up then p.side:SetSize(math.max(x:GetWidth() * 0.5, 14), 8); p.side:SetPoint("CENTER", x, last and "TOP" or "BOTTOM", 0, last and 4 or -4); p.corner:SetPoint("CENTER", x, last and "TOPRIGHT" or "BOTTOMRIGHT")
    else p.side:SetSize(8, math.max(x:GetHeight() * 0.6, 10)); p.side:SetPoint("CENTER", x, last and "LEFT" or "RIGHT", last and -4 or 4, 0); p.corner:SetPoint("CENTER", x, last and "TOPLEFT" or "TOPRIGHT") end
  end
  -- the chosen widget
  local q, y = ui.pop, cellOf(sel); q:SetShown(y ~= nil and not (drag and drag.kind ~= "own"))
  if y then
    q.t:SetText(y.block.name); q.long:SetText(upright(A.db.bars[sel.i]) and "Height" or "Width"); q.z:Read(); q.w:Read(); q.l:Read()
    local s, bar = A.db.bars[sel.i], bars[sel.i]; local l, b, bw, bh = bar:GetRect(); q:ClearAllPoints()
    if l then if upright(s) then local at = A.Clamp(b + bh - y.at - y.long / 2, 120, H - 120); if s.edge == "LEFT" then q:SetPoint("LEFT", UIParent, "BOTTOMLEFT", l + bw + 18, at) else q:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", l - 18, at) end
    else local at = A.Clamp(l + y.at + y.long / 2, 150, W - 150); if b + bh / 2 < H / 2 then q:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", at, b + bh + 20) else q:SetPoint("TOP", UIParent, "BOTTOMLEFT", at, b - 20) end end end
  end
  if ui.side:IsShown() then if not ui.side.full then ui.side.full = true; ui.side.l:Fill("all", lines()) else ui.side.l:Read() end end
end
-- a bar can be gone, or a profile come, while you edit
function Edit.Keep() if not A.db.bars[A.db.now] then A.db.now = 1 end for i, b in ipairs(bars) do if b.ed and not A.db.bars[i] then b.ed:Hide() end end if sel and not (A.db.bars[sel.i] and cellOf(sel)) and not drag then sel = nil end end

-- ---------------------------------------------------------------- in and out
function Edit.Start()
  if A.editing then return true end
  if InCombatLockdown() then A:Print("not during a fight."); return false end
  if not A:Live() then A:Print(A.held and "it rests while " .. A.held .. " does this job." or "switch it on first."); return false end
  if hub.endArrange then hub.endArrange() elseif A.arranging then A:Arrange(false) end
  U.CloseMenu(); GameTooltip:Hide()
  if not ui then build() end
  local c = hub.addons.thecollective; local w = c and c.S and c.S.window; back = w and w:IsShown() and w or A.window and A.window:IsShown() and A.window or nil; if back then back:Hide() end
  for _, b in ipairs(bars) do b.slide = nil end
  wipe(undo); sel, hot, drag = nil, nil, nil; A.editing = true
  ui:SetAlpha(0); ui:Show(); ui:EnableKeyboard(true); local t = 0; local job; job = A:Every(0, function(dt) t = t + dt; ui:SetAlpha(math.min(1, t / 0.2)); if t >= 0.2 then A:Stop(job) end end)
  A.OnRefresh()
  return true
end
function Edit.Stop(open)
  if not A.editing then return end
  if drag and drag.moved and drag.kind ~= "block" then mark(drag.before) end          -- (cut off in the middle: it stays where it was let go)
  ui.tray:SetAlpha(1); drag = nil; dragJob, slideJob, hotJob = A:Stop(dragJob), A:Stop(slideJob), A:Stop(hotJob)
  A.editing = nil; sel, hot = nil, nil
  U.CloseMenu(); GameTooltip:Hide(); ui.ghost:Hide(); for _, z in ipairs(ui.edges) do z:Hide() end ui.side:Hide(); ui:EnableKeyboard(false); ui:Hide()
  for _, b in ipairs(bars) do if b.ed then b.ed:Hide() end b.slide = nil end
  if A:Live() then A.OnRefresh() end
  if open == true and back then back:Show() end back = nil
end
function Edit.Toggle() if A.editing then Edit.Stop() else Edit.Start() end end
Edit.Shot = function() return { ui = ui, sel = sel, hot = hot, drag = drag, undo = undo } end
A:Always("PLAYER_REGEN_DISABLED", function() if A.editing then Edit.Stop(); A:Print("a fight started: edit mode closed, everything stays as you put it.") end end)
