-- Colours, texts, panels and controls. Our own drawings only.
local ADDON, A = ...
local U = {}
A.UI = U
local M = A.MEDIA .. "Kit\\"
U.M = M
U.FONT, U.BOLD = M .. "Overpass-Regular.ttf", M .. "Overpass-Bold.ttf"
U.BASE = { bg = "131210", panel = "1d1e20", line = "3a3632", accent = "e0a87f", gold = "f0c060", text = "ffffff", soft = "a6a6a6",
  good = "40ff59", bad = "ff5c4d", head = "0c0b0a", foot = "070707", chosen = "342923", button = "ffec78", hover = "2a2725" }
U.c = {}
local function hex(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end
U.Hex = hex
function U.ToHex(r, g, b) return ("%02x%02x%02x"):format(A.Round(r * 255), A.Round(g * 255), A.Round(b * 255)) end
-- regions remember which colour they wear, so another palette can be put on while the game runs
local worn = setmetatable({}, { __mode = "k" })
local function paint(r)
  local w = worn[r]
  if not w then return end
  local h = U.c[w[1]] or w[1]
  local cr, cg, cb = hex(h)
  if w[3] == "text" then r:SetTextColor(cr, cg, cb, w[2]) elseif w[3] == "flat" then r:SetColorTexture(cr, cg, cb, w[2]) else r:SetVertexColor(cr, cg, cb, w[2]) end
end
function U.Wear(r, key, alpha, kind)
  local w = worn[r]
  if w then w[1], w[2], w[3] = key, alpha or 1, kind or w[3] else worn[r] = { key, alpha or 1, kind } end
  paint(r)
end
function U.Repaint(r) if not worn[r] then return false end paint(r) return true end
function U.Palette(p)
  for k, v in pairs(U.BASE) do U.c[k] = p and type(p[k]) == "string" and p[k]:match("^%x%x%x%x%x%x$") or v end
  for r in pairs(worn) do paint(r) end
end
U.Palette(A.hub.palette)

function U.Text(parent, size, key, bold)
  local t = parent:CreateFontString(nil, "OVERLAY")
  if not t:SetFont(bold and U.BOLD or U.FONT, size or 13, "") then t:SetFont(STANDARD_TEXT_FONT, size or 13, "") end
  t:SetJustifyH("LEFT")
  U.Wear(t, key or "text", 1, "text")
  return t
end
-- for names of players and things: the game's own font knows every alphabet
function U.NameText(parent, size, key)
  local t = parent:CreateFontString(nil, "OVERLAY")
  t:SetFont(STANDARD_TEXT_FONT, size or 13, "")
  t:SetJustifyH("LEFT")
  U.Wear(t, key or "text", 1, "text")
  return t
end
-- text on the game world: a thin dark edge keeps it readable on snow
function U.WorldText(parent, size, key, bold)
  local t = U.Text(parent, size, key, bold)
  t:SetFont(bold and U.BOLD or U.FONT, size or 13, "OUTLINE")
  return t
end
-- writes a text anew, also when it is the same: the game then lays it out again
function U.Say(t, s) t:SetText(""); t:SetText(s) end
function U.Flat(parent, key, alpha, layer)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  U.Wear(t, key, alpha, "flat")
  return t
end
-- ---------------------------------------------------------------- roundness: one number (0 to 12) for everything this addon draws
-- or for all our addons at once, when The Collective says so (hub.round)
local shaped, clips, hosts, fresh = setmetatable({}, { __mode = "k" }), {}, {}, nil
function U.Roundness() local r = tonumber(A.hub.round) or A.db and tonumber(A.db.round) or 5; return A.Clamp(math.floor(r + 0.5), 0, 12) end
local function plainSize(o) local w, h = o:GetSize(); return A.Plain(w, 0) or 0, A.Plain(h, 0) or 0 end
local function shape(t)
  local w, h = plainSize(t); local r, m = U.Roundness(), math.min(w, h)
  if m > 0 then r = math.min(r, math.max(0, math.floor(m / 2) - 1)) end          -- (never rounder than it is tall)
  local s = shaped[t]; local file = s .. r
  if t.roundIs == file then return end
  t.roundIs = file; t:SetTexture(M .. file); local g = math.min(r + 3, 15); if t.SetTextureSliceMargins then t:SetTextureSliceMargins(g, g, g, g) end
end
-- cuts the corners off a picture or a bar. host: whose corners (itself, its bar, or a frame round several of them); size: when it is known beforehand
local function clip(c)
  local w, h = plainSize(c.host); if c.size then w, h = c.size, c.size end
  local m, r = math.min(w, h), U.Roundness()
  if m <= 0 then return end
  local k = r > 0 and not c.off and A.Clamp(math.floor(r / (m / 2) * 8 + 0.5), 1, 8) or 0
  local tall = h > w
  if c.k == k and c.m == m and c.tall == tall then return end
  c.k, c.m, c.tall = k, m, tall
  if k == 0 then if c.on then c.on = nil; c.t:RemoveMaskTexture(c.a); c.t:RemoveMaskTexture(c.b) end return end
  if not c.a then local p = c.t:GetParent(); c.a, c.b = p:CreateMaskTexture(), p:CreateMaskTexture() end
  c.a:SetTexture(M .. (tall and "cT" or "cL") .. k, "CLAMPTOWHITE", "CLAMPTOWHITE"); c.b:SetTexture(M .. (tall and "cB" or "cR") .. k, "CLAMPTOWHITE", "CLAMPTOWHITE")
  c.a:ClearAllPoints(); c.b:ClearAllPoints(); c.a:SetPoint("TOPLEFT", c.host); c.b:SetPoint("BOTTOMRIGHT", c.host)
  if tall then c.a:SetPoint("TOPRIGHT", c.host); c.b:SetPoint("BOTTOMLEFT", c.host); c.a:SetHeight(m); c.b:SetHeight(m) else c.a:SetPoint("BOTTOMLEFT", c.host); c.b:SetPoint("TOPRIGHT", c.host); c.a:SetWidth(m); c.b:SetWidth(m) end
  if not c.on then c.on = true; c.t:AddMaskTexture(c.a); c.t:AddMaskTexture(c.b) end
end
local function soon() if fresh then return end fresh = true; C_Timer.After(0, function() fresh = nil; U.Reround() end) end
function U.Reround() for t in pairs(shaped) do A.Try(shape, t) end for _, c in pairs(clips) do A.Try(clip, c) end for _, fn in ipairs(U.onRound) do A.Try(fn) end end
U.onRound = {}
A:Listen("SETTING", function(p) if p == "round" then soon() end end)
for _, m in ipairs({ "PROFILE", "LOOK", "REFRESHED" }) do A:Listen(m, soon) end
function U.Shape(t, kind) shaped[t] = kind; if kind then shape(t); soon() end return t end
function U.Clip(t, host, size)
  host = host or t
  local c = clips[t]
  if not c then c = { t = t }; clips[t] = c end
  if c.host ~= host then
    c.host = host; c.k = nil
    if host.HookScript and host:GetObjectType() ~= "Texture" and not hosts[host] then hosts[host] = {}; host:HookScript("OnSizeChanged", function(h) for q in pairs(hosts[h]) do A.Try(clip, q) end end) end          -- (noted here, never on the frame: it can be one of the game's)
    if hosts[host] then hosts[host][c] = true end
  end
  c.size = size; A.Try(clip, c); soon()
  return t
end
function U.NoClip(t, off) local c = clips[t]; if c then c.off = off and true or nil; c.k = nil; A.Try(clip, c) end end
-- the dark sweep of a cooldown gets the same corners
function U.Sweep(cd, size) local function go() local r = U.Roundness(); local s = size or A.Plain((cd:GetWidth())) or 0; if s <= 0 then s = 32 end local k = r > 0 and A.Clamp(math.floor(r / (s / 2) * 8 + 0.5), 1, 8) or 0; cd:SetSwipeTexture(k > 0 and M .. "q" .. k or "Interface\\Buttons\\WHITE8X8", 0, 0, 0, 0.72) end go(); table.insert(U.onRound, go) end
-- a rounded shape that keeps its corners at any size
function U.Round(parent, key, alpha, layer, file)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  U.Shape(t, file == "edge" and "e" or "r")
  U.Wear(t, key, alpha, "tint")
  return t
end
function U.Panel(parent, key, line, alpha)
  local f = CreateFrame("Frame", nil, parent)
  f.bg = U.Round(f, key or "panel", alpha or 1)
  f.bg:SetAllPoints()
  if line ~= false then
    f.edge = U.Round(f, line or "line", 1, "BORDER", "edge")
    f.edge:SetAllPoints()
  end
  return f
end
function U.Pic(parent, file, size, key, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetTexture(M .. file)
  t:SetSize(size, size)
  if key then U.Wear(t, key, 1, "tint") end
  return t
end
-- the game's own picture of a spell or item, border cut off. Never give these a filter mode: the client crashes on it.
function U.Icon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size)
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  return U.Clip(t)
end

-- ---------------------------------------------------------------- hints
function U.Hint(f, title, text)
  f.hintT, f.hintB = title, text
  if f.hinted then return end
  f.hinted = true
  f:HookScript("OnEnter", function(self)
    if not self.hintB and not self.hintT then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(self.hintT or "", hex(U.c.gold))
    if self.hintB then GameTooltip:AddLine(self.hintB, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  f:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ---------------------------------------------------------------- controls. get() and set(value) come from whoever builds them; f:Read() shows the current value
function U.Button(parent, label, w, fn, h)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w or 110, h or 26)
  b.bg = U.Round(b, "panel"); b.bg:SetAllPoints()
  b.edge = U.Round(b, "line", 1, "BORDER", "edge"); b.edge:SetAllPoints()
  b.text = U.Text(b, 13, "button")
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetText(label)
  b:SetScript("OnEnter", function() U.Wear(b.bg, "hover"); U.Wear(b.edge, "accent") end)
  b:SetScript("OnLeave", function() U.Wear(b.bg, b.on and "chosen" or "panel"); U.Wear(b.edge, b.on and "accent" or "line") end)
  b:SetScript("OnClick", function(...) if fn then A.Try(fn, ...) end end)
  function b:Mark(on)
    b.on = on
    U.Wear(b.bg, on and "chosen" or "panel"); U.Wear(b.edge, on and "accent" or "line")
  end
  return b
end
function U.Check(parent, get, set)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(38, 20)
  b.bg = U.Round(b, "bg"); b.bg:SetAllPoints()
  b.edge = U.Round(b, "line", 1, "BORDER", "edge"); b.edge:SetAllPoints()
  b.knob = U.Round(b, "soft", 1, "ARTWORK"); b.knob:SetSize(16, 14)
  function b:Read()
    local on = get() and true or false
    b.knob:ClearAllPoints()
    b.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
    U.Wear(b.knob, on and "accent" or "soft")
    U.Wear(b.bg, on and "chosen" or "bg")
  end
  b:SetScript("OnClick", function() set(not get()); b:Read() end)
  b:Read()
  return b
end
function U.Slider(parent, w, lo, hi, step, get, set, show)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w or 240, 22)
  local s = CreateFrame("Slider", nil, f)
  f.slider = s
  s:SetOrientation("HORIZONTAL")
  s:SetPoint("LEFT", 0, 0)
  s:SetSize((w or 240) - 58, 18)
  s:SetMinMaxValues(lo, hi)
  s:SetValueStep(step or 1)
  s:SetObeyStepOnDrag(true)
  local track = U.Flat(s, "line", 1)
  track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
  local thumb = s:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(M .. "dot"); thumb:SetSize(16, 16)
  U.Wear(thumb, "accent", 1, "tint")
  s:SetThumbTexture(thumb)
  local fill = U.Flat(s, "accent", 0.7, "BORDER")
  fill:SetPoint("LEFT"); fill:SetPoint("RIGHT", thumb, "CENTER"); fill:SetHeight(4)
  f.num = U.Text(f, 13, "text")
  f.num:SetPoint("LEFT", s, "RIGHT", 10, 0)
  local quiet
  local function label(v) f.num:SetText(show and show(v) or tostring(v)) end
  s:SetScript("OnValueChanged", function(_, v)
    v = lo + math.floor((v - lo) / (step or 1) + 0.5) * (step or 1)
    v = tonumber(("%.4f"):format(v))
    label(v)
    if not quiet then set(v) end
  end)
  s:EnableMouseWheel(false)
  function f:Read() quiet = true; local v = get() or lo; s:SetValue(v); label(v); quiet = nil end
  f:Read()
  return f
end
-- one open list at a time, for all drop-downs of this addon
local menu
function U.Menu(owner, items, chosen, pick)
  if not menu then
    menu = U.Panel(UIParent, "bg", "accent")
    menu:SetFrameStrata("TOOLTIP")
    menu:EnableMouse(true)
    menu.rows = {}
    menu.catch = CreateFrame("Button", nil, menu)
    menu.catch:SetFrameStrata("FULLSCREEN_DIALOG")
    menu.catch:SetAllPoints(UIParent)
    menu.catch:RegisterForClicks("AnyUp")
    menu.catch:SetScript("OnClick", function() menu:Hide() end)
    menu:Hide()
  end
  if menu:IsShown() and menu.owner == owner then menu:Hide(); return end
  menu.owner = owner
  local w = math.max(owner:GetWidth(), 140)
  for i, it in ipairs(items) do
    local r = menu.rows[i]
    if not r then
      r = CreateFrame("Button", nil, menu)
      r:SetHeight(24)
      r.bg = U.Flat(r, "chosen", 1); r.bg:SetAllPoints()
      r.text = U.Text(r, 13); r.text:SetPoint("LEFT", 10, 0)
      r:SetScript("OnEnter", function() r.bg:SetAlpha(1) end)
      r:SetScript("OnLeave", function() r.bg:SetAlpha(r.mine and 0.7 or 0) end)
      r:SetScript("OnClick", function() menu:Hide(); r.pick(r.value) end)
      menu.rows[i] = r
    end
    r.value, r.pick, r.mine = it[1], pick, it[1] == chosen
    r.text:SetText(it[2])
    U.Wear(r.text, r.mine and "accent" or "text")
    r.bg:SetAlpha(r.mine and 0.7 or 0)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 24)
    r:SetPoint("RIGHT", -4, 0)
    r:Show()
    w = math.max(w, (r.text:GetStringWidth() or 0) + 28)
  end
  for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
  menu:SetSize(w, #items * 24 + 8)
  menu:ClearAllPoints()
  local bottom = owner:GetBottom() or 400
  if bottom - #items * 24 - 12 < 0 then menu:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 2) else menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2) end
  menu:Show()
end
function U.MenuOpen() return menu ~= nil and menu:IsShown() end
function U.CloseMenu() if menu then menu:Hide() end end
function U.Choice(parent, w, items, get, set)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w or 200, 26)
  b.bg = U.Round(b, "bg"); b.bg:SetAllPoints()
  b.edge = U.Round(b, "line", 1, "BORDER", "edge"); b.edge:SetAllPoints()
  b.text = U.Text(b, 13); b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -24, 0); b.text:SetWordWrap(false)
  b.arrow = U.Pic(b, "down", 10, "accent"); b.arrow:SetPoint("RIGHT", -9, 0)
  local function list() return type(items) == "function" and items() or items end
  function b:Read()
    local v = get()
    for _, it in ipairs(list()) do if it[1] == v then b.text:SetText(it[2]); return end end
    b.text:SetText(v == "custom" and "Your own" or tostring(v or ""))
  end
  b:SetScript("OnEnter", function() U.Wear(b.edge, "accent") end)
  b:SetScript("OnLeave", function() U.Wear(b.edge, "line") end)
  b:SetScript("OnClick", function() U.Menu(b, list(), get(), function(v) set(v); b:Read() end) end)
  b:SetScript("OnHide", U.CloseMenu)
  b:Read()
  return b
