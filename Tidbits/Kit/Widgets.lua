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
function U.Worn(r) local w = worn[r]; if w then return w[1], w[2], w[3] end end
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
-- a bar can have its own roundness (eighths: 8 = half a circle at its ends) and a line that follows it
local own, lines, round = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })          -- (round[bar] = the lines round it)
local MOST, BIG = 30, { 12, 14, 16, 18, 20, 22, 26, 30 }          -- (the roundest corner there is a line for, and the ones past 12)
local extra = setmetatable({}, { __mode = "k" })          -- (a second and third line further out)
local fixed = setmetatable({}, { __mode = "k" })          -- (a drawing with a roundness of its own, 0 to 12)
function U.Roundness() local r = tonumber(A.hub.round) or A.db and tonumber(A.db.round) or 5; return A.Clamp(math.floor(r + 0.5), 0, 12) end
local function plainSize(o) local w, h = o:GetSize(); return A.Plain(w, 0) or 0, A.Plain(h, 0) or 0 end
local function shape(t)
  local w, h = plainSize(t); local r, m = fixed[t] or U.Roundness(), math.min(w, h)
  if m > 0 then r = math.min(r, math.max(0, math.floor(m / 2) - 1)) end          -- (never rounder than it is tall)
  local s = shaped[t]; local big
  local l = lines[t]; if l and own[l] then local a, b = plainSize(l); r = own[l] == 0 and 0 or math.min(MOST, math.floor(own[l] * math.min(a, b) / 16 + 1.5)); r = r + (extra[t] or 0); if r > 12 then for _, q in ipairs(BIG) do if math.abs(q - r) < math.abs((big or 99) - r) then big = q end end r, big = big, nil end end
  local file = s .. r
  if t.roundIs == file then return end
  t.roundIs = file; t:SetTexture((r > 12 and A.MEDIA .. "Bars\\" or M) .. file); local g = r > 12 and r + 1 or math.min(r + 3, 15); if t.SetTextureSliceMargins then t:SetTextureSliceMargins(g, g, g, g) end
