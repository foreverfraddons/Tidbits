-- Moving pieces: drag, snap to the middle, the edges and each other, arrow keys, size with the wheel, tie to another piece.
local ADDON, A = ...
local U, hub = A.UI, A.hub
A.pieces, A.pieceOrder = {}, {}

-- where a frame's middle is, counted from the middle of the screen, in the screen's own units
local function spot(f)
  local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  local x, y = f:GetCenter()
  if not x then return end
  local cx, cy = UIParent:GetCenter()
  return x * s - cx, y * s - cy, (f:GetWidth() or 0) * s, (f:GetHeight() or 0) * s
end
A.Spot = spot
-- what you see of a piece: its frame, or only the part of it that shows (o.bounds gives that from the middle of the frame: x, y, w, h)
local function seen(p)
  local x, y, w, h = spot(p.frame)
  if x and p.o.bounds then local ok, dx, dy, w2, h2 = pcall(p.o.bounds); if ok and dx then return x + dx, y + dy, w2, h2, dx, dy end end
  return x, y, w, h, 0, 0
end
A.Seen = seen
-- label: what the player reads. x, y: where its middle sits when nothing was moved. o.size = settings path for the mouse wheel, o.on() = is it in use
function A:Piece(key, frame, label, x, y, o)
  local p = { key = key, id = A.cfg.slug .. ":" .. key, frame = frame, label = label, x = x, y = y, o = o or {}, addon = A }
  if not A.pieces[key] then A.pieceOrder[#A.pieceOrder + 1] = key end
  A.pieces[key] = p
  -- (what belongs to a piece besides its place is kept in every copy and own layout too: its size, and what o.keep names)
  if p.o.size then A.keepKeys[p.o.size] = true end
  for _, k in ipairs(p.o.free or {}) do A.keepKeys[k] = true end for _, k in ipairs(p.o.keep or {}) do A.keepKeys[k] = true end
  hub.movers[p.id] = p
  frame:SetMovable(true)
  if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
  A:Place(key)
  return p
end
local function put(p)
  local f, db = p.frame, A.db
  local x, y = p.x, p.y
  local at, tie = db.pos[p.key], db.ties[p.key]
  if type(at) == "table" and tonumber(at[1]) and tonumber(at[2]) then x, y = at[1], at[2] end
  if type(tie) == "table" then
    local to = hub.movers[tie.to]
    if to and to.frame and to ~= p then
      local tx, ty = spot(to.frame)
      if tx then x, y = tx + (tonumber(tie.x) or 0), ty + (tonumber(tie.y) or 0) end
    end
  end
  local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  if s <= 0 then s = 1 end
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
  p.nowx, p.nowy = x, y
  if p.o.placed then p.o.placed(x, y, type(at) == "table" or type(tie) == "table") end
end
function A:Place(key)
  local p = A.pieces[key]
  if not (p and A.db) then return end
  if p.o.docked and p.o.docked() then return end          -- (stands where its own addon puts it)
  if p.frame.IsProtected and p.frame:IsProtected() then A:Safe("place:" .. key, function() put(p) end) else A.Try(put, p) end
end
local depth = 0
-- pieces tied to this one, in any of our addons, come along
local function follow(id)
  if depth > 6 then return end
  depth = depth + 1
  for _, q in pairs(hub.movers) do
    local t = q.addon.db and q.addon.db.ties[q.key]
    if t and t.to == id then q.addon:Place(q.key); follow(q.id) end
  end
  depth = depth - 1
end
function A:PlaceAll()
  if not A.db then return end
  for _, key in ipairs(A.pieceOrder) do A:Place(key) end
  for _, key in ipairs(A.pieceOrder) do follow(A.pieces[key].id) end
end
function A:MoveTo(key, x, y)
  local p = A.pieces[key]
  if not p then return end
  if p.o.docked and p.o.undock and p.o.docked() then p.o.undock() end          -- (it stood where something else put it: from now on it is ours)
  local tie = A.db.ties[key]
  if tie then
    local to = hub.movers[tie.to]
    local tx, ty = to and spot(to.frame)
    if tx then tie.x, tie.y = A.Round(x - tx), A.Round(y - ty) end
  end
  A.db.pos[key] = { A.Round(x), A.Round(y) }
  if A.lookKeys.pos then A.db.look = "custom" end
  A:Place(key)
  follow(p.id)
  A:Fire("MOVED", key)
end
local function reaches(from, id, n)
  local q = hub.movers[from]
  local t = q and q.addon.db and q.addon.db.ties[q.key]
  if not t or (n or 0) > 20 then return false end
  return t.to == id or reaches(t.to, id, (n or 0) + 1)
end
function A:Tie(key, id)
  local p = A.pieces[key]
  if not p then return false end
  if not id then A.db.ties[key] = nil; A:Fire("MOVED", key); return true end
  if id == p.id or reaches(id, p.id) or not hub.movers[id] then return false end     -- (never in a circle)
  local x, y = spot(p.frame)
  local tx, ty = spot(hub.movers[id].frame)
  if not (x and tx) then return false end
  A.db.ties[key] = { to = id, x = A.Round(x - tx), y = A.Round(y - ty) }
  A:Fire("MOVED", key)
  return true
end
function A:ResetPlace(key)
  A.db.pos[key], A.db.ties[key] = nil, nil
  local p = A.pieces[key]; if p and p.o.back then p.o.back() end
  A:Place(key)
  follow(A.pieces[key].id)
  A:Fire("MOVED", key)
end

-- nearest line to snap to: returns the new middle, and the line that was hit
local SNAP = 8
function A:Snap(p, fx, fy)
  local _, _, w, h, ox, oy = seen(p); ox, oy = ox or 0, oy or 0
  local x, y = fx + ox, fy + oy          -- (the middle of what shows; given back as the middle of the frame)
  local g = hub.gridSnap
  if g then          -- (on a grid: the edge or the middle that is nearest to a line goes onto it)
    local function near(at, half)
      local best, line, d
      for _, o in ipairs({ -half, 0, half }) do local l = math.floor((at + o) / g + 0.5) * g; local e = math.abs(l - at - o); if not d or e < d - 0.01 then best, line, d = l - o, l, e end end
      return best, line
    end
    local nx, lx = near(x, w / 2); local ny, ly = near(y, h / 2)
    return nx - ox, ny - oy, lx, ly
  end
  local sw, sh = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
  local bx, by, dx, dy = nil, nil, SNAP, SNAP
  local lineX, lineY
  local function tryX(pos, line) local d = math.abs(pos - x); if d < dx then dx, bx, lineX = d, pos, line end end
  local function tryY(pos, line) local d = math.abs(pos - y); if d < dy then dy, by, lineY = d, pos, line end end
  tryX(0, 0); tryY(0, 0)
  tryX(-sw + w / 2, -sw); tryX(sw - w / 2, sw); tryY(-sh + h / 2, -sh); tryY(sh - h / 2, sh)
  for id, q in pairs(hub.movers) do
    if id ~= p.id and q.frame:IsShown() and not (q.addon.db and q.addon.db.ties[q.key] and q.addon.db.ties[q.key].to == p.id) then
      local qx, qy, qw, qh = seen(q)
      if qx then
        local l, r, b, t = qx - qw / 2, qx + qw / 2, qy - qh / 2, qy + qh / 2
        if math.abs(qy - y) < 260 then
          tryX(qx, qx); tryX(l + w / 2, l); tryX(r - w / 2, r); tryX(l - w / 2, l); tryX(r + w / 2, r)
        end
        if math.abs(qx - x) < 400 then
          tryY(qy, qy); tryY(b + h / 2, b); tryY(t - h / 2, t); tryY(b - h / 2, b); tryY(t + h / 2, t)
        end
      end
    end
  end
  return (bx or x) - ox, (by or y) - oy, bx and lineX, by and lineY
end

-- ---------------------------------------------------------------- the boxes you drag
local lines
local function guides(lx, ly)
  if not lines then
    lines = CreateFrame("Frame", nil, UIParent)
    lines:SetAllPoints(); lines:SetFrameStrata("TOOLTIP")
    lines.v = U.Flat(lines, "good", 0.8, "OVERLAY"); lines.v:SetWidth(1)
    lines.h = U.Flat(lines, "good", 0.8, "OVERLAY"); lines.h:SetHeight(1)
  end
  lines.v:SetShown(lx ~= nil); lines.h:SetShown(ly ~= nil)
  if lx then lines.v:ClearAllPoints(); lines.v:SetPoint("TOP", lines, "TOP", lx, 0); lines.v:SetPoint("BOTTOM", lines, "BOTTOM", lx, 0) end
  if ly then lines.h:ClearAllPoints(); lines.h:SetPoint("LEFT", lines, "LEFT", 0, ly); lines.h:SetPoint("RIGHT", lines, "RIGHT", 0, ly) end
end
-- the least and the most of a size that no page names by its path: from the lines of the editor
local found = {}
local function limits(path, v)
  if not found[path] then
    local ed = A.cfg.editor
    if ed and ed.rows then for _, k in ipairs(ed.kinds) do for _, o in ipairs(ed.rows(k[1]) or {}) do if o[1] == "slider" and o[2] == path then found[path] = { o[4], o[5] } end end end end
    found[path] = found[path] or (type(v) == "number" and v > 10 and { 10, 1000 } or { 0.5, 2 })
  end
  return found[path]
end
-- the size of a piece: a setting of its addon. Returns now, as it came, least, most, step
-- least, most and step of any number setting
function A:Room(path, v) local l = A.limits[path] or limits(path, v); return l[1], l[2], l[2] > 10 and 1 or 0.05 end
function A:SizeOf(p)
  local path = p.o.size
  if not path then return end
  local d = A.cfg.defaults; for k in path:gmatch("[^%.]+") do d = type(d) == "table" and d[tonumber(k) or k] or nil end
  local v = A:Get(path); local lim = A.limits[path] or limits(path, v)
  if type(v) ~= "number" then return end
  return v, type(d) == "number" and d or v, lim[1], lim[2], lim[2] > 10 and 1 or 0.05
end
function A:SizeTo(p, v)
  local now, _, lo, hi, step = A:SizeOf(p); if not now then return end
  v = A.Clamp(math.floor(v / step + 0.5) * step, lo, hi)
  if math.abs(v - now) < 0.001 then return end
  A:Set(p.o.size, v); A:Fire("MOVED", p.key)
  C_Timer.After(0.05, function() A:FitBoxes(); if hub.onSized then hub.onSized() end end)
end
local STEP = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local function box(p)
  local b = CreateFrame("Button", nil, UIParent)
  p.box = b
  b:SetFrameStrata("FULLSCREEN")
  b.bg = U.Flat(b, "accent", 0.12); b.bg:SetAllPoints()
  b.edge = U.Edge(b, "accent", 1)
  b.name = U.WorldText(b, 13, "gold", true); b.name:SetPoint("CENTER"); b.name:SetText(p.label)
  b.at = U.WorldText(b, 11, "text"); b.at:SetPoint("TOP", b, "BOTTOM", 0, -3)
  -- its name: in the box, and above it with its size while you point at it or have chosen it
  b.pct = U.WorldText(b, 11, "gold"); b.pct:SetPoint("LEFT", b.name, "RIGHT", 6, 0)
  function b:Look(over)
    local me = hub.picked == p or over
    b.name:ClearAllPoints(); if me then b.name:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 1, 3) else b.name:SetPoint("CENTER") end
    local v, d = A:SizeOf(p); b.pct:SetText(me and p.o.free and ("%d x %d"):format(p.frame:GetWidth() + 0.5, p.frame:GetHeight() + 0.5) or me and v and d and d ~= 0 and ("%d%%"):format(v / d * 100 + 0.5) or "")
    b.at:SetShown(me and true or false); b.bg:SetAlpha(me and 1 or 0.6); if b.grip then b.grip:SetShown(me and true or false) end
  end
  if p.o.free then          -- pull the corner: width and height each on their own, the upper left corner stays
    local g = CreateFrame("Button", nil, b); b.grip = g; g:SetSize(18, 18); g:SetPoint("BOTTOMRIGHT", 3, -3); g:SetFrameLevel(b:GetFrameLevel() + 5)
    g.t = g:CreateTexture(nil, "OVERLAY"); g.t:SetAllPoints(); g.t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); g.h = g:CreateTexture(nil, "HIGHLIGHT"); g.h:SetAllPoints(); g.h:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    local function mouse() local cx, cy = GetCursorPosition(); local s = UIParent:GetEffectiveScale(); local mx, my = UIParent:GetCenter(); return cx / s - mx, cy / s - my end
    g:SetScript("OnMouseDown", function()
      if p.o.docked and p.o.undock and p.o.docked() then p.o.undock() end
      local x, y, w, h = spot(p.frame); if not x then return end
      local l, t = x - w / 2, y + h / 2; local mx, my = mouse(); local dx, dy = x + w / 2 - mx, y - h / 2 - my; local lw, lh
      g:SetScript("OnUpdate", function()
        local nx, ny = mouse(); local function fit(path, v) local lo, hi = A:Room(path, v); return A.Clamp(math.floor(v + 0.5), lo, hi) end
        local nw, nh = fit(p.o.free[1], nx + dx - l), fit(p.o.free[2], t - ny - dy)
        if nw == lw and nh == lh then return end lw, lh = nw, nh
        A:Set(p.o.free[1], nw); A:Set(p.o.free[2], nh); if p.o.resize then p.o.resize(nw, nh) end A:MoveTo(p.key, l + nw / 2, t - nh / 2); b:Fit(); b:Look(true)
      end)
    end)
    local function stop() if g:GetScript("OnUpdate") then g:SetScript("OnUpdate", nil); A:FitBoxes(); if hub.onSized then hub.onSized() end end end
    g:SetScript("OnMouseUp", stop); g:SetScript("OnHide", stop); g:SetScript("OnEnter", function() b:Look(true) end); g:SetScript("OnLeave", function() b:Look(false) end)
  elseif p.o.size then          -- pull the corner: bigger or smaller, the middle stays
    local g = CreateFrame("Button", nil, b); b.grip = g; g:SetSize(18, 18); g:SetPoint("BOTTOMRIGHT", 3, -3); g:SetFrameLevel(b:GetFrameLevel() + 5)
    g.t = g:CreateTexture(nil, "OVERLAY"); g.t:SetAllPoints(); g.t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); g.h = g:CreateTexture(nil, "HIGHLIGHT"); g.h:SetAllPoints(); g.h:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    local function far() local cx, cy = GetCursorPosition(); local s = UIParent:GetEffectiveScale(); local x, y = seen(p); local mx, my = UIParent:GetCenter(); return math.max(8, math.sqrt((cx / s - mx - x) ^ 2 + (cy / s - my - y) ^ 2)) end
    g:SetScript("OnMouseDown", function() local v0, d0 = A:SizeOf(p), far(); if not v0 then return end g:SetScript("OnUpdate", function() A:SizeTo(p, v0 * far() / d0) end) end)
    local function stop() if g:GetScript("OnUpdate") then g:SetScript("OnUpdate", nil); A:FitBoxes() end end
    g:SetScript("OnMouseUp", stop); g:SetScript("OnHide", stop); g:SetScript("OnEnter", function() b:Look(true) end); g:SetScript("OnLeave", function() b:Look(false) end)
  end
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:EnableMouseWheel(true)
  b:EnableKeyboard(false)
  function b:Fit()
    local x, y, w, h, dx, dy = seen(p)
    if not x then b:Hide(); return end
    b:ClearAllPoints(); b:SetPoint("CENTER", UIParent, "CENTER", x, y)
    b:SetSize(math.max(w, 24), math.max(h, 16))
    local tie = A.db.ties[p.key]
    local to = tie and hub.movers[tie.to]
    b.at:SetText(("%d, %d%s"):format(A.Round(x - dx), A.Round(y - dy), to and ("  tied to " .. to.label) or ""))
  end
  b:SetScript("OnMouseDown", function(_, btn)
    if btn ~= "LeftButton" then return end
    if hub.tying then return end
    local cx, cy = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    local x, y = spot(p.frame)
    b.grab = { cx / s - x, cy / s - y }
    b.moved = nil
    b:SetScript("OnUpdate", function()
      local mx, my = GetCursorPosition()
      local nx, ny = mx / s - b.grab[1], my / s - b.grab[2]
      if not b.moved and math.abs(nx - x) < 3 and math.abs(ny - y) < 3 then return end
      b.moved = true
      local lx, ly
      if not IsShiftKeyDown() then nx, ny, lx, ly = A:Snap(p, nx, ny) end
      guides(lx, ly)
      A:MoveTo(p.key, nx, ny)
      A:FitBoxes()
    end)
  end)
  local function drop() b:SetScript("OnUpdate", nil); b.grab = nil; guides() end
  b:SetScript("OnMouseUp", function(_, btn)
    local held = b.grab ~= nil; drop()
    if btn == "LeftButton" and held and not hub.tying then A:PickBox(p) end          -- (a click, and also a drag: what you had hold of is the chosen one)
  end)
  b:SetScript("OnHide", drop)
  b:SetScript("OnClick", function(_, btn)
    local t = hub.tying
    if t then
      hub.tying = nil
      if t ~= p then
        if not t.addon:Tie(t.key, p.id) then A:Print("those two are already tied the other way round.") end
        t.addon:FitBoxes()
      end
      A:PickBox(p)
      return
    end
    if btn == "RightButton" then A:ResetPlace(p.key); A:FitBoxes() end
  end)
  b:SetScript("OnMouseWheel", function(_, d)
    if p.o.docked and p.o.docked() then return end
    local v, _, _, _, step = A:SizeOf(p)
    if v then A:SizeTo(p, v + d * step) end
  end)
  b:SetScript("OnKeyDown", function(_, key)
    local s = STEP[key]
    if InCombatLockdown() then return end
    b:SetPropagateKeyboardInput(not s and key ~= "ESCAPE")
    if s then
      local n = IsShiftKeyDown() and 10 or 1
      local x, y = spot(p.frame)
      A:MoveTo(p.key, x + s[1] * n, y + s[2] * n)
      A:FitBoxes()
    elseif key == "ESCAPE" then
      if hub.endArrange then hub.endArrange() else A:Arrange(false) end
    end
  end)
  b:HookScript("OnEnter", function() b:Look(true) end); b:HookScript("OnLeave", function() b:Look(false) end)
  b:Look(false)
  U.Hint(b, p.label, "Click for its settings. Drag to move, hold Shift to not snap. Arrow keys move the chosen piece one step, with Shift ten." ..
    (p.o.free and " Pull the corner for its size." or p.o.size and " Pull the corner or turn the wheel for its size." or "") .. " Right-click puts it back.")
  return b