end
-- a colour: a click opens the game's own colour wheel
function U.Swatch(parent, get, set)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(46, 22)
  b.fill = U.Round(b, "text"); b.fill:SetAllPoints()
  b.edge = U.Round(b, "line", 1, "BORDER", "edge"); b.edge:SetAllPoints()
  function b:Read() U.Wear(b.fill, get() or "ffffff") end
  b:SetScript("OnClick", function()
    local P = ColorPickerFrame
    if not (P and P.SetupColorPickerAndShow) then return end
    local was = get() or "ffffff"
    local r, g, bl = hex(was)
    P:SetupColorPickerAndShow({ r = r, g = g, b = bl, hasOpacity = false,
      swatchFunc = function() set(U.ToHex(P:GetColorRGB())); b:Read() end,
      cancelFunc = function() set(was); b:Read() end })
  end)
  b:Read()
  return b
end
function U.Edit(parent, w, hint, enter)
  local f = U.Panel(parent, "bg", "line")
  f:SetSize(w or 200, 26)
  local e = CreateFrame("EditBox", nil, f)
  f.box = e
  e:SetPoint("TOPLEFT", 9, 0); e:SetPoint("BOTTOMRIGHT", -9, 0)
  e:SetAutoFocus(false)
  e:SetFont(STANDARD_TEXT_FONT, 13, "")
  e:SetTextColor(1, 1, 1)
  f.hint = U.Text(f, 13, "soft"); f.hint:SetPoint("LEFT", 9, 0); f.hint:SetText(hint or "")
  e:SetScript("OnTextChanged", function() f.hint:SetShown((e:GetText() or "") == "") if f.typed then A.Try(f.typed, e:GetText()) end end)
  e:SetScript("OnEscapePressed", function() e:ClearFocus() end)
  e:SetScript("OnEnterPressed", function() e:ClearFocus(); if enter then A.Try(enter, e:GetText()) end end)
  e:SetScript("OnEditFocusGained", function() U.Wear(f.edge, "accent") end)
  e:SetScript("OnEditFocusLost", function() U.Wear(f.edge, "line") end)
  return f