end
-- cuts the corners off a picture or a bar. host: whose corners (itself, its bar, or a frame round several of them); size: when it is known beforehand
local function clip(c)
  local w, h = plainSize(c.host); if c.size then w, h = c.size, c.size end
  local m, r = math.min(w, h), U.Roundness()
  if m <= 0 then return end
  local k = r > 0 and not c.off and A.Clamp(math.floor(r / (m / 2) * 8 + 0.5), 1, 8) or 0
  if own[c.host] and not c.off then k = math.min(own[c.host], math.max(1, math.floor(MOST * 16 / m))) end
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
function U.RoundOf(t, r) if fixed[t] ~= r then fixed[t] = r; if shaped[t] then shape(t) end end end
function U.Clip(t, host, size)
  host = host or t
  local c = clips[t]
  if not c then c = { t = t }; clips[t] = c end
  if c.host ~= host then
    c.host = host; c.k = nil
    if host.HookScript and host:GetObjectType() ~= "Texture" and not hosts[host] then hosts[host] = {}; host:HookScript("OnSizeChanged", function(h) for q in pairs(hosts[h]) do A.Try(clip, q) end for t in pairs(round[h] or {}) do A.Try(shape, t) end end) end          -- (noted here, never on the frame: it can be one of the game's)
    if hosts[host] then hosts[host][c] = true end
  end
  c.size = size; A.Try(clip, c); soon()
  return t
end
function U.OwnRound(host, eighths)
  if own[host] == eighths then return end
  own[host] = eighths
  for q in pairs(hosts[host] or {}) do A.Try(clip, q) end
  for t in pairs(round[host] or {}) do A.Try(shape, t) end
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
  local MAX = 16; local show, from = math.min(#items, MAX), 0          -- (a long list turns with the mouse wheel)
  for i, it in ipairs(items) do if it[1] == chosen then from = A.Clamp(i - math.floor(MAX / 2), 0, #items - show) end end
  local function fill() for i = 1, show do
    local it = items[i + from]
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
    local x = it[3]
    if x and x.tex or r.pic then r.pic = r.pic or r:CreateTexture(nil, "BORDER"); r.pic:SetPoint("TOPLEFT", 2, -2); r.pic:SetPoint("BOTTOMRIGHT", -2, 2); r.pic:SetShown(x and x.tex and true or false); if x and x.tex then r.pic:SetTexture(x.tex); r.pic:SetVertexColor(0.42, 0.5, 0.42) end end
    if not (x and x.font and r.text:SetFont(x.font, 13, "")) then if not r.text:SetFont(U.FONT, 13, "") then r.text:SetFont(STANDARD_TEXT_FONT, 13, "") end end
    r:Show()
    w = math.max(w, (r.text:GetStringWidth() or 0) + 28)
  end end
  fill()
  for i = show + 1, #menu.rows do menu.rows[i]:Hide() end
  menu.more = menu.more or U.Text(menu, 11, "soft"); menu.more:ClearAllPoints(); menu.more:SetPoint("BOTTOM", 0, 5); menu.more:SetText("Turn the wheel for more"); menu.more:SetShown(#items > show)
  menu:EnableMouseWheel(#items > show); menu:SetScript("OnMouseWheel", function(_, d) from = A.Clamp(from - d * 3, 0, #items - show); fill() end)
  menu:SetSize(w, show * 24 + (#items > show and 26 or 8))
  menu:ClearAllPoints()
  local bottom = owner:GetBottom() or 400
  if bottom - show * 24 - 30 < 0 then menu:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 2) else menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2) end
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
-- samples to choose from, three in a row. what: "tex" or "font"; items: { value, name, font file }
function U.Tiles(parent, w, items, what, get, set)
  local f = CreateFrame("Frame", nil, parent); f.b = {}
  local cols = what == "font" and 2 or 3; local tw = math.floor((w - (cols - 1) * 5) / cols); local th = what == "font" and 30 or 34
  f:SetSize(w, math.ceil(#items / cols) * (th + 5) - 5)
  for i, it in ipairs(items) do
    local b = CreateFrame("Button", nil, f); f.b[i] = b; b.v = it[1]; b:SetSize(tw, th); b:SetPoint("TOPLEFT", (i - 1) % cols * (tw + 5), -math.floor((i - 1) / cols) * (th + 5))
    b.bg = U.Round(b, "bg"); b.bg:SetAllPoints(); b.edge = U.Edge(b, "line", 1)
    if what == "tex" then
      b.pic = b:CreateTexture(nil, "ARTWORK"); b.pic:SetTexture(U.BarFile(it[1])); b.pic:SetVertexColor(hex("4fb85a")); b.pic:SetPoint("TOPLEFT", 3, -3); b.pic:SetPoint("BOTTOMRIGHT", -3, 15)
      b.t = U.Text(b, 10, "soft"); b.t:SetPoint("BOTTOM", 0, 2)
    else b.t = U.Text(b, 13); if not b.t:SetFont(it[3], 13, "") then b.t:SetFont(STANDARD_TEXT_FONT, 13, "") end b.t:SetPoint("CENTER") end
    b.t:SetText(it[2])
    b:SetScript("OnEnter", function() if get() ~= b.v then b.edge:Key("accent") end end); b:SetScript("OnLeave", function() f:Read() end)
    b:SetScript("OnClick", function() set(get() == b.v and "own" or b.v) end); U.Hint(b, it[2], "Click it again and it is as it came.")
  end
  function f:Read() local v = get(); for _, b in ipairs(f.b) do b.edge:Key(b.v == v and "gold" or "line"); U.Wear(b.t, b.v == v and "gold" or what == "tex" and "soft" or "text") end end
  return f
end
-- a colour that can also be "as it came" or the colour of the class. get() -> nil, "class" or a hex
function U.Ink(parent, get, set, class)
  local f = CreateFrame("Frame", nil, parent); f:SetSize(class and 148 or 100, 22)
  local last = 0
  f.s = U.Swatch(f, function() local v = get(); return v and v ~= "class" and v or "8a8a8a" end, function(v) set(v) end); f.s:SetPoint("RIGHT")
  if class then f.c = U.Button(f, "Class", 48, function() set("class") end, 22); f.c:SetPoint("RIGHT", f.s, "LEFT", -3, 0) end
  f.o = U.Button(f, "Own", 44, function() set(nil) end, 22); f.o:SetPoint("RIGHT", f.c or f.s, "LEFT", -3, 0); U.Hint(f.o, "Own", "The colour it came with."); if f.c then U.Hint(f.c, "Class", "The colour of the class.") end
  function f:Read() local v = get(); f.s:Read(); f.o:Mark(v == nil); if f.c then f.c:Mark(v == "class") end end
  return f
end
function U.Bar(parent, key, alpha)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetStatusBarTexture(M .. "bar")
  b:SetMinMaxValues(0, 1)
  b:SetValue(1)
  b.back = U.Flat(b, "foot", alpha or 0.7); b.backAlpha = alpha or 0.7
  b.back:SetAllPoints()
  -- its corners: its own, or those of the frame it is a part of
  function b:Within(host) b.inside = host; U.Clip(b.back, host or b); U.Clip(b:GetStatusBarTexture(), host or b) return b end
  function b:Square(off) U.NoClip(b.back, off); U.NoClip(b:GetStatusBarTexture(), off) end
  b:Within()
  function b:Tint(k) local r, g, bl = hex(U.c[k] or k); b:SetStatusBarColor(r, g, bl) end
  b:Tint(key or "accent")
  return b
end
-- a thin dark line round something on the game world
-- ---------------------------------------------------------------- what a bar can look like: textures of ours, and those other addons share
U.TEXTURES = { { "flat", "Flat" }, { "smooth", "Smooth" }, { "matte", "Matte" }, { "glass", "Glass" }, { "shine", "Shine" }, { "lit", "Edge light" }, { "brushed", "Brushed" }, { "grain", "Grain" }, { "stripes", "Stripes" }, { "blocks", "Blocks" } }
U.FONTS = { { "plain", "Overpass", U.FONT }, { "bold", "Overpass bold", U.BOLD }, { "game", "The game's", STANDARD_TEXT_FONT }, { "narrow", "Narrow", "Fonts\\ARIALN.TTF" } }
local function shared() local L = rawget(_G, "LibStub"); if not L then return end local ok, m = pcall(L, "LibSharedMedia-3.0", true); return ok and m or nil end
-- kind: "statusbar" or "font". The names other addons brought, as lines for a menu
function U.Shared(kind) local m, o = shared(), {}; if m then for _, n in ipairs(m:List(kind) or {}) do o[#o + 1] = { "sm:" .. n, n, kind == "font" and { font = m:Fetch(kind, n, true) } or { tex = m:Fetch(kind, n, true) } } end end return o end
local function find(kind, v) local n = type(v) == "string" and v:match("^sm:(.+)$"); if not n then return end local m = shared(); return m and m:Fetch(kind, n, true) or nil end
function U.BarFile(v)
  if v == nil or v == "smooth" then return M .. "bar" end if v == "flat" then return "Interface\\Buttons\\WHITE8X8" end
  for _, x in ipairs(U.TEXTURES) do if x[1] == v then return A.MEDIA .. "Bars\\" .. v end end
  return find("statusbar", v) or M .. "bar"
end
function U.FontFile(v) for _, x in ipairs(U.FONTS) do if x[1] == v then return x[3] end end return find("font", v) end
U.WAYS = { right = { "HORIZONTAL", false }, left = { "HORIZONTAL", true }, up = { "VERTICAL", false }, down = { "VERTICAL", true } }
-- the texture a look gives a bar; what somebody chose for it goes over that. nil: the plain one again
function U.OwnTex(b, tex) if b.texOwn == tex or b.curve then return end b.texOwn = tex; b.texIs = U.BarFile(tex); b:GetStatusBarTexture():SetTexture(b.texIs) end
-- the letters of a look with a drop shadow. Names: Overpass where people write with Latin letters, else the game's own font (never by the name itself: that can be hidden)
function U.Drop(t, on) if on then t:SetShadowColor(0, 0, 0, 0.9); t:SetShadowOffset(1, -1); t.dropped = true elseif t.dropped then t.dropped = nil; t:SetShadowOffset(0, 0) end end
local LATIN = { enUS = 1, enGB = 1, deDE = 1, frFR = 1, esES = 1, esMX = 1, ptBR = 1, itIT = 1 }
function U.NameFont() return LATIN[GetLocale()] and U.BOLD or STANDARD_TEXT_FONT end
-- v: tex, rnd (0 to 8), edge (0 to 3), ec, glow, back, bc, col, to. nil: as it came. line: the U.Edge round it; hue: a class colour for "class"; steer: the addon turns the bar itself
function U.Skin(b, v, line, hue, steer)
  local t = b:GetStatusBarTexture()
  if not v and not b.skin then return end
  v = v or {}; b.skin = true
  local function ink(c) if c == "class" then return hue end return c end
  if b.curve then          -- (a curve is a picture: only its colours can be changed)
    if b.shine then b.shine:Hide() end
    if b.shade then local r, g, bl = hex(ink(v.bc) or "080808"); b.shade:SetVertexColor(r, g, bl, v.back or 0.75) end
    return
  end
  local file = U.BarFile(v.tex or b.texOwn); if b.texIs ~= file then b.texIs = file; t:SetTexture(file) end
  if v.rnd then U.Clip(b.back, b); U.Clip(t, b); U.OwnRound(b, v.rnd); b.mineRound = true elseif b.mineRound then b.mineRound = nil; U.OwnRound(b, nil); local h = b.inside; b:Within(h) end
  line = line or b.edge
  if not line and (v.edge or v.ec) then line = U.Edge(b, "foot", 1); line.made = true; b.edge = line end
  if line and line.Mine then local thick = v.edge; if line.made and thick == nil and not v.ec then thick = 0 end line:Mine(thick, ink(v.ec)) end
  if v.back or v.bc or b.backMine then          -- (over what the addon gave it, which can change under it)
    local k, a, how = U.Worn(b.back); if not (b.backMine and b.backSet and b.backSet[1] == k and b.backSet[2] == a) then b.backMine = { k, a, how } end
    local m = b.backMine
    if v.back or v.bc then U.Wear(b.back, v.bc or m[1], v.back or m[2], m[3]); b.backSet = { v.bc or m[1], v.back or m[2] } else U.Wear(b.back, m[1], m[2], m[3]); b.backMine, b.backSet = nil, nil end
  end
  if (v.glow or 0) > 0 then
    if not b.shine then b.shine = b:CreateTexture(nil, "BACKGROUND", nil, -8); b.shine:SetTexture(A.MEDIA .. "Bars\\soft"); if b.shine.SetTextureSliceMargins then b.shine:SetTextureSliceMargins(26, 26, 26, 26) end b.shine:SetPoint("TOPLEFT", -13, 13); b.shine:SetPoint("BOTTOMRIGHT", 13, -13) end
    b.shine:SetVertexColor(hex(ink(v.ec) or ink(v.col) or hue or U.c.gold)); b.shine:SetAlpha(v.glow); b.shine:Show()
  elseif b.shine then b.shine:Hide() end
  if not steer and (v.to or b.dir0) then
    local o, back = b:GetOrientation(), b:GetReverseFill() and true or false
    if not (b.dir0 and b.dirSet and b.dirSet[1] == o and b.dirSet[2] == back) then b.dir0 = { o, back } end          -- (the addon laid it out anew)
    local d = U.WAYS[v.to] or b.dir0; b:SetOrientation(d[1]); b:SetReverseFill(d[2]); b.dirSet = { b:GetOrientation(), b:GetReverseFill() and true or false }; if b.SetRotatesTexture then b:SetRotatesTexture(d[1] == "VERTICAL") end
    if not v.to then b.dir0 = nil end
  end
end
function U.Edge(f, key, size, alpha, square)
  local e = {}
  size = size or 1
  if not square then          -- (one drawing with round corners)
    local t = f:CreateTexture(nil, "BORDER"); U.Shape(t, size >= 2 and "f" or "e"); U.Wear(t, key or "foot", alpha or 1, "tint"); t:SetPoint("TOPLEFT", -size, size); t:SetPoint("BOTTOMRIGHT", size, -size); e.t = t; lines[t] = f; round[f] = round[f] or {}; round[f][t] = true
    e.k, e.a, e.on = key or "foot", alpha or 1, true
    local function draw() U.Wear(t, e.hue or e.k, e.hue and 1 or e.a); t:SetShown(e.on and not e.off); for _, x in pairs(e.more or {}) do U.Wear(x, e.hue or e.k, e.hue and 1 or e.a, "tint"); x:SetShown(e.on and not e.off and x.want or false) end end
    function e:Key(k, a) e.k, e.a = k, a or 1; draw() end
    function e:SetShown(v) e.on = v and true or false; draw() end
    -- what somebody chose for it: how thick (0 = no line), which colour. nil: as the addon has it
    function e:Mine(thick, hue)
      e.off, e.hue = thick == 0, hue
      -- (thicker: more lines, each one further out)
      local kind = thick and "e" or size >= 2 and "f" or "e"; local z = thick and 1 or size
      if e.kind ~= kind .. z then e.kind = kind .. z; t:SetPoint("TOPLEFT", -z, z); t:SetPoint("BOTTOMRIGHT", z, -z); t.roundIs = nil; shaped[t] = kind; A.Try(shape, t) end
      e.more = e.more or {}
      for i = 2, 3 do
        local x = e.more[i]
        if not x and thick and thick >= i then x = f:CreateTexture(nil, "BORDER"); e.more[i] = x; x:SetPoint("TOPLEFT", -i, i); x:SetPoint("BOTTOMRIGHT", i, -i); extra[x] = i - 1; lines[x] = f; round[f][x] = true; U.Shape(x, "e") end
        if x then x.want = thick and thick >= i end
      end
      draw()
    end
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