end
function A:FitBoxes()
  for _, q in pairs(hub.movers) do if q.box and q.box:IsShown() then q.box:Fit() end end
end
function A:PickBox(p)
  hub.picked = p
  for _, q in pairs(hub.movers) do
    if q.box then q.box.edge:Key(q == p and "gold" or "accent"); if not InCombatLockdown() then q.box:EnableKeyboard(q == p) end end
  end
  for _, q in pairs(hub.movers) do if q.box and q.box.Look then A.Try(q.box.Look, q.box, false) end end          -- (one that goes wrong must not keep the panel shut)
  A:Fire("PICKED", p)
  if p then p.addon:PiecePanel(p) end
  if hub.onPick then A.Try(hub.onPick, p) end
end
local function bar()
  local f = U.Panel(UIParent, "bg", "accent")
  A.arrangeBar = f
  f:SetFrameStrata("TOOLTIP"); f:SetSize(560, 44); f:SetPoint("TOP", 0, -60); f:EnableMouse(true)
  f.text = U.Text(f, 13, "text"); f.text:SetPoint("LEFT", 14, 0); f.text:SetText("Drag the pieces of " .. A.cfg.name .. " where you want them.")
  local done = U.Button(f, "Done", 80, function() A:Arrange(false) end); done:SetPoint("RIGHT", -9, 0)
  local tie = U.Button(f, "Tie to...", 90, function()
    if not hub.picked then A:Print("click a piece first, then Tie, then the piece it should follow."); return end
    local p = hub.picked
    if p.addon.db.ties[p.key] then p.addon:Tie(p.key); p.addon:FitBoxes(); A:Print(p.label .. " stands on its own again.")
    else hub.tying = p; A:Print("now click the piece that " .. p.label .. " should follow.") end
  end)
  tie:SetPoint("RIGHT", done, "LEFT", -6, 0)