end
function U.Scroll(parent)
  local s = CreateFrame("ScrollFrame", nil, parent)
  local c = CreateFrame("Frame", nil, s)
  s.child = c
  c:SetSize(1, 1)
  s:SetScrollChild(c)
  s.bar = U.Flat(s, "line", 1, "OVERLAY"); s.bar:SetWidth(4); s.bar:Hide()
  local function draw()
    local h, all = s:GetHeight() or 1, c:GetHeight() or 1
    local room = math.max(all - h, 0)
    local at = A.Clamp(s:GetVerticalScroll() or 0, 0, room)
    if at ~= s:GetVerticalScroll() then s:SetVerticalScroll(at) end
    s.bar:SetShown(room > 1)
    if room > 1 then
      local bh = math.max(24, h * h / all)
      s.bar:SetHeight(bh)
      s.bar:ClearAllPoints()
      s.bar:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, -(h - bh) * at / room)
    end
  end
  s.Draw = draw
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, d)
    U.CloseMenu()
    s:SetVerticalScroll(A.Clamp((s:GetVerticalScroll() or 0) - d * 48, 0, math.max((c:GetHeight() or 0) - (s:GetHeight() or 0), 0)))
    draw()
  end)
  s:SetScript("OnSizeChanged", function(_, w) c:SetWidth(w - 12); if s.sized then s.sized(w - 12) end draw() end)
  return s
