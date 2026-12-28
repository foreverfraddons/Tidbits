-- The editor: the thing itself, big, on a grid. Click a part, drag it, pull its corner, or set it exactly at the side.
-- An addon says what its parts are (A:Part) and calls A:Fit at the end of its own layout; everything changed here is laid over that.
-- Saved in db.ed[kind][part] = { x, y, s (size, 1 = as it came), o (strength), hide, col, when }.
local ADDON, A = ...
local U = A.UI
local E = { made = setmetatable({}, { __mode = "k" }) }
A.E = E
-- o: text = true (letters), bar = true (a U.Bar: texture, corners, line ...), line = its U.Edge, hue = function() -> hex of the class it belongs to, steer (the addon turns the bar itself, reading "to"), to = false (can't run another way), say = { { value, words } ... } (what it can say), cut (names can be cut), noMove, noSize, on = { path(kind), get(kind), set(kind, v), hides } (its switch is a setting of the addon; hides: off only hides it here), after = function(strength) (for what does not fade with its frame: a 3D figure)
function A:Part(f, id, label, r, o)
  o = o or {}; if o.bare then o.noMove, o.noSize = true, true end          -- (bare: only the lines the addon gives, no place and size)
  f.parts = f.parts or {}
  local p = { id = id, label = label, r = r, o = o, frame = f }
  f.parts[#f.parts + 1] = p; f.parts[id] = p
  E.Follow(r)
  return p
end
local function near(a, b) return a == b or type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.01 end
-- where the addon itself put something: noted as it is said. The game can't be asked: once a hidden number (your health) is in a text, its place is hidden too.
local spots = setmetatable({}, { __mode = "k" })
function E.Follow(r)
  if spots[r] then return end
  local at, cls = {}, getmetatable(r).__index; spots[r] = at
  for i = 1, r:GetNumPoints() do local a, b, c, x, y = r:GetPoint(i); if a and not A.Secret(a) and not A.Secret(x) then at[#at + 1] = { a, b, c, x, y } end end
  r.ClearAllPoints = function(o) wipe(at); cls.ClearAllPoints(o) end
  r.SetAllPoints = function(o, to, ...) to = to or o:GetParent(); wipe(at); at[1], at[2] = { "TOPLEFT", to, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", to, "BOTTOMRIGHT", 0, 0 }; cls.SetAllPoints(o, to, ...) end
  r.SetPoint = function(o, a, b, c, x, y)
    if type(b) == "number" then b, c, x, y = nil, nil, b, c elseif type(c) == "number" then c, x, y = nil, c, x end
    b = b or o:GetParent(); c = c or a; x, y = x or 0, y or 0
    if type(b) == "string" then b = _G[b] end
    local e; for _, q in ipairs(at) do if q[1] == a then e = q end end
    if not e then e = {}; at[#at + 1] = e end
    e[1], e[2], e[3], e[4], e[5] = a, b, c, x, y; cls.SetPoint(o, a, b, c, x, y)
  end
end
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
E.OUTLINES = { none = "", thin = "OUTLINE", thick = "THICKOUTLINE" }
local fight = false
local function strength(p, v) if v.hide then return 0 end if (v.when == "fight" and not fight or v.when == "calm" and fight) and not A.arranging and not p.frame.edStage then return 0 end return v.o or 1 end
local function fit(p, v, k)
  local r, m = p.r, E.made[p]
  if not m then if not v then return end m = {}; E.made[p] = m end
  local at, cls = spots[r], getmetatable(r).__index          -- (where the addon itself put it)
  v = v or {}
  local x, y = (v.x or 0) * k, (v.y or 0) * k
  -- (a frame counts its place in its own size: made twice as big, every step would be twice as long)
  local z = not p.o.text and r.SetScale and r:GetObjectType() ~= "Texture" and (v.s or 1) or 1
  if z ~= 1 or m.scaled then r:SetScale(z); m.scaled = z ~= 1 or nil end
  local side = p.o.text and #at == 1 and v.side or nil          -- (a text that hangs on one point: which end of it that is)
  local moved = x ~= 0 or y ~= 0 or z ~= 1 or side ~= nil
  if #at > 0 and (moved or m.moved) then
    cls.ClearAllPoints(r); for _, q in ipairs(at) do local a = q[1]; if side then local up = a:match("^TOP") or a:match("^BOTTOM") or ""; a = side == "CENTER" and (up ~= "" and up or "CENTER") or up .. side end cls.SetPoint(r, a, q[2], q[3], (q[4] + x) / z, (q[5] + y) / z) end
    m.moved = moved or nil
  end
  local s = v.s or 1
  if p.o.text then
    local f, z, fl = r:GetFont()
    if f then
      fl = fl or ""; local o = m.tOurs
      if not (o and o[1] == f and near(o[2], z) and o[3] == fl) then m.f, m.z, m.fl = f, z, fl end          -- (what the addon itself wrote there last)
      local wf, wz, wl = v.face and U.FontFile(v.face) or m.f, math.max(6, m.z * s), v.line and E.OUTLINES[v.line] or m.fl
      if wf ~= f or not near(wz, z) or wl ~= fl then if not r:SetFont(wf, wz, wl) then r:SetFont(m.f, wz, wl) end end
      if s ~= 1 or v.face or v.line then local a, b, c = r:GetFont(); m.tOurs = { a, b, c or "" } else m.tOurs = nil end
    end
    if v.shade or m.shade then if not m.shade then local a, b = r:GetShadowOffset(); m.shade = { a or 0, b or 0 } end if v.shade then r:SetShadowOffset(1.5, -1.5); r:SetShadowColor(0, 0, 0, 0.9) else r:SetShadowOffset(r.dropped and 1 or 0, r.dropped and -1 or 0); m.shade = nil end end
    if #at > 1 and v.side then m.j = m.j or r:GetJustifyH(); hold(r, "SetJustifyH", v.side) elseif m.j then hold(r, "SetJustifyH"); r:SetJustifyH(m.j); m.j = nil end
  elseif r.SetScale and r:GetObjectType() ~= "Texture" then          -- (done above)
  elseif s ~= 1 or m.wOurs then local w, h = r:GetSize(); if not near(w, m.wOurs) or not near(h, m.hOurs) then m.w, m.h = w, h end r:SetSize(m.w * s, m.h * s); if s ~= 1 then m.wOurs, m.hOurs = r:GetSize() else m.wOurs, m.hOurs = nil, nil end end
  local a = strength(p, v)
  if v.hide or v.o or v.when and v.when ~= "always" then weaken(r, m, a) else weaken(r, m) end
  local hue = p.o.hue and p.o.hue() or nil
  local col = v.col; if col == "class" then col = hue end
  if p.o.bar then
    U.Skin(r, r.curve and { back = v.back, bc = v.bc } or v, p.o.line, hue, p.o.steer or p.o.to == false)
    -- (what the addon wants meanwhile is noted, and it gets that when you let go)
    if col then
      if not m.c then m.c = true; m.ink = { r:GetStatusBarColor() }; r.SetStatusBarColor = function(_, ...) m.ink = { ... } end end
      cls.SetStatusBarColor(r, U.Hex(col))
    elseif m.c then m.c = nil; r.SetStatusBarColor = nil; if m.ink then r:SetStatusBarColor(unpack(m.ink)) end m.ink = nil end
  end
  if p.o.text then if col then hold(r, "SetTextColor", U.Hex(col)); m.c = true elseif m.c then m.c = nil; hold(r, "SetTextColor"); if not U.Repaint(r) then r:SetTextColor(1, 1, 1) end end end
  if p.o.after then p.o.after(a) end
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
-- the class colour changed (another target): what wears it is dressed again
function E.Hue(f) local all = f.edKind and A.db.ed and A.db.ed[f.edKind]; if not all then return end for _, p in ipairs(f.parts) do local v = all[p.id]; if v and (v.col == "class" or v.ec == "class" or (v.glow or 0) > 0 and not v.ec and not v.col) then A.Try(fit, p, v, f.edK or 1) end end end
local undo = {}
local function step(x) undo[#undo + 1] = x; if #undo > 60 then table.remove(undo, 1) end end
local function mark() local also = A.cfg.editor.also; step({ ed = A.Copy(A.db.ed), many = also and also() or nil }) end          -- (also: settings elsewhere that belong to a part, { path, value } each)
local last = {}
local function markSet(o) local q, t = o[2], GetTime(); if last[1] ~= q or t - last[2] > 1 then local c = A.cfg.editor.scoped; if type(q) == "table" and c and not o.alone and E.P and c(E.P.kind) then mark() elseif type(q) == "table" then step({ fn = q[2], v = A.Copy(q[1]()) }) else step({ path = q, v = A.Copy(A:Get(q)) }) end end last[1], last[2] = q, t end          -- (one pull at a slider is one step)
E.Mark = mark
for _, m in ipairs({ "PROFILE", "LOOK" }) do A:Listen(m, function() wipe(undo) end) end
-- ---------------------------------------------------------------- which settings belong to what
local ALL = "*"          -- (nothing chosen: the whole thing)
E.ALL = ALL
local SHOWN = { toggle = true, slider = true, choice = true, colour = true, button = true, edit = true, head = true, text = true, tiles = true, ink = true }
local function fits(x, kind) return x == nil or x == kind or type(x) == "function" and x(kind) end
local function idOf(o) return type(o[2]) == "string" and o[1] ~= "head" and o[1] ~= "text" and o[2] or nil end
-- cfg.editor.parts = { [part] = { "path of a setting on any page" ... } }, or a function(kind) that gives such a list; cfg.editor.part(kind, part) = more lines
function E.PartsOf(kind) local p = A.cfg.editor.parts; if type(p) == "function" then p = p(kind) end return p or {} end
-- a line of a page as it reads here: what a page draws by hand can say how it reads at the side (o.line, a line or a function(kind))
local function plain(o, kind) local l = o.line; if type(l) == "function" then l = l(kind) end return l or o end
local function byPath(kind) local o = {}; for _, pg in ipairs(A.cfg.pages) do for _, r in ipairs(pg) do r = plain(r, kind); local p = idOf(r); if p and not o[p] then o[p] = r end end end return o end
-- what every bar and every text can have. p: the part itself
-- which way a bar grows: a button for each way it can go, the one it goes now lit
local WAYS, STAND, LIE = { { "right", "Right" }, { "left", "Left" }, { "up", "Up" }, { "down", "Down" } }, { { "up", "Up" }, { "down", "Down" } }, { { "right", "Right" }, { "left", "Left" } }
function E.WayRow(kind, id, r, words)
  local function own() return r.way or r:GetOrientation() == "VERTICAL" and "up" or r:GetReverseFill() and "left" or "right" end
  return { "ways", { function() local x, l = get(kind, id, "to"), r.curve and (r.curve == "VERTICAL" and STAND or LIE) or WAYS; for _, w in ipairs(l) do if w[1] == x then return x end end return own() end, function(x) put(kind, id, "to", get(kind, id, "to") ~= x and x or nil) end }, words, function() return r.curve and (r.curve == "VERTICAL" and STAND or LIE) or WAYS end }
end
local function style(kind, id, p)
  local o = {}
  local function v(key, def) return { function() local x = get(kind, id, key); if x == nil then return def end return x end, function(x) if x == def then x = nil end put(kind, id, key, x) end } end
  local function pc(x) return ("%d%%"):format(x * 100 + 0.5) end
  local function add(l) o[#o + 1] = l return l end
  local function more(what) return function() return #U.Shared(what) > 0 end end
  local function list(what, def) return function() local l = { { def, "One of the samples" } }; for _, x in ipairs(U.Shared(what)) do l[#l + 1] = x end return l end end
  local function other(key, def) return { function() local x = get(kind, id, key); return type(x) == "string" and x:find("^sm:") and x or def end, function(x) put(kind, id, key, x ~= def and x or nil) end } end
  if p.o.bar then
    local function flat() return not p.r.curve end
    if p.o.to ~= false then add(E.WayRow(kind, id, p.r, "Grows to the")) end          -- (open, above the categories)
    add({ "head", "Size and shape" })
    add({ "slider", v("rnd", -1), "Roundness of this bar", -1, 8, 1, function(x) return x < 0 and "As all" or x == 0 and "Square" or x == 8 and "Round" or tostring(x) end, show = flat })
    add({ "head", "Texture", show = flat }); add({ "tiles", v("tex", "own"), "tex", U.TEXTURES }); add({ "choice", other("tex", "own"), "From other addons", list("statusbar", "own"), show = more("statusbar") })
    add({ "head", "Border", show = flat }); add({ "choice", v("edge", "own"), "Line round it", { { "own", "As it came" }, { 0, "None" }, { 1, "Thin" }, { 2, "Medium" }, { 3, "Thick" } } }); add({ "ink", v("ec"), "Its colour", class = p.o.hue ~= nil }); add({ "slider", v("glow", 0), "Glow round it", 0, 1, 0.05, function(x) return x == 0 and "None" or pc(x) end })
    add({ "head", "Colours" }); add({ "ink", v("col"), "The bar", class = p.o.hue ~= nil }); add({ "ink", v("bc"), "Behind it" }); add({ "slider", v("back", 0.85), "Strength behind it", 0, 1, 0.05, pc })
  elseif p.o.text then
    add({ "head", "Letters" })
    add({ "tiles", v("face", "own"), "font", U.FONTS }); add({ "choice", other("face", "own"), "From other addons", list("font", "own"), show = more("font") })
    add({ "choice", v("line", "own"), "Dark edge", { { "own", "As it came" }, { "none", "None" }, { "thin", "Thin" }, { "thick", "Thick" } } }); add({ "toggle", v("shade", false), "Shadow" }); add({ "choice", v("side", "own"), "Lines up", { { "own", "As it came" }, { "LEFT", "Left" }, { "CENTER", "Middle" }, { "RIGHT", "Right" } } })
    add({ "ink", v("col"), "Colour", class = p.o.hue ~= nil })
    if p.o.say then add({ "head", "What it says" }); add({ "choice", v("say", "own"), "It says", p.o.say }) end
    if p.o.cut then add({ "head", "What it says" }); add({ "slider", v("cut", 0), "Letters of a name", 0, 24, 1, function(x) return x == 0 and "All" or tostring(x) end }) end
  end
  return o
end
E.Style = style
function E.RowsFor(kind, id, p)
  local cfg, rows, seen = A.cfg.editor, {}, {}
  local function add(o) local p = idOf(o); if p then if seen[p] then return end seen[p] = true end rows[#rows + 1] = o end
  if cfg.only and cfg.only(kind) then return id ~= ALL and not (p and not p.o.bare) and cfg.part(kind, id) or id == ALL and cfg.rows(kind) or cfg.part(kind, id) end          -- (just these lines: no other pages, no categories round them)
  if id ~= ALL then
    for _, o in ipairs(cfg.part and cfg.part(kind, id) or {}) do add(o) end
    local all = byPath(kind)
    for _, path in ipairs(E.PartsOf(kind)[id] or {}) do if all[path] then add(all[path]) end end
    local st = p and style(kind, id, p) or {}
    if #st == 0 then if rows[1] and rows[1][1] ~= "head" then table.insert(rows, 1, { "head", "Settings" }) end return rows end
    local n = 1; while st[n] and st[n][1] ~= "head" do n = n + 1 end
    local o = {}; for i = 1, math.min(n, #st) do o[i] = st[i] end for _, r in ipairs(rows) do o[#o + 1] = r end for i = n + 1, #st do o[#o + 1] = st[i] end          -- (what the addon has for it comes first, in the first category)
    return o
  end
  local f = E.P and E.P.kind == kind and E.P.obj and E.P.obj()          -- (the bars of the whole thing: which way each grows, first and open)
  if f then for _, q in ipairs(f.parts) do if q.o.bar and q.o.to ~= false then add(E.WayRow(kind, q.id, q.r, q.label .. " grows to the")) end end end
  for _, o in ipairs(cfg.rows and cfg.rows(kind) or {}) do add(o) end
  if #A.cfg.looks > 0 then
    local l = { { "custom", "Your own" } }; for _, x in ipairs(A.cfg.looks) do l[#l + 1] = { x.id, x.name } end
    add({ "choice", { function() return A.db.look end, function(v) if v ~= "custom" then A:UseLook(v) end end }, "Look", function() local o = {}; for i, x in ipairs(l) do o[i] = x end for n in pairs(A.sv.layouts) do o[#o + 1] = { n, n } end return o end })
  end
  add({ "slider", "round", "Roundness of every corner", 0, 12, 1, function(v) return v == 0 and "Square" or tostring(v) end, show = function() return A.hub.round == nil end })
  for _, pg in ipairs(A.cfg.pages) do
    if not pg.noPreview or pg.inEditor then
      if fits(pg.of, kind) then
        local got, more = {}, false
        for _, o in ipairs(pg) do if fits(o.of, kind) then o = plain(o, kind); if SHOWN[o[1]] then local p = idOf(o); if not (p and seen[p]) then got[#got + 1] = o end elseif not pg.covered then more = true end end end
        local real = 0; for _, o in ipairs(got) do if o[1] ~= "head" and o[1] ~= "text" then real = real + 1 end end
        if real > 0 or more then
          if not (got[1] and got[1][1] == "head") then rows[#rows + 1] = { "head", pg.name } end
          for i, o in ipairs(got) do local nxt = got[i + 1]; if not (o[1] == "head" and (not nxt or nxt[1] == "head")) then add(o) end end
          if more then rows[#rows + 1] = { "button", function() if E.owner then E.owner:OpenNamed(pg.name) end end, "Open the page " .. pg.name, hint = "The lists on that page need more room than there is here." } end
        end
      end
    end
  end
  return rows
end
local NINE = { { "TOPLEFT", -1, 1 }, { "TOP", 0, 1 }, { "TOPRIGHT", 1, 1 }, { "LEFT", -1, 0 }, { "CENTER", 0, 0 }, { "RIGHT", 1, 0 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOM", 0, -1 }, { "BOTTOMRIGHT", 1, -1 } }

-- a short list of settings in a narrow place. holder: a U.Scroll; list: lines like on a settings page; a: whose settings they are; done: after each change
function E.Lines(holder, w, done)
  local L = { made = {}, all = {} }
  function L:Fill(key, list, a)
    for _, r in ipairs(L.all) do r:Hide() end
    L.opened = {}          -- (every category closed)
    local rows, y = L.made[key], 0
    if not rows then
      rows = {}; L.made[key] = rows
      for _, o in ipairs(list) do
        local kind = o[1]
        local r = CreateFrame("Frame", nil, holder.child); r.o = o; r:SetHeight(kind == "slider" and 42 or 30); L.all[#L.all + 1] = r; rows[#rows + 1] = r
        if kind == "head" and L.fold then          -- (a category: click it to open or close it)
          r.b = CreateFrame("Button", nil, r); r.b:SetPoint("TOPLEFT", 0, -2); r.b:SetPoint("BOTTOMRIGHT", -4, 2); r.b.bg = U.Round(r.b, "panel"); r.b.bg:SetAllPoints()
          local t = U.Text(r.b, 13, "accent", true); t:SetPoint("LEFT", 9, 0); t:SetPoint("RIGHT", -26, 0); t:SetWordWrap(false); t:SetText(o[2]); r.b.sign = U.Text(r.b, 15, "button", true); r.b.sign:SetPoint("RIGHT", -10, 0)
          r.b:SetScript("OnEnter", function() U.Wear(r.b.bg, "hover") end); r.b:SetScript("OnLeave", function() U.Wear(r.b.bg, "panel") end)
          r.b:SetScript("OnClick", function() U.CloseMenu(); L.opened[r] = not L.opened[r] or nil; L:Read() end)
        elseif kind == "head" then local t = U.Text(r, 13, "accent", true); t:SetPoint("BOTTOMLEFT", 0, 5); t:SetText(o[2]); local l = U.Flat(r, "line", 1); l:SetPoint("BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", -4, 0); l:SetHeight(1)
        elseif kind == "text" then r.words = U.Text(r, 11, "soft"); r.words:SetPoint("TOPLEFT", 0, -4); r.words:SetWidth(w - 16); r.words:SetWordWrap(true)
        elseif kind == "edit" then local t = U.Text(r, 12, "text"); t:SetPoint("TOPLEFT", 0, -4); t:SetWidth(w - 16); t:SetWordWrap(false); t:SetText(o[3]); r:SetHeight(54); r.e = U.Edit(r, w - 16, o[4], function(v) o[2](v); if done then done() end end); r.e:SetPoint("BOTTOMLEFT", 0, 4)
        elseif kind == "tiles" then
          r.c = U.Tiles(r, w - 16, o[4], o[3], o[2][1], function(v) if L.before then L.before(o) end o[2][2](v); if done then done() end L:Read() end); r.c:SetPoint("TOPLEFT", 0, -3); r:SetHeight(r.c:GetHeight() + 8)
        elseif kind == "ways" then
          local t = U.Text(r, 12, "text"); t:SetPoint("TOPLEFT", 0, -4); t:SetText(o[3]); r:SetHeight(54); r.c = { b = {} }
          function r.c:Read()
            local l, now = o[4](), o[2][1](); local bw = (w - 16 - (#l - 1) * 5) / #l
            for i, q in ipairs(l) do
              local b = r.c.b[i] or U.Button(r, "", 60, function() local z = r.c.l[i][1]; if L.before then E.Mark() end o[2][2](z); if done then done() end L:Read() end, 25); r.c.b[i] = b; U.Hint(b, "Which way it grows", "A click on the one that is lit gives the choice back to the look.")
              b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", (i - 1) * (bw + 5), 4); b:SetWidth(bw); b.text:SetText(q[2]); b:Mark(q[1] == now); b.way = q[1]; b:Show()
            end
            for i = #l + 1, #r.c.b do r.c.b[i]:Hide() end r.c.l = l
          end
        elseif kind == "ink" then
          local t = U.Text(r, 12, "text"); t:SetPoint("LEFT"); t:SetText(o[3])
          local function set(v) if L.before then L.before(o) end o[2][2](v); if done then done() end L:Read() end
          r.c = U.Ink(r, o[2][1], set, o.class); r.c:SetPoint("RIGHT", -4, 0)
        elseif kind == "button" then r.c = U.Button(r, o[3], w - 16, function() o[2](); if done then done() end L:Read() end, 25); r.c:SetPoint("LEFT"); if o.hint then U.Hint(r.c, o[3], o.hint) end
        else
          local t = U.Text(r, 12, "text"); t:SetText(o[3])
          local function get() if type(o[2]) == "table" then return o[2][1]() end return a:Get(o[2]) end
          local function set(v) if L.before then L.before(o) end if type(o[2]) == "table" then o[2][2](v) else a:Set(o[2], v) end if done then done() end C_Timer.After(0, function() if holder:IsVisible() then L:Read() end end) end
          if kind == "slider" then t:SetPoint("TOPLEFT", 0, -2); r.c = U.Slider(r, w - 16, o[4], o[5], o[6], get, set, o[7]); r.c:SetPoint("BOTTOMLEFT")
          else
            local cw = kind == "toggle" and 38 or kind == "choice" and (o.w or math.min(130, w * 0.52)) or 46
            local long = (t:GetStringWidth() or 0) > w - cw - 26
            if long and kind == "choice" then cw = w - 16; r:SetHeight(52); t:SetPoint("TOPLEFT", 0, -4) else t:SetPoint("LEFT"); if long then t:SetWidth(w - cw - 24); t:SetWordWrap(true); r:SetHeight(38) end end          -- (a long name goes on two lines, or over its box)
            r.c = kind == "toggle" and U.Check(r, get, set) or kind == "choice" and U.Choice(r, cw, o[4], get, set) or U.Swatch(r, get, set)
            if long and kind == "choice" then r.c:SetPoint("BOTTOMLEFT", 0, 2) else r.c:SetPoint("RIGHT", -4, 0) end
          end
          if o.hint then r:EnableMouse(true); U.Hint(r, o[3], o.hint) end
        end
      end
    end
    L.now = rows; L:Read()
  end
  function L:Read()
    local y, shut = 0, false
    for _, r in ipairs(L.now or {}) do
      local ok = not r.o.show or A.Try(r.o.show)
      if r.b then L.gone = not ok; shut = L.gone or not L.opened[r]; r.b.sign:SetText(shut and "+" or "-") elseif shut then ok = false end
      r:SetShown(ok and true or false)
      if ok and r.words then r.words:SetText(type(r.o[2]) == "function" and A.Try(r.o[2]) or type(r.o[2]) == "string" and r.o[2] or ""); r:SetHeight((r.words:GetStringHeight() or 12) + 10) end
      if ok then r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT"); if r.c and r.c.Read then r.c:Read() end y = y + r:GetHeight() + 2 end
    end
    if L.tail then L.tail:ClearAllPoints(); L.tail:SetPoint("TOPLEFT", 0, -y); L.tail:SetShown(L.tailOn == true); if L.tailOn then y = y + L.tail:GetHeight() end end
    L.h = y; holder.child:SetHeight(math.max(y, 1)); holder.Draw()
    if L.sized then L.sized(y) end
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
  local P = { kind = cfg.first or cfg.kinds[1][1], part = ALL, zoom = 2, px = 0, py = 0, fitNow = true }
  E.P = P
  local page = row:GetParent() and row:GetParent():GetParent(); P.owner = page and page.P
  -- as high as the place it is in, and a wider side where there is room
  local function high() local s = row:GetParent() and row:GetParent():GetParent(); return math.max(452, math.floor((s and s:GetHeight() or 0) + 0.5) - 14) end
  local H, SIDE = high(), (row:GetParent():GetWidth() or 0) > 790 and 290 or 256
  local LIST = cfg.list and 186 or 0          -- (a list at the left, for an addon with very many)
  local stage = U.Panel(row, "foot", "line"); stage:SetPoint("TOPLEFT", 12 + LIST, LIST > 0 and -4 or -34); stage:SetPoint("BOTTOMRIGHT", -SIDE - 18, 34); stage:SetClipsChildren(true)
  local ground = stage:CreateTexture(nil, "BACKGROUND", nil, 1); ground:SetTexture(U.M .. "ground"); ground:SetPoint("TOPLEFT", 1, -1); ground:SetPoint("BOTTOMRIGHT", -1, 1)
  local net = CreateFrame("Frame", nil, stage); net:SetAllPoints(); net.l = {}
  local hold = CreateFrame("Frame", nil, stage); hold:SetFrameLevel(stage:GetFrameLevel() + 3)
  local over = CreateFrame("Frame", nil, stage); over:SetAllPoints(); over:SetFrameLevel(stage:GetFrameLevel() + 60)
  local side = CreateFrame("Frame", nil, row); side:SetPoint("TOPRIGHT", -8, -4); side:SetPoint("BOTTOM", 0, 2); side:SetWidth(SIDE)
  local objs, hits, chips, names, dirty = {}, {}, {}, {}, false
  -- which one
  local x = 12
  local many = LIST == 0 and #cfg.kinds > 7 and U.Choice(row, 230, cfg.kinds, function() return P.kind end, function(v) P.kind = v; P.fitNow = true; P:Read() end)          -- (too many for a row of buttons)
  if many then many:SetPoint("TOPLEFT", 12, -4); many:SetHeight(25) end
  for i, k in ipairs((many or LIST > 0) and {} or cfg.kinds) do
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
  local function zoom(z) P.zoom = A.Clamp(z, cfg.list and 0.25 or 0.5, 5); P.fitNow = nil; place(); P:Hits(); P:Side() end
  local tools = CreateFrame("Frame", nil, over); tools:SetPoint("TOPRIGHT", -6, -6); tools:SetSize(230, 22)
  local bx = 0
  local function tool(t, w, fn, tip) local b = U.Button(tools, t, w, fn, 22); b:SetPoint("RIGHT", -bx, 0); bx = bx + w + 4; U.Hint(b, t, tip); return b end
  tool("Fit", 36, function() P.fitNow = true; P:Draw() end, "The whole thing in view."); tool("+", 24, function() zoom(P.zoom + 0.25) end, "Closer. The mouse wheel does it too."); tool("-", 24, function() zoom(P.zoom - 0.25) end, "Further away.")
  P.gridB = tool("Grid", 44, function() A.sv.global.edGrid = A.sv.global.edGrid == false; grid(); P:Side() end, "Parts settle on whole steps and on each other. Hold Shift for free moving.")
  P.undoB = tool("Undo", 48, function() local u = table.remove(undo); if not u then return end if u.ed then A.db.ed = u.ed end if u.many then for _, q in ipairs(u.many) do if type(q[1]) == "table" then q[1][2](q[2]) else A:Set(q[1], q[2]) end end elseif u.fn then u.fn(u.v) elseif u.path then A:Set(u.path, u.v) end last[1] = nil; sync() end, "One step back, also for the settings at the side.")
  P.realB = cfg.open and tool("Open the real one", 118, function() local fn = cfg.open(P.kind); if fn then fn() end end, "The real window opens beside this one and changes while you work.") or nil
  if P.realB then tools:SetWidth(340) end
  -- empty ground: drag moves the view
  stage:EnableMouse(true); stage:EnableMouseWheel(true)
  stage:SetScript("OnMouseWheel", function(_, d) zoom(P.zoom + d * 0.25) end)
  stage:SetScript("OnMouseDown", function(_, btn) local cx, cy = GetCursorPosition(); local s = stage:GetEffectiveScale(); local gx, gy = P.px - cx / s, P.py - cy / s; P.click = btn ~= "RightButton"; stage:SetScript("OnUpdate", function() local mx, my = GetCursorPosition(); if P.click and math.abs(mx - cx) < 3 and math.abs(my - cy) < 3 then return end P.click = nil; P.px, P.py = gx + mx / s, gy + my / s; P.fitNow = nil; place(); P:Hits() end) end)
  local function letgo() stage:SetScript("OnUpdate", nil) end
  stage:SetScript("OnMouseUp", function() letgo(); if P.click then P.click = nil; P.part = ALL; P:Draw() end end); stage:SetScript("OnHide", letgo)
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
  -- the handles: pull a side or a corner of the frame (or of a bar) and its real size changes. cfg.editor.grip(kind, part) says which settings that are:
  -- { w = path, h = path }, a path or { get, set, least, most }
  local ring = CreateFrame("Frame", nil, over); ring:EnableMouse(false); ring.e = U.Edge(ring, "gold", 1); ring.n = U.WorldText(ring, 11, "gold", true); ring.n:SetPoint("BOTTOM", ring, "TOP", 0, 9); ring:Hide()
  local pulls = {}; P.pulls, P.ring = pulls, ring
  local function value(g) if type(g) == "table" then return g[1](), g[3], g[4], 1 end local v = A:Get(g); return v, A:Room(g, v) end
  local function give(g, v) local now, lo, hi, st = value(g); v = A.Clamp(math.floor(v / st + 0.5) * st, lo, hi); if type(now) == "number" and math.abs(v - now) > 0.001 then if type(g) == "table" then g[2](v) else A:Set(g, v) end return true end end
  local function grips() return cfg.grip and cfg.grip(P.kind, P.part) or {} end
  local function pull(i, hx, hy)
    local b = CreateFrame("Button", nil, over); pulls[i] = b; b.hx, b.hy = hx, hy; b:SetSize(16, 16); b.t = U.Round(b, "gold", 1, "OVERLAY"); b.t:SetPoint("CENTER"); b.t:SetSize(hx == 0 and 18 or 9, hy == 0 and 18 or 9)
    b:SetScript("OnEnter", function() U.Wear(b.t, "text", 1, "tint") end); b:SetScript("OnLeave", function() U.Wear(b.t, "gold", 1, "tint") end)
    b:SetScript("OnMouseDown", function()
      local g, r = grips(), P.part == ALL and obj() or obj().parts[P.part].r; local x, y, w, h = rect(r); if not x then return end
      local s = stage:GetEffectiveScale(); local gx, gy = hx ~= 0 and g.w or nil, hy ~= 0 and g.h or nil
      local same = gx ~= nil and gx == gy          -- (one size for both ways)
      local vw, vh = gx and value(gx), gy and value(gy)
      local cx, cy = GetCursorPosition(); local moved
      -- the frame stays in the middle of the ground, so a side follows the mouse when it grows twice as much
      local both = (P.part == ALL or g.both) and 2 or 1; local noted
      b:SetScript("OnUpdate", function()
        local mx, my = GetCursorPosition(); local dx, dy = (mx - cx) / s * hx * both, (my - cy) / s * hy * both
        if not moved then if math.abs(mx - cx) < 2 and math.abs(my - cy) < 2 then return end moved = true; P.fitNow = nil end          -- (the ground stands still while you pull)
        local kw, kh = (w + dx) / math.max(w, 1), (h + dy) / math.max(h, 1)
        local did
        if same then did = give(gx, vw * math.max(kw, kh, 0.05)) else if gx then did = give(gx, vw * math.max(kw, 0.05)) end if gy then did = give(gy, vh * math.max(kh, 0.05)) or did end end
        if did and not noted then          -- (one pull is one step back)
          noted = true; last[1] = nil; local many = {}; if gx then many[1] = { gx, vw } end if gy and not same then many[#many + 1] = { gy, vh } end step({ many = many })
        end
        if did then P:Draw() end
      end)
    end)
    local function done() if b:GetScript("OnUpdate") then b:SetScript("OnUpdate", nil); sync() end end
    b:SetScript("OnMouseUp", done); b:SetScript("OnHide", done)
    return b
  end
  function P:Pulls()
    local o = obj(); local p = P.part ~= ALL and o and o.parts and o.parts[P.part]; local r = P.part == ALL and o or p and p.r
    local x, y, w, h; if r and (P.part == ALL or r:IsVisible()) then x, y, w, h = rect(r) end
    local g = grips(); local any = x ~= nil and w > 0 and h > 0
    ring:SetShown(any and P.part == ALL)
    if any and P.part == ALL then ring:ClearAllPoints(); ring:SetPoint("CENTER", stage, "CENTER", x, y); ring:SetSize(w, h); ring:SetFrameLevel(over:GetFrameLevel() + 62); local n = "The frame"; for _, k in ipairs(cfg.kinds) do if k[1] == P.kind then n = k[2] end end ring.n:SetText(n) end
    for i, q in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
      local hx, hy = q[1], q[2]
      local ok = any and (hx == 0 or g.w) and (hy == 0 or g.h) and (P.part == ALL or p.o.noSize or false) and true or false
      if hx ~= 0 and hy ~= 0 and any and P.part ~= ALL and h < 30 then ok = false end          -- (a thin bar: its sides are enough)
      local b = pulls[i] or ok and pull(i, hx, hy)
      if b then if ok then b:ClearAllPoints(); b:SetPoint("CENTER", stage, "CENTER", x + hx * (w / 2 + 3), y + hy * (h / 2 + 3)); b:SetFrameLevel(over:GetFrameLevel() + 66) end b:SetShown(ok) end
    end
  end
  local function hitbox(i)
    local b = CreateFrame("Button", nil, over); hits[i] = b
    b.e = U.Edge(b, "accent", 1); b.bg = U.Flat(b, "accent", 0.12); b.bg:SetAllPoints()
    b.n = U.WorldText(b, 11, "gold", true); b.n:SetPoint("BOTTOM", b, "TOP", 0, 3)
    b.c = CreateFrame("Button", nil, b); b.c:SetSize(15, 15); b.c:SetPoint("CENTER", b, "BOTTOMRIGHT"); b.c.t = U.Round(b.c, "gold", 1, "OVERLAY"); b.c.t:SetAllPoints()
    local function look(on) local me = P.part == b.p.id; b.e:Key(me and "gold" or "accent", (me or on) and 1 or 0); b.bg:SetAlpha(me and 0 or on and 1 or 0); b.n:SetText((me or on) and b.p.label or ""); b.c:SetShown(me and not b.p.o.noSize) end
    b.Look = look
    b:SetScript("OnEnter", function() look(true) end); b:SetScript("OnLeave", function() look(false) end)
    local function drag(self, fn) self:SetScript("OnUpdate", fn) end
    b:SetScript("OnMouseDown", function(_, btn)
      if btn == "RightButton" then if b.p.o.bare then return end mark(); put(P.kind, b.p.id, "x", nil); put(P.kind, b.p.id, "y", nil); put(P.kind, b.p.id, "s", nil); P.part = b.p.id; sync() return end
      P.part = b.p.id; if b.p.o.peek then P:Draw() else P:Side() end for _, q in ipairs(hits) do if q:IsShown() then q.Look(false) end end P:Pulls()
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
    for _, p in ipairs(o.parts or {}) do local v = p.r:IsVisible(); if v and not (p.o.peek and P.part ~= p.id) or get(P.kind, p.id, "hide") then local x2, y2, w, h = rect(p.r); if x2 then list[#list + 1] = { p, x2, y2, math.max(w, 10), math.max(h, 10) } end end end
    table.sort(list, function(a, b) return a[4] * a[5] > b[4] * b[5] end)          -- (small ones on top, so everything can be reached)
    for i, l in ipairs(list) do local b = hits[i] or hitbox(i); b.p = l[1]; b:SetFrameLevel(over:GetFrameLevel() + math.min(i, 60)); b:ClearAllPoints(); b:SetPoint("CENTER", stage, "CENTER", l[2], l[3]); b:SetSize(l[4], l[5]); b:Show(); b.Look(false) end
    for i = #list + 1, #hits do hits[i]:Hide() end
    P:Pulls()
    tools:SetFrameLevel(over:GetFrameLevel() + 70)
  end
  function P:Draw()
    local k = P.kind
    for n, o in pairs(objs) do o:SetShown(n == k) end
    local o = objs[k]
    E.owner = P.owner
    if not o then o = cfg.make(hold, k); o.edStage = true; objs[k] = o end
    if P.Chips then P:Chips() end
    local w, h = 200, 60; if cfg.size then w, h = cfg.size(k, o) end
    if cfg.choose then cfg.choose(k) end
    hold:SetSize(w, h); o:Show(); cfg.draw(o, k)
    if P.fitNow then local sw, sh = stage:GetWidth() or 400, stage:GetHeight() or 300; local z = math.min((sw - 70) / w, (sh - 110 - (P.chipH or 0)) / h); if cfg.list and z < 1 then P.zoom = math.max(0.25, math.floor(z * 20) / 20) else P.zoom = A.Clamp(math.floor(z * 4) / 4, 0.5, cfg.list and 2 or 4) end P.px, P.py = 0, (P.chipH or 0) / 2 end
    place(); P:Hits(); P:Side()
  end
  -- the row of parts underneath
  local strip = CreateFrame("Frame", nil, row); strip:SetPoint("BOTTOMLEFT", 12, 4); strip:SetPoint("BOTTOMRIGHT", -SIDE - 18, 4); strip:SetHeight(26)
  -- is this part switched on: by its own setting (o.on), and not hidden here
  local function isOn(p) return not get(P.kind, p.id, "hide") and (not p.o.on or p.o.on.get(P.kind) and true or false) end
  local pick = U.Choice(strip, 190, function() local o = { { ALL, "The whole thing" } }; for _, p in ipairs(obj() and obj().parts or {}) do o[#o + 1] = { p.id, p.label .. (isOn(p) and "" or " (off)") } end return o end, function() return P.part end, function(v) P.part = v; P:Draw() end); pick:SetPoint("LEFT")
  local tip = U.Text(strip, 11, "soft"); tip:SetPoint("LEFT", pick, "RIGHT", 10, 0); tip:SetPoint("RIGHT"); tip:SetWordWrap(false); tip:SetText("Click a part, or beside it for the whole frame.")
  -- the names of the parts under the picture, all at once
  if cfg.chips then
    local tray = CreateFrame("Frame", nil, over); tray:SetPoint("BOTTOMLEFT", 6, 6); tray:SetPoint("BOTTOMRIGHT", -6, 6); tray:SetHeight(24); tray.b = {}; P.tray = tray
    function P:Chips()
      local on = cfg.chips(P.kind); tray:SetShown(on and true or false); pick:SetShown(not on); tip:SetPoint("LEFT", on and strip or pick, on and "LEFT" or "RIGHT", on and 2 or 10, 0); P.chipH = 0
      local o = obj(); if not on or not o then for _, b in ipairs(tray.b) do b:Hide() end return end
      local l = { { ALL, "The whole window" } }; for _, p in ipairs(o.parts or {}) do l[#l + 1] = { p.id, p.label } end
      local W2, x2, y2, rowsN, at = math.max((stage:GetWidth() or 300) - 12, 120), 0, 0, 1, {}
      for i, q in ipairs(l) do local b = tray.b[i]; if not b then b = U.Button(tray, "", 40, function() P.part = tray.b[i].id; P:Draw() end, 22); b.text:SetFont(U.FONT, 12, ""); tray.b[i] = b end b.id = q[1]; b.text:SetText(q[2]); local bw = (b.text:GetStringWidth() or 40) + 16; b:SetWidth(bw); if x2 + bw > W2 then x2 = 0; rowsN = rowsN + 1 end at[i] = { x2, rowsN }; x2 = x2 + bw + 4; b:Mark(P.part == q[1]); b:Show() end
      for i = #l + 1, #tray.b do tray.b[i]:Hide() end
      tray:SetHeight(rowsN * 26 - 4); for i, q in ipairs(at) do tray.b[i]:ClearAllPoints(); tray.b[i]:SetPoint("TOPLEFT", q[1], -(q[2] - 1) * 26) end
      tray:SetFrameLevel(over:GetFrameLevel() + 72); P.chipH = rowsN * 26
    end
  end
  -- the side: everything about the chosen part. Its own settings first, then its place and look
  local S, IN = { was = {} }, SIDE - 16
  S.t = U.Text(side, 15, "accent", true); S.t:SetPoint("TOPLEFT", 0, -4); S.t:SetPoint("RIGHT", -50, 0); S.t:SetWordWrap(false)
  local function chosen() local o = obj(); return P.part ~= ALL and o and o.parts and o.parts[P.part] or nil end
  local function set(key, v) mark(); put(P.kind, P.part, key, v); sync() end
  S.show = U.Check(side, function() local p = chosen(); return p and isOn(p) or false end, function(v)
    local p = chosen(); if not p then return end
    local on = p.o.on
    local path = on and on.path(P.kind)
    if v then
      if get(P.kind, P.part, "hide") then set("hide", nil) end
      if on and not on.get(P.kind) then last[1] = nil; markSet({ true, path }); on.set(P.kind, true); if S.was[path] then A:Set(path, S.was[path]) end end
    elseif on and not on.hides then last[1] = nil; markSet({ true, path }); local q = A:Get(path); S.was[path] = type(q) ~= "boolean" and q or nil; on.set(P.kind, false) else set("hide", true) end
    sync()
  end); S.show:SetPoint("TOPRIGHT", 0, -2); U.Hint(S.show, "Show this part", "Off: it is gone from the screen.")
  if cfg.scoped then
    S.scope = CreateFrame("Frame", nil, side); S.scope:SetPoint("TOPLEFT", 0, -32); S.scope:SetSize(SIDE, 26); S.sc = {}
    for i, q in ipairs({ { false, "All windows" }, { true, "Only this one" } }) do local b = U.Button(S.scope, q[2], (SIDE - 6) / 2, function() local s = cfg.scoped(P.kind); if s then s.set(q[1]); P:Side() end end, 24); b:SetPoint("LEFT", (i - 1) * ((SIDE - 6) / 2 + 6), 0); S.sc[i] = { b, q[1] } end
    U.Hint(S.sc[1][1], "All windows", "What you change now counts for every window, also for one that had its own."); U.Hint(S.sc[2][1], "Only this one", "What you change now counts for this window alone.")
  end
  S.w = U.Scroll(side); S.w:SetPoint("TOPLEFT", 0, -32); S.w:SetPoint("BOTTOMRIGHT", 0, 32); S.lines = E.Lines(S.w, SIDE, sync); S.lines.before = markSet; S.lines.fold = true
  S.box = CreateFrame("Frame", nil, S.w.child); S.box:SetSize(IN, 10); S.lines.tail = S.box
  local function lab(t) local l = U.Text(S.box, 12, "soft"); l:SetText(t); return l end
  S.head = CreateFrame("Button", nil, S.box); S.head:SetSize(IN, 26); S.head.bg = U.Round(S.head, "panel"); S.head.bg:SetAllPoints(); local ht = U.Text(S.head, 13, "accent", true); ht:SetPoint("LEFT", 9, 0); ht:SetText("Place and strength"); S.head.sign = U.Text(S.head, 15, "button", true); S.head.sign:SetPoint("RIGHT", -10, 0)
  S.head:SetScript("OnEnter", function() U.Wear(S.head.bg, "hover") end); S.head:SetScript("OnLeave", function() U.Wear(S.head.bg, "panel") end); S.head:SetScript("OnClick", function() S.placeOpen = not S.placeOpen; P:Side() end)
  S.place = CreateFrame("Frame", nil, S.box); S.place:SetSize(IN, 80)
  for i, n in ipairs(NINE) do
    local b = U.Button(S.place, "", 24, function()          -- puts it at that corner, side or the middle of the whole thing
      local o, p = obj(), chosen(); if not p then return end
      local px, py, w, h = rect(p.r); local fx, fy, fw, fh = rect(o); if not (px and fx) then return end
      local z = P.zoom * (o.edK or 1); mark()
      put(P.kind, P.part, "x", A.Round((get(P.kind, P.part, "x") or 0) + (fx + n[2] * (fw - w) / 2 - px) / z)); put(P.kind, P.part, "y", A.Round((get(P.kind, P.part, "y") or 0) + (fy + n[3] * (fh - h) / 2 - py) / z)); sync()
    end, 22)
    b:SetPoint("TOPLEFT", (i - 1) % 3 * 27, -math.floor((i - 1) / 3) * 25); U.Pic(b, "dot", 7, "accent"):SetPoint("CENTER")
  end
  for i, n in ipairs({ { "x", "Sideways" }, { "y", "Up and down" } }) do
    local l = U.Text(S.place, 12, "soft"); l:SetPoint("TOPLEFT", 92, -(i - 1) * 38); l:SetText(n[2])
    local e = U.Edit(S.place, 62, "0", function(v) v = tonumber(v); if v and chosen() then set(n[1], v ~= 0 and A.Clamp(A.Round(v), -600, 600) or nil) end end); e:SetPoint("TOPLEFT", 118, -14 - (i - 1) * 38); e:SetHeight(22); S[n[1]] = e
    for j, d in ipairs({ -1, 1 }) do local b = U.Button(S.place, d < 0 and "-" or "+", 22, function() if chosen() then set(n[1], (get(P.kind, P.part, n[1]) or 0) + d * (IsShiftKeyDown() and 10 or 1)) end end, 22); b:SetPoint("TOPLEFT", d < 0 and 92 or 184, -14 - (i - 1) * 38) end
  end
  local function slide(key, lo, hi, st, def, show) local s = U.Slider(S.box, IN, lo, hi, st, function() return chosen() and get(P.kind, P.part, key) or def end, function(v) if chosen() then put(P.kind, P.part, key, v ~= def and v or nil); sync() end end, show); s.slider:HookScript("OnMouseDown", mark); return s end
  local pc = function(v) return ("%d%%"):format(v * 100 + 0.5) end
  S.sl = lab("Size"); S.s = slide("s", 0.3, 4, 0.05, 1, pc); S.ol = lab("Strength"); S.o = slide("o", 0.05, 1, 0.05, 1, pc)
  local function pickOne(key, def, list) return U.Choice(S.box, 146, list, function() return chosen() and get(P.kind, P.part, key) or def end, function(v) if chosen() then set(key, v ~= def and v or nil) end end) end
  S.wl = lab("Shown"); S.when = pickOne("when", "always", { { "always", "Always" }, { "fight", "Only in fights" }, { "calm", "Only outside fights" } })
  S.all = U.Button(S.box, "The same on all", 116, function() mark(); local v = A.db.ed[P.kind] and A.db.ed[P.kind][P.part]; for _, k in ipairs(cfg.kinds) do A.db.ed[k[1]] = A.db.ed[k[1]] or {}; A.db.ed[k[1]][P.part] = A.Copy(v) end sync() end, 24)
  U.Hint(S.all, "The same on all", "Gives this part the same place and look everywhere: on " .. cfg.kinds[1][2] .. " and the others in the list above.")
  S.back = U.Button(S.box, "Part as it came", 116, function() mark(); if A.db.ed[P.kind] then A.db.ed[P.kind][P.part] = nil end sync() end, 24)
  local function box(p)          -- what this part has use for, under each other
    local y = 0
    local function row(on, h, ...) for i = 1, select("#", ...) do local w = select(i, ...); if w then w:SetShown(on and true or false) end end if on then y = y + h; return y - h end end
    local function at(w, point, x, top) w:ClearAllPoints(); w:SetPoint(point, S.box, point, x, -top) end
    local t = row(true, 34, S.head); at(S.head, "TOPLEFT", 0, t + 2); S.head.sign:SetText(S.placeOpen and "-" or "+")
    local open = S.placeOpen
    t = row(open and not p.o.noMove, 82, S.place); if t then at(S.place, "TOPLEFT", 0, t) end
    for _, q in ipairs({ { open and not p.o.noSize, S.sl, S.s }, { open, S.ol, S.o } }) do t = row(q[1], 42, q[2], q[3]); if t then at(q[2], "TOPLEFT", 0, t); at(q[3], "TOPLEFT", 0, t + 16) end end
    for _, q in ipairs({ { open, S.wl, S.when } }) do t = row(q[1], 32, q[2], q[3]); if t then at(q[2], "TOPLEFT", 0, t + 8); at(q[3], "TOPRIGHT", 0, t + 2) end end
    t = row(true, 34, S.back); at(S.back, "TOPRIGHT", 0, t + 6); S.all:SetShown(#cfg.kinds > 1); at(S.all, "TOPLEFT", 0, t + 6)
    S.box:SetHeight(y)
  end
  S.reset = U.Button(side, "Everything as it came", SIDE, function() mark(); if not (cfg.wipe and cfg.wipe(P.kind)) then A.db.ed[P.kind] = nil end sync() end, 24); S.reset:SetPoint("BOTTOMLEFT", 0, 2); U.Hint(S.reset, "Everything as it came", "Puts the place and look of every part here back. The other settings stay.")
  function P:Side()
    local o = obj(); if not o then return end
    if P.part ~= ALL and not (o.parts and o.parts[P.part]) then P.part = ALL end
    local p = chosen()
    local name = "The whole thing"; if not p then for _, k in ipairs(cfg.kinds) do if k[1] == P.kind and #cfg.kinds > 1 then name = k[2] end end end
    S.t:SetText(p and p.label or name); S.show:SetShown(p ~= nil and not p.o.bare); pick:Read()
    if S.scope then local s = cfg.scoped(P.kind); S.scope:SetShown(s ~= nil); S.w:SetPoint("TOPLEFT", 0, s and -64 or -32); if s then for _, q in ipairs(S.sc) do q[1]:Mark(s.get() == q[2]) end end end
    if P.realB then P.realB:SetShown(cfg.open(P.kind) ~= nil) end
    if p and not p.o.bare then
      S.show:Read(); box(p); for _, w in ipairs({ S.s, S.o, S.when }) do w:Read() end
      for _, k in ipairs({ "x", "y" }) do if not S[k].box:HasFocus() then S[k].box:SetText(tostring(get(P.kind, P.part, k) or 0)) end end
    end
    P.gridB:Mark(A.sv.global.edGrid ~= false); P.undoB:SetAlpha(#undo > 0 and 1 or 0.4)
    S.lines.tailOn = p ~= nil and not p.o.bare
    local key = P.kind .. "/" .. P.part
    if S.of ~= key then S.of = key; S.w:SetVerticalScroll(0); S.lines:Fill(key, S.lines.made[key] and {} or E.RowsFor(P.kind, P.part, p), A) else S.lines:Read() end
  end
  -- the list at the left
  if LIST > 0 then
    local find = U.Edit(row, LIST - 10, "Search"); find:SetPoint("TOPLEFT", 12, -4); find:SetHeight(24)
    local s = U.Scroll(row); s:SetPoint("TOPLEFT", 12, -34); s:SetPoint("BOTTOM", row, "BOTTOM", 0, 34); s:SetWidth(LIST - 6)
    local lines, word = {}, ""; P.lines, P.find = lines, find
    find.typed = function(v) word = strtrim(v or ""):lower(); s:SetVerticalScroll(0); P:List() end
    function P:List()
      local n, y2 = 0, 0
      local function line() n = n + 1; local b = lines[n]
        if not b then b = CreateFrame("Button", nil, s.child); b:SetHeight(22); b.bg = U.Round(b, "chosen", 1); b.bg:SetAllPoints(); b.t = U.Text(b, 13); b.t:SetPoint("LEFT", 8, 0); b.t:SetPoint("RIGHT", -24, 0); b.t:SetWordWrap(false); b.t:SetJustifyH("LEFT"); b.d = CreateFrame("Button", nil, b); b.d:SetSize(20, 20); b.d:SetPoint("RIGHT", -2, 0); b.d.p = U.Pic(b.d, "dot", 8, "soft"); b.d.p:SetPoint("CENTER"); U.Hint(b.d, "Painted or not", "Green: it has our look. Click to switch it.")
          b:SetScript("OnEnter", function() if b.k and b.k ~= P.kind then b.bg:SetAlpha(0.5) end end); b:SetScript("OnLeave", function() if b.k ~= P.kind then b.bg:SetAlpha(0) end end); b:SetScript("OnClick", function() if b.k then P.kind = b.k; P.part = ALL; P.fitNow = true; P:Read() end end); b.d:SetScript("OnClick", function() if b.flip then b.flip(); P:List() end end); lines[n] = b end
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y2); b:SetPoint("RIGHT", -8, 0); b:Show(); return b end
      for _, g in ipairs(cfg.list()) do
        local hit = {}; for _, q in ipairs(g[2]) do if word == "" or q[2]:lower():find(word, 1, true) or g[1]:lower():find(word, 1, true) then hit[#hit + 1] = q end end
        if #hit > 0 then
          local h = line(); h.k, h.flip = nil, nil; h.bg:SetAlpha(0); h.d:Hide(); h.t:SetText(g[1]); h.t:SetFont(U.BOLD, 12, ""); U.Wear(h.t, "accent"); h:EnableMouse(false); y2 = y2 + 22
          for _, q in ipairs(hit) do local b = line(); b.k, b.flip = q[1], q[4]; b:EnableMouse(true); local me = q[1] == P.kind; b.bg:SetAlpha(me and 1 or 0); b.t:SetFont(U.FONT, 13, ""); b.t:SetText(q[2]); U.Wear(b.t, me and "gold" or "text"); b.d:SetShown(q[3] ~= nil); if q[3] then U.Wear(b.d.p, q[3]() and "good" or "soft") end y2 = y2 + 23 end
          y2 = y2 + 6
        end
      end
      for i = n + 1, #lines do lines[i]:Hide() end
      s.child:SetHeight(math.max(y2, 1)); s.Draw()
    end
  end
  function P:Read() if P.List then P:List() end if many then many:Read() end for _, b in ipairs(chips) do b:Mark(b.k == P.kind) end if row:IsVisible() then P:Draw() end end
  function P:Height() local h = high(); if h ~= H then H = h; row:SetHeight(H); P.fitNow = true; C_Timer.After(0, function() if row:IsVisible() then P:Draw() end end) end return H end
  P.obj, P.hits, P.S, P.stage = obj, hits, S, stage
  row:SetHeight(H)
  return P
end