end
-- alone (without CollectiveUI): what the chosen piece offers, at the right edge
local panel
function A:PiecePanel(p)
  local same = panel and p and panel.of == p.id and panel:IsShown()
  if same then panel.l:Read() return end          -- (still the same piece: what you opened stays open)
  if panel then panel:Hide() end
  if not p or not A.arranging or hub.endArrange then return end
  local list, a = A.E.PanelOf(p)
  if not list then return end
  if not panel then
    panel = U.Panel(UIParent, "bg", "accent"); panel:SetFrameStrata("TOOLTIP"); panel:SetWidth(270); panel:SetPoint("RIGHT", -20, 0); panel:EnableMouse(true)
    panel.t = U.Text(panel, 14, "accent", true); panel.t:SetPoint("TOPLEFT", 12, -12); panel.t:SetPoint("RIGHT", -12, 0); panel.t:SetWordWrap(false)
    panel.s = U.Scroll(panel); panel.s:SetPoint("TOPLEFT", 12, -38); panel.s:SetPoint("BOTTOMRIGHT", -8, 10); panel.l = A.E.Lines(panel.s, 246, function() C_Timer.After(0.05, function() A:FitBoxes() end) end); panel.l.fold = true
    panel.l.sized = function(h) panel:SetHeight(math.min(520, h + 56)) end
  end
  panel.t:SetText(p.label); panel.of = p.id; panel:Show(); panel.l:Fill(p.id, list, a)