end
-- a bar with its own background; takes hidden numbers as well
function U.Bar(parent, key, alpha)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetStatusBarTexture(M .. "bar")
  b:SetMinMaxValues(0, 1)
  b:SetValue(1)
  b.back = U.Flat(b, "foot", alpha or 0.7)
  b.back:SetAllPoints()
  -- its corners: its own, or those of the frame it is a part of
  function b:Within(host) U.Clip(b.back, host or b); U.Clip(b:GetStatusBarTexture(), host or b) return b end
  function b:Square(off) U.NoClip(b.back, off); U.NoClip(b:GetStatusBarTexture(), off) end
  b:Within()
  function b:Tint(k) local r, g, bl = hex(U.c[k] or k); b:SetStatusBarColor(r, g, bl) end
  b:Tint(key or "accent")
  return b
end
-- a thin dark line round something on the game world
function U.Edge(f, key, size, alpha, square)
  local e = {}
  size = size or 1
  if not square then          -- (one drawing with round corners)
    local t = f:CreateTexture(nil, "BORDER"); U.Shape(t, size >= 2 and "f" or "e"); U.Wear(t, key or "foot", alpha or 1, "tint"); t:SetPoint("TOPLEFT", -size, size); t:SetPoint("BOTTOMRIGHT", size, -size); e.t = t
    function e:Key(k, a) U.Wear(t, k, a or 1) end
    function e:SetShown(v) t:SetShown(v and true or false) end
    return e
  end
  for i = 1, 4 do e[i] = U.Flat(f, key or "foot", alpha or 1, "BORDER") end
  e[1]:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -size, 0); e[1]:SetPoint("TOPRIGHT", f, "TOPRIGHT", size, size)
  e[2]:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -size, 0); e[2]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", size, -size)
  e[3]:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0); e[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -size, 0)
  e[4]:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0); e[4]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", size, 0)
  function e:Key(k, a) for i = 1, 4 do U.Wear(e[i], k, a or 1) end end
  return e
