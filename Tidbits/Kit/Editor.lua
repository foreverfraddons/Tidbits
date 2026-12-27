-- The editor: the thing itself, big, on a grid. Click a part, drag it, pull its corner, or set it exactly at the side.
-- An addon says what its parts are (A:Part) and calls A:Fit at the end of its own layout; everything changed here is laid over that.
-- Saved in db.ed[kind][part] = { x, y, s (size, 1 = as it came), o (strength), hide, col, when }.
local ADDON, A = ...
local U = A.UI
local E = { made = setmetatable({}, { __mode = "k" }) }
A.E = E
-- o: text = true (letters), rows = {...settings of its own}, noMove, noSize
function A:Part(f, id, label, r, o)
  o = o or {}
  f.parts = f.parts or {}
  local p = { id = id, label = label, r = r, o = o, frame = f }
  f.parts[#f.parts + 1] = p; f.parts[id] = p
  return p
end
local function near(a, b) return a == b or type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.01 end
local function points(r) local o = {}; for i = 1, r:GetNumPoints() do o[i] = { r:GetPoint(i) } end return o end
local function same(a, b) if not b or #a ~= #b then return false end for i, p in ipairs(a) do for k = 1, 5 do if not near(p[k], b[i][k]) then return false end end end return true end
-- holds one value on something of ours, whatever the addon itself writes there later; nil lets go
local function hold(r, method, ...)
  local real = getmetatable(r).__index[method]
  if not real then return end
  if select("#", ...) == 0 then if rawget(r, method) then r[method] = nil; return true end return end
  r[method] = nil; real(r, ...); r[method] = function() end
end
-- weaker, not frozen: what the addon itself wants (an eye that opens and closes) still counts, times ours
local function weaken(r, m, k)
  local cls = getmetatable(r).__index
  if k == nil then if m.k then r.SetAlpha, r.SetAlphaFromBoolean = nil, nil; r:SetAlpha(m.want or 1); m.k = nil end return end
  if not m.k then
    m.want = A.Plain(r:GetAlpha(), 1) or 1
    r.SetAlpha = function(o, a) if A.Secret(a) then if m.k > 0 then cls.SetAlpha(o, a) else cls.SetAlpha(o, 0) end return end m.want = a; cls.SetAlpha(o, a * m.k) end
    if cls.SetAlphaFromBoolean then r.SetAlphaFromBoolean = function(o, v, a, b) cls.SetAlphaFromBoolean(o, v, (a or 1) * m.k, (b or 0) * m.k) end end
  end
  m.k = k; cls.SetAlpha(r, m.want * k)
end
local fight = false
local function strength(p, v) if v.hide then return 0 end if (v.when == "fight" and not fight or v.when == "calm" and fight) and not A.arranging and not p.frame.edStage then return 0 end return v.o or 1 end
local function fit(p, v, k)
  local r, m = p.r, E.made[p]
  if not m then if not v then return end m = {}; E.made[p] = m end
  -- where the addon itself put it: whatever is there now, unless that is still our own work
  local now = points(r); if not same(now, m.ours) then m.base = now end
  v = v or {}
  local x, y = (v.x or 0) * k, (v.y or 0) * k
  -- (a frame counts its place in its own size: made twice as big, every step would be twice as long)
  local z = not p.o.text and r.SetScale and r:GetObjectType() ~= "Texture" and (v.s or 1) or 1
  if z ~= 1 or m.scaled then r:SetScale(z); m.scaled = z ~= 1 or nil end
  if m.base and #m.base > 0 and (x ~= 0 or y ~= 0 or z ~= 1 or m.ours) then
    r:ClearAllPoints(); for _, q in ipairs(m.base) do r:SetPoint(q[1], q[2], q[3], ((q[4] or 0) + x) / z, ((q[5] or 0) + y) / z) end
    m.ours = (x ~= 0 or y ~= 0 or z ~= 1) and points(r) or nil
  end
  local s = v.s or 1
  if p.o.text then
    local f, z, fl = r:GetFont(); if f then if not near(z, m.zOurs) then m.z = z end local want = math.max(6, m.z * s); if not near(z, want) then r:SetFont(f, want, fl or "") end m.zOurs = s ~= 1 and select(2, r:GetFont()) or nil end
  elseif r.SetScale and r:GetObjectType() ~= "Texture" then          -- (done above)
  elseif s ~= 1 or m.wOurs then local w, h = r:GetSize(); if not near(w, m.wOurs) or not near(h, m.hOurs) then m.w, m.h = w, h end r:SetSize(m.w * s, m.h * s); if s ~= 1 then m.wOurs, m.hOurs = r:GetSize() else m.wOurs, m.hOurs = nil, nil end end
  local a = strength(p, v)
  if v.hide or v.o or v.when and v.when ~= "always" then weaken(r, m, a) else weaken(r, m) end
  if p.o.text then if v.col then hold(r, "SetTextColor", U.Hex(v.col)); m.c = true elseif m.c then m.c = nil; hold(r, "SetTextColor"); if not U.Repaint(r) then r:SetTextColor(1, 1, 1) end end end
end
-- f: a frame with parts; kind: which one it is ("player", "party" ...); k: drawn this much smaller or bigger than set
function A:Fit(f, kind, k)
  f.edKind, f.edK = kind, k or 1
  local all = A.db.ed and A.db.ed[kind]
  for _, p in ipairs(f.parts or {}) do A.Try(fit, p, all and all[p.id], f.edK) end
end
local function again() for p in pairs(E.made) do local all = A.db.ed and A.db.ed[p.frame.edKind]; local v = all and all[p.id]; if v and v.when and v.when ~= "always" then A.Try(fit, p, v, p.frame.edK or 1) end end end
A:Always("PLAYER_REGEN_DISABLED", function() fight = true; if A.sv then again() end end)
A:Always("PLAYER_REGEN_ENABLED", function() fight = false; if A.sv then again() end end)
A:Listen("ARRANGE", again)

local function get(kind, id, key) local v = A.db.ed[kind]; v = v and v[id]; return v and v[key] end
local function put(kind, id, key, val)
  local e = A.db.ed; e[kind] = e[kind] or {}; e[kind][id] = e[kind][id] or {}
  e[kind][id][key] = val
  if next(e[kind][id]) == nil then e[kind][id] = nil end
  if next(e[kind]) == nil then e[kind] = nil end
end
E.Get, E.Put = get, put
local undo = {}
local function mark() undo[#undo + 1] = A.Copy(A.db.ed); if #undo > 40 then table.remove(undo, 1) end end
E.Mark = mark
for _, m in ipairs({ "PROFILE", "LOOK" }) do A:Listen(m, function() wipe(undo) end) end
local NINE = { { "TOPLEFT", -1, 1 }, { "TOP", 0, 1 }, { "TOPRIGHT", 1, 1 }, { "LEFT", -1, 0 }, { "CENTER", 0, 0 }, { "RIGHT", 1, 0 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOM", 0, -1 }, { "BOTTOMRIGHT", 1, -1 } }

-- a short list of settings in a narrow place. holder: a U.Scroll; list: lines like on a settings page; a: whose settings they are; done: after each change
function E.Lines(holder, w, done)
  local L = { made = {}, all = {} }
  function L:Fill(key, list, a)
    for _, r in ipairs(L.all) do r:Hide() end
    local rows, y = L.made[key], 0
    if not rows then
      rows = {}; L.made[key] = rows
      for _, o in ipairs(list) do
        local kind = o[1]
        local r = CreateFrame("Frame", nil, holder.child); r.o = o; r:SetHeight(kind == "slider" and 42 or kind == "head" and 30 or 30); L.all[#L.all + 1] = r; rows[#rows + 1] = r
        if kind == "head" then local t = U.Text(r, 13, "accent", true); t:SetPoint("BOTTOMLEFT", 0, 5); t:SetText(o[2]); local l = U.Flat(r, "line", 1); l:SetPoint("BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", -4, 0); l:SetHeight(1)
        elseif kind == "button" then r.c = U.Button(r, o[3], w - 16, function() o[2](); if done then done() end L:Read() end, 25); r.c:SetPoint("LEFT"); if o.hint then U.Hint(r.c, o[3], o.hint) end
        else
          local t = U.Text(r, 12, "text"); t:SetText(o[3])
          local function get() if type(o[2]) == "table" then return o[2][1]() end return a:Get(o[2]) end
          local function set(v) if type(o[2]) == "table" then o[2][2](v) else a:Set(o[2], v) end if done then done() end C_Timer.After(0, function() if holder:IsVisible() then L:Read() end end) end
          if kind == "slider" then t:SetPoint("TOPLEFT", 0, -2); r.c = U.Slider(r, w - 16, o[4], o[5], o[6], get, set, o[7]); r.c:SetPoint("BOTTOMLEFT")
          else t:SetPoint("LEFT"); r.c = kind == "toggle" and U.Check(r, get, set) or kind == "choice" and U.Choice(r, o.w or math.min(130, w * 0.52), o[4], get, set) or U.Swatch(r, get, set); r.c:SetPoint("RIGHT", -4, 0) end
          if o.hint then r:EnableMouse(true); U.Hint(r, o[3], o.hint) end
        end
      end
    end
    L.now = rows; L:Read()
  end
  function L:Read()
    local y = 0
    for _, r in ipairs(L.now or {}) do
      local ok = not r.o.show or A.Try(r.o.show); r:SetShown(ok and true or false)
      if ok then r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT"); if r.c and r.c.Read then r.c:Read() end y = y + r:GetHeight() + 2 end
    end
    L.h = y; holder.child:SetHeight(math.max(y, 1)); holder.Draw()
  end
  return L
end
-- what the box of a piece offers in move mode: its own list (o.panel), or the settings the editor has for it
function E.PanelOf(p)
  if p.o.panel then return p.o.panel(p), p.addon end
  local ed = p.addon.cfg.editor
  if ed and ed.rows then for _, k in ipairs(ed.kinds) do if k[1] == p.key then return ed.rows(p.key), p.addon end end end
end
-- cfg.editor = { kinds = { { "player", "You" } ... }, make = function(holder, kind) -> frame with parts, draw = function(frame, kind) (lays it out with an example, ends in A:Fit), size = function(kind) -> w, h, rows = function(kind) -> settings of the whole thing }
function E.Page(row)
  local cfg = A.cfg.editor
  local P = { kind = cfg.kinds[1][1], zoom = 2, px = 0, py = 0, fitNow = true }
  E.P = P
  local H, SIDE = 452, 236
  local stage = U.Panel(row, "foot", "line"); stage:SetPoint("TOPLEFT", 12, -34); stage:SetPoint("BOTTOMRIGHT", -SIDE - 18, 34); stage:SetClipsChildren(true)
  local ground = stage:CreateTexture(nil, "BACKGROUND", nil, 1); ground:SetTexture(U.M .. "ground"); ground:SetPoint("TOPLEFT", 1, -1); ground:SetPoint("BOTTOMRIGHT", -1, 1)
  local net = CreateFrame("Frame", nil, stage); net:SetAllPoints(); net.l = {}
  local hold = CreateFrame("Frame", nil, stage); hold:SetFrameLevel(stage:GetFrameLevel() + 3)
  local over = CreateFrame("Frame", nil, stage); over:SetAllPoints(); over:SetFrameLevel(stage:GetFrameLevel() + 60)
  local side = CreateFrame("Frame", nil, row); side:SetPoint("TOPRIGHT", -8, -4); side:SetPoint("BOTTOM", 0, 2); side:SetWidth(SIDE)
  local objs, hits, chips, names, dirty = {}, {}, {}, {}, false
  -- which one
  local x = 12
  local many = #cfg.kinds > 7 and U.Choice(row, 230, cfg.kinds, function() return P.kind end, function(v) P.kind = v; P.fitNow = true; P:Read() end)          -- (too many for a row of buttons)
  if many then many:SetPoint("TOPLEFT", 12, -4); many:SetHeight(25) end
  for i, k in ipairs(many and {} or cfg.kinds) do
    local b = U.Button(row, k[2], 60, function() P.kind = k[1]; P.fitNow = true; P:Read() end, 24); b:SetWidth(math.max(44, (b.text:GetStringWidth() or 40) + 18)); b:SetPoint("TOPLEFT", x, -5); x = x + b:GetWidth() + 4; chips[i] = b; b.k = k[1]
    b:SetShown(#cfg.kinds > 1)
  end
  local function obj() return objs[P.kind] end
  local function sync() if not dirty then dirty = true; C_Timer.After(0, function() dirty = false; if row:IsVisible() then P:Draw() end A:Changed("ed") end) end end
  -- zoom and the grid
  local function grid()
    local n, w, h = 0, stage:GetWidth() or 1, stage:GetHeight() or 1
    local st = 8 * P.zoom
    local function ln(v, at, mid) n = n + 1; local t = net.l[n] or U.Flat(net, "line", 1, "BORDER"); net.l[n] = t; U.Wear(t, mid and "accent" or "line", mid and 0.35 or 0.28, "flat"); t:ClearAllPoints(); if v then t:SetPoint("TOP", net, "TOP", at, 0); t:SetPoint("BOTTOM", net, "BOTTOM", at, 0); t:SetWidth(1) else t:SetPoint("LEFT", net, "LEFT", 0, at); t:SetPoint("RIGHT", net, "RIGHT", 0, at); t:SetHeight(1) end t:Show() end
    if A.sv.global.edGrid ~= false then
      for i = -math.floor((w / 2 + P.px) / st), math.floor((w / 2 - P.px) / st) do ln(true, P.px + i * st, i == 0) end
      for i = -math.floor((h / 2 + P.py) / st), math.floor((h / 2 - P.py) / st) do ln(false, P.py + i * st, i == 0) end
    end
    for i = n + 1, #net.l do net.l[i]:Hide() end
  end
  local function place() hold:SetScale(P.zoom); hold:ClearAllPoints(); hold:SetPoint("CENTER", stage, "CENTER", P.px / P.zoom, P.py / P.zoom); grid() end
  local function zoom(z) P.zoom = A.Clamp(z, 0.5, 5); P.fitNow = nil; place(); P:Hits(); P:Side() end
  local tools = CreateFrame("Frame", nil, over); tools:SetPoint("TOPRIGHT", -6, -6); tools:SetSize(230, 22)
  local bx = 0
  local function tool(t, w, fn, tip) local b = U.Button(tools, t, w, fn, 22); b:SetPoint("RIGHT", -bx, 0); bx = bx + w + 4; U.Hint(b, t, tip); return b end
  tool("Fit", 36, function() P.fitNow = true; P:Draw() end, "The whole thing in view."); tool("+", 24, function() zoom(P.zoom + 0.25) end, "Closer. The mouse wheel does it too."); tool("-", 24, function() zoom(P.zoom - 0.25) end, "Further away.")
  P.gridB = tool("Grid", 44, function() A.sv.global.edGrid = A.sv.global.edGrid == false; grid(); P:Side() end, "Parts settle on whole steps and on each other. Hold Shift for free moving.")
  P.undoB = tool("Undo", 48, function() local u = table.remove(undo); if u then A.db.ed = u; sync() end end, "One step back.")
  -- empty ground: drag moves the view
  stage:EnableMouse(true); stage:EnableMouseWheel(true)
  stage:SetScript("OnMouseWheel", function(_, d) zoom(P.zoom + d * 0.25) end)
  stage:SetScript("OnMouseDown", function() local cx, cy = GetCursorPosition(); local s = stage:GetEffectiveScale(); local gx, gy = P.px - cx / s, P.py - cy / s; stage:SetScript("OnUpdate", function() local mx, my = GetCursorPosition(); P.px, P.py = gx + mx / s, gy + my / s; P.fitNow = nil; place(); P:Hits() end) end)
  local function letgo() stage:SetScript("OnUpdate", nil) end
  stage:SetScript("OnMouseUp", letgo); stage:SetScript("OnHide", letgo)
  -- the boxes over the parts
  local function rect(r)          -- in the stage's own units, from its middle
    local a, b, w, h = r:GetRect(); if not a then return end
    a, b, w, h = A.Plain(a), A.Plain(b), A.Plain(w), A.Plain(h); if not (a and b and w and h) then return end
    if r:GetObjectType() == "FontString" then local tw, th = math.min(A.Plain(r:GetStringWidth(), w) + 4, math.max(w, 10)), A.Plain(r:GetStringHeight(), h) + 2; local j = r:GetJustifyH(); a = j == "RIGHT" and a + w - tw + 2 or j == "CENTER" and a + (w - tw) / 2 or a - 2; b = b + (h - th) / 2; w, h = tw, th end
    local s = r:GetEffectiveScale() / stage:GetEffectiveScale(); local cx, cy = stage:GetCenter()
    return (a + w / 2) * s - cx, (b + h / 2) * s - cy, w * s, h * s
  end
  E.Rect = rect
  local function settle(p, nx, ny)          -- nx, ny: the part's new middle on the stage
    local _, _, w, h = rect(p.r); local bx, by, dx, dy = nil, nil, 5, 5
    local function tx(v) local d = math.abs(v - nx); if d < dx then dx, bx = d, v end end
    local function ty(v) local d = math.abs(v - ny); if d < dy then dy, by = d, v end end
    for _, q in ipairs(obj().parts) do if q ~= p and q.r:IsShown() then local x2, y2, w2, h2 = rect(q.r); if x2 then tx(x2); tx(x2 - w2 / 2 + w / 2); tx(x2 + w2 / 2 - w / 2); ty(y2); ty(y2 - h2 / 2 + h / 2); ty(y2 + h2 / 2 - h / 2) end end end
    return bx or nx, by or ny
  end
  local function hitbox(i)
    local b = CreateFrame("Button", nil, over); hits[i] = b
    b.e = U.Edge(b, "accent", 1); b.bg = U.Flat(b, "accent", 0.12); b.bg:SetAllPoints()
    b.n = U.WorldText(b, 11, "gold", true); b.n:SetPoint("BOTTOM", b, "TOP", 0, 3)
    b.c = CreateFrame("Button", nil, b); b.c:SetSize(11, 11); b.c:SetPoint("CENTER", b, "BOTTOMRIGHT"); b.c.t = U.Round(b.c, "gold", 1, "OVERLAY"); b.c.t:SetAllPoints()
    local function look(on) local me = P.part == b.p.id; b.e:Key(me and "gold" or "accent", (me or on) and 1 or 0); b.bg:SetAlpha(me and 0 or on and 1 or 0); b.n:SetText((me or on) and b.p.label or ""); b.c:SetShown(me and not b.p.o.noSize) end
    b.Look = look
    b:SetScript("OnEnter", function() look(true) end); b:SetScript("OnLeave", function() look(false) end)
    local function drag(self, fn) self:SetScript("OnUpdate", fn) end
    b:SetScript("OnMouseDown", function(_, btn)
      if btn == "RightButton" then mark(); put(P.kind, b.p.id, "x", nil); put(P.kind, b.p.id, "y", nil); put(P.kind, b.p.id, "s", nil); P.part = b.p.id; sync() return end
      P.part = b.p.id; P:Side(); for _, q in ipairs(hits) do if q:IsShown() then q.Look(false) end end
      if b.p.o.noMove then return end
      local cx, cy = GetCursorPosition(); local s = stage:GetEffectiveScale(); local mx, my = rect(b.p.r); if not mx then return end
      local ox, oy, moved = get(P.kind, b.p.id, "x") or 0, get(P.kind, b.p.id, "y") or 0, false
      drag(b, function()
        local ax, ay = GetCursorPosition(); local dx, dy = (ax - cx) / s, (ay - cy) / s
        if not moved then if math.abs(dx) < 3 and math.abs(dy) < 3 then return end moved = true; mark() end
        if not IsShiftKeyDown() and A.sv.global.edGrid ~= false then local nx, ny = settle(b.p, mx + dx, my + dy); dx, dy = nx - mx, ny - my end
        local z = P.zoom * (obj().edK or 1)
        put(P.kind, b.p.id, "x", A.Clamp(A.Round(ox + dx / z), -600, 600)); put(P.kind, b.p.id, "y", A.Clamp(A.Round(oy + dy / z), -400, 400)); P:Draw()
      end)
    end)
    local function stop(self) if self:GetScript("OnUpdate") then self:SetScript("OnUpdate", nil); sync() end end
    b:SetScript("OnMouseUp", stop); b:SetScript("OnHide", stop)
    b.c:SetScript("OnMouseDown", function()
      local cx, cy = GetCursorPosition(); local s = stage:GetEffectiveScale(); local _, _, w, h = rect(b.p.r); local was, moved = get(P.kind, b.p.id, "s") or 1, false
      drag(b.c, function() local ax, ay = GetCursorPosition(); if not moved then if math.abs(ax - cx) < 2 and math.abs(ay - cy) < 2 then return end moved = true; mark() end local g = math.max((ax - cx) / s / math.max(w / 2, 6), -(ay - cy) / s / math.max(h / 2, 6)); put(P.kind, b.p.id, "s", A.Clamp(A.Round(was * (1 + g) * 20) / 20, 0.3, 4)); P:Draw() end)
    end)
    b.c:SetScript("OnMouseUp", stop); b.c:SetScript("OnHide", stop)
    return b
  end
  function P:Hits()
    local o = obj(); if not o then return end
    local list = {}
    for _, p in ipairs(o.parts or {}) do local v = p.r:IsVisible(); if v or get(P.kind, p.id, "hide") then local x2, y2, w, h = rect(p.r); if x2 then list[#list + 1] = { p, x2, y2, math.max(w, 10), math.max(h, 10) } end end end
    table.sort(list, function(a, b) return a[4] * a[5] > b[4] * b[5] end)          -- (small ones on top, so everything can be reached)
    for i, l in ipairs(list) do local b = hits[i] or hitbox(i); b.p = l[1]; b:SetFrameLevel(over:GetFrameLevel() + math.min(i, 60)); b:ClearAllPoints(); b:SetPoint("CENTER", stage, "CENTER", l[2], l[3]); b:SetSize(l[4], l[5]); b:Show(); b.Look(false) end
    for i = #list + 1, #hits do hits[i]:Hide() end
    tools:SetFrameLevel(over:GetFrameLevel() + 70)
  end
  function P:Draw()
    local k = P.kind
    for n, o in pairs(objs) do o:SetShown(n == k) end
    local o = objs[k]
    if not o then o = cfg.make(hold, k); o.edStage = true; objs[k] = o end
    local w, h = 200, 60; if cfg.size then w, h = cfg.size(k) end
    hold:SetSize(w, h); o:Show(); cfg.draw(o, k)
    if P.fitNow then local sw, sh = stage:GetWidth() or 400, stage:GetHeight() or 300; P.zoom = A.Clamp(math.floor(math.min((sw - 70) / w, (sh - 110) / h) * 4) / 4, 0.5, 4); P.px, P.py = 0, 0 end
    place(); P:Hits(); P:Side()
  end
  -- the row of parts underneath
  local strip = CreateFrame("Frame", nil, row); strip:SetPoint("BOTTOMLEFT", 12, 4); strip:SetPoint("BOTTOMRIGHT", -SIDE - 18, 4); strip:SetHeight(26)
  local pick = U.Choice(strip, 190, function() local o = {}; for _, p in ipairs(obj() and obj().parts or {}) do o[#o + 1] = { p.id, p.label .. (get(P.kind, p.id, "hide") and " (hidden)" or "") } end return o end, function() return P.part end, function(v) P.part = v; P:Hits(); P:Side() end); pick:SetPoint("LEFT")
  local tip = U.Text(strip, 11, "soft"); tip:SetPoint("LEFT", pick, "RIGHT", 10, 0); tip:SetPoint("RIGHT"); tip:SetWordWrap(false); tip:SetText("Drag, pull the corner, right-click puts it back.")
  -- the side: everything about the chosen part
  local S = {}
  local function lab(t, y) local l = U.Text(side, 12, "soft"); l:SetPoint("TOPLEFT", 0, y); l:SetText(t); return l end
  S.t = U.Text(side, 15, "accent", true); S.t:SetPoint("TOPLEFT", 0, -4)
  local function set(key, v) mark(); put(P.kind, P.part, key, v); sync() end
  S.show = U.Check(side, function() return P.part and not get(P.kind, P.part, "hide") end, function(v) set("hide", not v and true or nil) end); S.show:SetPoint("TOPRIGHT", 0, -2)
  S.place = CreateFrame("Frame", nil, side); S.place:SetPoint("TOPLEFT", 0, -30); S.place:SetSize(SIDE, 80)
  for i, n in ipairs(NINE) do
    local b = U.Button(S.place, "", 24, function()          -- puts it at that corner, side or the middle of the whole thing
      local o = obj(); local p = o and o.parts[P.part]; if not p then return end
      local px, py, w, h = rect(p.r); local fx, fy, fw, fh = rect(o); if not (px and fx) then return end
      local z = P.zoom * (o.edK or 1); mark()
      put(P.kind, P.part, "x", A.Round((get(P.kind, P.part, "x") or 0) + (fx + n[2] * (fw - w) / 2 - px) / z)); put(P.kind, P.part, "y", A.Round((get(P.kind, P.part, "y") or 0) + (fy + n[3] * (fh - h) / 2 - py) / z)); sync()
    end, 22)
    b:SetPoint("TOPLEFT", (i - 1) % 3 * 27, -math.floor((i - 1) / 3) * 25); U.Pic(b, "dot", 7, "accent"):SetPoint("CENTER")
  end
  for i, n in ipairs({ { "x", "Sideways" }, { "y", "Up and down" } }) do
    local l = U.Text(S.place, 12, "soft"); l:SetPoint("TOPLEFT", 92, -(i - 1) * 38); l:SetText(n[2])
    local e = U.Edit(S.place, 62, "0", function(v) v = tonumber(v); if v and P.part then set(n[1], v ~= 0 and A.Clamp(A.Round(v), -600, 600) or nil) end end); e:SetPoint("TOPLEFT", 118, -14 - (i - 1) * 38); e:SetHeight(22); S[n[1]] = e
    for j, d in ipairs({ -1, 1 }) do local b = U.Button(S.place, d < 0 and "-" or "+", 22, function() if P.part then set(n[1], (get(P.kind, P.part, n[1]) or 0) + d * (IsShiftKeyDown() and 10 or 1)) end end, 22); b:SetPoint("TOPLEFT", d < 0 and 92 or 184, -14 - (i - 1) * 38) end
  end
  local function slide(key, lo, hi, st, def, show, y) local s = U.Slider(side, SIDE, lo, hi, st, function() return P.part and get(P.kind, P.part, key) or def end, function(v) if P.part then put(P.kind, P.part, key, v ~= def and v or nil); sync() end end, show); s:SetPoint("TOPLEFT", 0, y); s.slider:HookScript("OnMouseDown", mark); return s end
  local pc = function(v) return ("%d%%"):format(v * 100 + 0.5) end
  S.sl = lab("Size", -118); S.s = slide("s", 0.3, 4, 0.05, 1, pc, -134); lab("Strength", -160); S.o = slide("o", 0.05, 1, 0.05, 1, pc, -176)
  lab("Shown", -204); S.when = U.Choice(side, 150, { { "always", "Always" }, { "fight", "Only in fights" }, { "calm", "Only outside fights" } }, function() return P.part and get(P.kind, P.part, "when") or "always" end, function(v) set("when", v ~= "always" and v or nil) end); S.when:SetPoint("TOPRIGHT", 0, -199)
  S.cl = lab("Colour of the letters", -234); S.col = U.Swatch(side, function() return P.part and get(P.kind, P.part, "col") or "ffffff" end, function(v) if GetTime() - (P.inked or 0) > 1 then mark() end P.inked = GetTime(); put(P.kind, P.part, "col", v); sync() end); S.col:SetPoint("TOPRIGHT", 0, -230)
  S.own = U.Button(side, "Its own", 62, function() set("col", nil) end, 22); S.own:SetPoint("RIGHT", S.col, "LEFT", -6, 0)
  S.all = U.Button(side, "The same on all", 114, function() mark(); local v = A.db.ed[P.kind] and A.db.ed[P.kind][P.part]; for _, k in ipairs(cfg.kinds) do A.db.ed[k[1]] = A.db.ed[k[1]] or {}; A.db.ed[k[1]][P.part] = A.Copy(v) end sync() end, 24); S.all:SetPoint("TOPLEFT", 0, -262); S.all:SetShown(#cfg.kinds > 1)
  S.back = U.Button(side, "Part as it came", 114, function() mark(); if A.db.ed[P.kind] then A.db.ed[P.kind][P.part] = nil end sync() end, 24); S.back:SetPoint("TOPRIGHT", 0, -262)
  -- and the settings of the whole thing under it
  S.w = U.Scroll(side); S.w:SetPoint("TOPLEFT", 0, -296); S.w:SetPoint("BOTTOMRIGHT", 0, 30); S.lines = E.Lines(S.w, SIDE, sync)
  S.reset = U.Button(side, "Everything as it came", SIDE, function() mark(); A.db.ed[P.kind] = nil; sync() end, 24); S.reset:SetPoint("BOTTOMLEFT", 0, 2)
  local function whole() if S.of ~= P.kind then S.of = P.kind; S.lines:Fill(P.kind, cfg.rows and cfg.rows(P.kind) or {}, A) else S.lines:Read() end end
  function P:Side()
    local o = obj(); if not o then return end
    if not (P.part and o.parts[P.part]) then P.part = o.parts[1] and o.parts[1].id end
    local p = o.parts[P.part]; if not p then return end
    S.t:SetText(p.label); S.show:Read(); S.s:Read(); S.o:Read(); S.when:Read(); S.col:Read(); pick:Read()
    S.place:SetShown(not p.o.noMove); S.s:SetShown(not p.o.noSize); S.sl:SetShown(not p.o.noSize)
    for _, k in ipairs({ "x", "y" }) do if not S[k].box:HasFocus() then S[k].box:SetText(tostring(get(P.kind, P.part, k) or 0)) end end
    for _, w in ipairs({ S.cl, S.col }) do w:SetShown(p.o.text and true or false) end S.own:SetShown(p.o.text and get(P.kind, P.part, "col") ~= nil)
    P.gridB:Mark(A.sv.global.edGrid ~= false); P.undoB:SetAlpha(#undo > 0 and 1 or 0.4)
    whole()
  end
  function P:Read() if many then many:Read() end for _, b in ipairs(chips) do b:Mark(b.k == P.kind) end if row:IsVisible() then P:Draw() end end
  function P:Height() return H end
  P.obj, P.hits, P.S, P.stage = obj, hits, S, stage
  row:SetHeight(H)
  return P
end