end
function A:Arrange(on, quiet)
  if on and not quiet and hub.startArrange and not hub.endArrange then return hub.startArrange(A) end          -- (all addons together have one editor)
  if on and InCombatLockdown() then A:Print("not during a fight."); return false end
  on = on and true or false
  if on and not A:Live() then if not quiet then A:Print(A.held and "it rests while " .. A.held .. " does this job." or "switch it on first.") end return false end
  if A.arranging == on then return true end
  A.arranging = on
  if A.OnArrange then A.Try(A.OnArrange, on) end          -- (shows examples, so there is something to move)
  for _, key in ipairs(A.pieceOrder) do
    local p = A.pieces[key]
    local use = on and (not p.o.on or p.o.on())
    if use then
      local b = p.box or box(p)
      b:Show(); b:Fit()
    elseif p.box then
      if not InCombatLockdown() then p.box:EnableKeyboard(false) end
      p.box:Hide()
    end
  end
  if on then hub.picked = nil else hub.tying = nil; guides(); A:PiecePanel() end
  if not quiet then
    if on and not A.arrangeBar then bar() end
    if A.arrangeBar then A.arrangeBar:SetShown(on) end
  elseif A.arrangeBar then A.arrangeBar:Hide() end
  A:Fire("ARRANGE", on)
  return true
end
A:Always("PLAYER_REGEN_DISABLED", function()
  if A.arranging and not hub.endArrange then A:Arrange(false); A:Print("a fight started: moving pieces stopped, everything stays where you put it.") end
end)