end
function U.Time(s)
  if s >= 3600 then return ("%d:%02d h"):format(s / 3600, (s % 3600) / 60) end
  if s >= 60 then return ("%d:%02d"):format(s / 60, s % 60) end
  return ("%d"):format(s)
end
function U.Money(c)
  local g, s = math.floor(c / 10000), math.floor(c / 100) % 100
  if g > 0 then return ("%d|cfff0c060g|r %d|cffc7c7cfs|r"):format(g, s) end
  if s > 0 then return ("%d|cffc7c7cfs|r %d|cffd08a52c|r"):format(s, c % 100) end
  return ("%d|cffd08a52c|r"):format(c)
end
function U.ClassHex(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  return c and U.ToHex(c.r, c.g, c.b) or "ffffff"
end

-- a small box of our own to write one line to somebody. (Opening the game's typing box from an addon can get later messages blocked.)
local ask
function U.Ask(title, hint, fn)
  if not ask then
    ask = U.Panel(UIParent, "bg", "accent"); ask:SetSize(420, 84); ask:SetPoint("CENTER", 0, 120); ask:SetFrameStrata("DIALOG"); ask:EnableMouse(true)
    ask.t = U.NameText(ask, 14, "accent"); ask.t:SetPoint("TOPLEFT", 14, -12); ask.t:SetPoint("RIGHT", -40, 0); ask.t:SetWordWrap(false)
    ask.e = U.Edit(ask, 100, "", function(v) local f = ask.fn; ask.e.box:SetText(""); ask:Hide(); if strtrim(v) ~= "" and f then A.Try(f, strtrim(v)) end end); ask.e:ClearAllPoints(); ask.e:SetPoint("BOTTOMLEFT", 14, 14); ask.e:SetPoint("RIGHT", -14, 0); ask.e.box:SetMaxLetters(255)
    local x = U.Button(ask, "", 22, function() ask:Hide() end, 20); x:SetPoint("TOPRIGHT", -8, -8); U.Pic(x, "cross", 9, "button"):SetPoint("CENTER"); ask.e.box:HookScript("OnEscapePressed", function() ask:Hide() end)
  end
  ask.t:SetText(title); ask.fn = fn; ask:Show(); ask.e.box:SetText(""); ask.e.box:SetFocus()
  return ask
end
-- name: whom to write to, or a Battle.net number
function U.Whisper(name, bnid, title)
  if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then A:Print("the game doesn't let addons write here. Use /w.") return end
  U.Ask("Whisper to " .. tostring(title or name), "", function(v) if bnid then C_BattleNet.SendWhisper(bnid, v) else C_ChatInfo.SendChatMessage(v, "WHISPER", nil, name) end end)
end
