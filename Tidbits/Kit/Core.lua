-- The shared base every addon of the set carries its own copy of (kit/ in the workshop; tools/build.py copies it).
-- It holds: events, saved settings, profiles, looks, share codes, jobs that wait for the end of a fight.
local ADDON, A = ...
A.ADDON, A.KIT = ADDON, 1
A.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

-- one small table all our addons share, so they can find each other. Data only.
TheCollectiveHub = type(TheCollectiveHub) == "table" and TheCollectiveHub or {}
local hub = TheCollectiveHub
hub.addons, hub.movers, hub.listeners = hub.addons or {}, hub.movers or {}, hub.listeners or {}
A.hub = hub

-- ---------------------------------------------------------------- problems
local seen = {}
A.errs = {}
function A.Report(err)
  err = tostring(err)
  if seen[err] then return end
  seen[err] = true
  if #A.errs < 20 then A.errs[#A.errs + 1] = err end
  local h = geterrorhandler and geterrorhandler()
  if h then h(ADDON .. ": " .. err) end
end
local function try(fn, ...)
  local ok, a, b, c = pcall(fn, ...)
  if ok then return a, b, c end
  A.Report(a)
end
A.Try = try

-- a value the game keeps hidden may be handed to a bar or a text, never compared or counted with
function A.Secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
-- v when it can be read, otherwise the fallback
function A.Plain(v, fallback) if v == nil or A.Secret(v) then return fallback end return v end

function A.Copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = A.Copy(v) end
  return o
end
-- where a whole word stands in a text, in any language: a letter before or after it (accents too) means it is part of a longer word
local function ascii(b) return b >= 65 and b <= 90 or b >= 97 and b <= 122 end
-- (accented, Greek and Cyrillic letters begin with C3 to D4; quotes, dots and Asian signs do not)
local function after(s, i) local b = s:byte(i); return b ~= nil and (ascii(b) or b >= 195 and b <= 212) end
local function before(s, i)
  local b = s:byte(i)
  if not b then return false end
  if b >= 128 then while b and b >= 128 and b < 192 do i = i - 1; b = s:byte(i) end return b ~= nil and b >= 195 and b <= 212 end
  if not ascii(b) and not (b >= 48 and b <= 57) then return false end
  if s:sub(math.max(1, i - 9), i):find("^|c%x%x%x%x%x%x%x%x$") or s:sub(math.max(1, i - 1), i):find("^|[rhtnHTN]$") then return false end          -- (the end of a colour code is no letter)
  return ascii(b)
end
function A.Word(s, w, from)
  local i = from or 1
  while w ~= "" do
    local a, z = s:find(w, i, true)
    if not a then return end
    if not before(s, a - 1) and not after(s, z + 1) then return a, z end
    i = a + 1
  end
end
function A.Clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
function A.Round(v) return math.floor(v + 0.5) end

-- ---------------------------------------------------------------- events (only while the addon is switched on)
local evf, unitf = CreateFrame("Frame"), {}
local onEvents, always = {}, {}
local live = false
local function hasUse(event) return (always[event] and #always[event] > 0) or (live and onEvents[event] and #onEvents[event] > 0) end
local function sync(event)
  if hasUse(event) then pcall(evf.RegisterEvent, evf, event) else pcall(evf.UnregisterEvent, evf, event) end
end
evf:SetScript("OnEvent", function(_, event, ...)
  local list = always[event]
  if list then for i = 1, #list do try(list[i], ...) end end
  list = live and onEvents[event]
  if list then for i = 1, #list do try(list[i], ...) end end
end)
function A:On(event, fn) onEvents[event] = onEvents[event] or {}; table.insert(onEvents[event], fn); sync(event) end
function A:Always(event, fn) always[event] = always[event] or {}; table.insert(always[event], fn); sync(event) end
-- fn(...) for one unit only: the game filters, so nothing runs for the other 39 people in a raid
function A:OnUnit(event, unit, fn)
  local f = CreateFrame("Frame")
  f.event, f.unit = event, unit
  f:SetScript("OnEvent", function(_, _, ...) try(fn, ...) end)
  unitf[#unitf + 1] = f
  if live then pcall(f.RegisterUnitEvent, f, event, unit) end
end
function A:EventCount()
  local n = 0
  if live then for _ in pairs(onEvents) do n = n + 1 end n = n + #unitf end
  return n
end

-- messages inside the addon
local bus = {}
function A:Listen(msg, fn) bus[msg] = bus[msg] or {}; table.insert(bus[msg], fn) end
function A:Fire(msg, ...) for _, fn in ipairs(bus[msg] or {}) do try(fn, ...) end end

-- ---------------------------------------------------------------- things that run every so often
local clock, jobs = CreateFrame("Frame"), {}
clock:Hide()
clock:SetScript("OnUpdate", function(_, dt)
  for i = #jobs, 1, -1 do
    local j = jobs[i]
    if j.dead then table.remove(jobs, i)
    else
      j.t = j.t + dt
      if j.t >= j.every then local t = j.t; j.t = 0; try(j.fn, t) end
    end
  end
  if #jobs == 0 then clock:Hide() end
end)
-- every = 0 runs each frame. Returns a handle for A:Stop. The clock sleeps when nobody needs it.
function A:Every(every, fn)
  local j = { every = every, fn = fn, t = 0 }
  jobs[#jobs + 1] = j
  clock:Show()
  return j
end
function A:Stop(j) if j then j.dead = true end return nil end
function A:Running() local n = 0; for _, j in ipairs(jobs) do if not j.dead then n = n + 1 end end return n end

-- ---------------------------------------------------------------- jobs that must wait for the end of a fight
local waiting, order = {}, {}
function A:Safe(key, fn)
  if not InCombatLockdown() then try(fn); return true end
  if not waiting[key] then order[#order + 1] = key end
  waiting[key] = fn
  return false
end
A:Always("PLAYER_REGEN_ENABLED", function()
  if #order == 0 then return end
  local o, w = order, waiting
  order, waiting = {}, {}
  for _, key in ipairs(o) do
    if InCombatLockdown() then A:Safe(key, w[key]) else try(w[key]) end
  end
end)

-- ---------------------------------------------------------------- saved settings
local function walk(t, path, make)
  local last
  for key in path:gmatch("[^%.]+") do
    key = tonumber(key) or key
    if last ~= nil then
      if type(t[last]) ~= "table" then if not make then return end t[last] = {} end
      t = t[last]
    end
    last = key
  end
  return t, last
end
-- puts back what is missing and mends what has the wrong kind of value. Paths in cfg.open keep whatever is in them.
local function clean(t, d, path)
  for k, v in pairs(d) do
    local p = path and (path .. "." .. tostring(k)) or tostring(k)
    if type(v) == "table" then
      if type(t[k]) ~= "table" then t[k] = A.Copy(v)
      elseif not A.cfg.open[p] then clean(t[k], v, p) end
    elseif type(t[k]) ~= type(v) then t[k] = v
    elseif A.colours[p] then if not t[k]:match("^%x%x%x%x%x%x$") then t[k] = v end
    elseif A.allowed[p] then if not A.allowed[p][t[k]] then t[k] = v end
    elseif type(v) == "number" then
      local lim = A.limits[p]
      if t[k] ~= t[k] then t[k] = v elseif lim then t[k] = A.Clamp(t[k], lim[1], lim[2]) end
    end
  end
end
A.limits, A.allowed, A.colours = {}, {}, {}
-- places on the screen that make no sense are dropped, whoever wrote them
local function fine(n) return type(n) == "number" and n == n and math.abs(n) <= 5000 end
local function tidy(p)
  if type(p.ed) == "table" then for k, t in pairs(p.ed) do if type(t) ~= "table" then p.ed[k] = nil else for id, v in pairs(t) do if type(v) ~= "table" then t[id] = nil elseif A.cfg.edCheck and A.cfg.edCheck(k, id, v) then else          -- (an addon may check its own kind of parts)
    local function n(key, lo, hi) local q = v[key]; if q ~= nil then v[key] = type(q) == "number" and q == q and A.Clamp(q, lo, hi) or nil end end
    n("x", -600, 600); n("y", -400, 400); n("s", 0.3, 4); n("o", 0.05, 1); for _, q in ipairs({ "rnd", "edge", "cut" }) do n(q, q == "cut" and 1 or 0, q == "rnd" and 8 or q == "edge" and 3 or 24); if v[q] then v[q] = math.floor(v[q] + 0.5) end end n("glow", 0, 1); n("len", 0.1, 1.5); n("back", 0, 1)
    for _, q in ipairs({ "tex", "face" }) do local x = v[q]; if type(x) ~= "string" or #x > 100 or not (x:find("^%l+$") or x:find("^sm:[^|%c]+$")) or x == "own" then v[q] = nil end end
    for _, q in ipairs({ "col", "ec", "bc" }) do local x = v[q]; if type(x) ~= "string" or not (x:find("^%x%x%x%x%x%x$") or x == "class" and q ~= "bc") then v[q] = nil end end
    if not ({ right = 1, left = 1, up = 1, down = 1 })[v.to] then v.to = nil end if not ({ LEFT = 1, CENTER = 1, RIGHT = 1 })[v.side] then v.side = nil end v.shade = v.shade == true or nil; if type(v.say) ~= "string" or not v.say:find("^%l+$") then v.say = nil end if not ({ none = 1, thin = 1, thick = 1 })[v.line] then v.line = nil end v.hide = v.hide == true or nil; if v.when ~= "fight" and v.when ~= "calm" then v.when = nil end
  end end end end end
  for k, at in pairs(p.pos) do if type(at) ~= "table" or not fine(at[1]) or not fine(at[2]) then p.pos[k] = nil end end
  for k, t in pairs(p.ties) do if type(t) ~= "table" or type(t.to) ~= "string" or not fine(t.x) or not fine(t.y) then p.ties[k] = nil end end
end
A.Tidy = tidy
function A:Get(path)          -- (a path, or { get, set })
  if type(path) == "table" then return path[1]() end
  local t, k = walk(A.db, path)
  if t then return t[k] end
end
local pending
function A:Changed(path)
  A:Fire("SETTING", path)
  if pending then return end
  pending = true
  C_Timer.After(0, function() pending = nil; if live and A.OnRefresh then try(A.OnRefresh) end; A:Fire("REFRESHED") end)
end
function A:Set(path, value)
  if type(path) == "table" then return path[2](value) end
  local t, k = walk(A.db, path, true)
  if t[k] == value then return end
  t[k] = value
  if A.lookKeys[path] then A.db.look = "custom" end
  if path == "on" or path == "anyway" then A:Switch() end
  A:Changed(path)
end
function A:Default(path) local t, k = walk(A.cfg.defaults, path); return t and t[k] end

-- ---------------------------------------------------------------- looks: ready-made ones, and your own on top
A.lookKeys = {}
A.keepKeys = {}          -- (sizes and such of the pieces: not part of a look, but of your own layout)
function A:Look(id)
  for _, l in ipairs(A.cfg.looks) do if l.id == id then return l end end
end
-- a look only changes the settings it names, everything else stays yours
function A.Missing(values) local o = {}; for path in pairs(A.lookKeys) do if path ~= "pos" and values[path] == nil then o[path] = true end end return o end
function A:UseLook(id)
  local l = A:Look(id)
  local values = l and l.values or (A.sv.layouts[id])
  if not values then return false end
  for path, v in pairs(values) do
    local t, k = walk(A.db, path, true)
    t[k] = A.Copy(v)
  end
  if not l then for path in pairs(A.Missing(values)) do local d, k = walk(A.cfg.defaults, path); local t, k2 = walk(A.db, path, true); if d then t[k2] = A.Copy(d[k]) end end end          -- (your own layout from before a setting existed: that one as it came)
  if values.pos then A.db.ties = A.Copy(values.ties or {}) end          -- (a look says where everything stands)
  A.db.look = id
  clean(A.db, A.cfg.defaults); tidy(A.db); if A.cfg.check then try(A.cfg.check, A.db) end
  if A.PlaceAll then A:PlaceAll() end
  A:Fire("LOOK", id)
  A:Changed("look")
  return true
end
function A:KeepLayout(name)
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 32)
  if name == "" or name == "custom" or A:Look(name) then return false end
  local values = {}
  for path in pairs(A.lookKeys) do values[path] = A.Copy(A:Get(path)) end
  if next(A.keepKeys) then values.pos = A.Copy(A.db.pos); for path in pairs(A.keepKeys) do values[path] = A.Copy(A:Get(path)) end end          -- (a size or a stand without its place would jump)
  values.ties = values.pos and A.Copy(A.db.ties) or nil
  values.round, values.ed = A.db.round, A.Copy(A.db.ed)          -- (your own layouts keep the roundness and what you changed in the editor)
  A.sv.layouts[name] = values
  A.db.look = name
  A:Changed("look")
  return true
end
function A:DropLayout(name)
  if not A.sv.layouts[name] then return false end
  A.sv.layouts[name] = nil
  if A.db.look == name then A.db.look = "custom" end
  A:Changed("look")
  return true
end

-- ---------------------------------------------------------------- profiles
local function charKey()
  local n, r = UnitName("player"), GetRealmName and GetRealmName()
  return tostring(A.Plain(n, "?")) .. "-" .. tostring(r or "?")
end
function A:Profile() return A.sv.chars[A.char] or "Default" end
function A:Profiles()
  local o = {}
  for name in pairs(A.sv.profiles) do o[#o + 1] = name end
  table.sort(o)
  return o
end
local function open(name)
  local p = A.sv.profiles[name]
  if type(p) ~= "table" then p = {}; A.sv.profiles[name] = p end
  clean(p, A.cfg.defaults); tidy(p)
  if p.look ~= "custom" and not A:Look(p.look) and not A.sv.layouts[p.look] then p.look = "custom" end
  A.db = p
  if A.cfg.check then try(A.cfg.check, p) end          -- (also a profile from before a setting existed)
end
function A:UseProfile(name, copyFrom)
  if type(name) ~= "string" or name == "" then return false end
  if not A.sv.profiles[name] then A.sv.profiles[name] = A.Copy(A.sv.profiles[copyFrom or ""] or {}) end
  A.sv.chars[A.char] = name
  open(name)
  A:Switch()
  A:Fire("PROFILE", name)
  A:PlaceAll()
  A:Changed("profile")
  return true
end
function A:DropProfile(name)
  if name == "Default" or not A.sv.profiles[name] then return false end
  local was = A:Profile()
  A.sv.profiles[name] = nil
  for c, p in pairs(A.sv.chars) do if p == name then A.sv.chars[c] = nil end end
  if was == name then A:UseProfile("Default") end
  return true
end
function A:ResetProfile()
  local name = A:Profile()
  A.sv.profiles[name] = {}
  return A:UseProfile(name)
end

-- ---------------------------------------------------------------- share codes: text only, never run as code
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local function b64(s)
  local out = {}
  for i = 1, #s, 3 do
    local a, b, c = s:byte(i, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    for j = 3, (b and (c and 0 or 1) or 2), -1 do
      local x = math.floor(n / 64 ^ j) % 64
      out[#out + 1] = B64:sub(x + 1, x + 1)
    end
  end
  return table.concat(out)
end
local REV
local function unb64(s)
  if not REV then REV = {}; for i = 1, 64 do REV[B64:byte(i)] = i - 1 end end
  local out = {}
  for i = 1, #s, 4 do
    local n, have = 0, 0
    for j = 0, 3 do
      local ch = s:byte(i + j)
      local v = ch and REV[ch]
      if ch and not v then return nil end
      if ch then have = have + 1 end
      n = n * 64 + (v or 0)
    end
    if have == 1 then return nil end
    out[#out + 1] = string.char(math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256):sub(1, have - 1)
  end
  return table.concat(out)
end
local function pack(v, out)
  local t = type(v)
  if t == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
  elseif t == "number" then out[#out + 1] = "n" .. (v == math.floor(v) and math.abs(v) < 1e15 and string.format("%d", v) or string.format("%.14g", v)) .. ";"
  elseif t == "boolean" then out[#out + 1] = v and "T" or "F"
  elseif t == "table" then
    out[#out + 1] = "{"
    local keys = {}
    for k in pairs(v) do if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) if type(a) ~= type(b) then return type(a) == "number" end return a < b end)
    for _, k in ipairs(keys) do
      local tv = type(v[k])
      if tv == "string" or tv == "number" or tv == "boolean" or tv == "table" then pack(k, out); pack(v[k], out) end
    end
    out[#out + 1] = "}"
  end
end
local function unpackAt(s, i, depth)
  if depth > 12 then error("too deep") end
  local c = s:sub(i, i)
  if c == "T" then return true, i + 1 elseif c == "F" then return false, i + 1
  elseif c == "n" then
    local e = s:find(";", i, true) or error("cut off")
    local n = tonumber(s:sub(i + 1, e - 1)) or error("number")
    if n ~= n or n == math.huge or n == -math.huge then error("number") end
    return n, e + 1
  elseif c == "s" then
    local e = s:find(":", i, true) or error("cut off")
    local n = tonumber(s:sub(i + 1, e - 1)) or error("length")
    if n < 0 or e + n > #s then error("cut off") end
    return s:sub(e + 1, e + n), e + n + 1
  elseif c == "{" then
    local t = {}
    i = i + 1
    while s:sub(i, i) ~= "}" do
      if i > #s then error("cut off") end
      local k, v
      k, i = unpackAt(s, i, depth + 1)
      if type(k) ~= "string" and type(k) ~= "number" then error("key") end
      v, i = unpackAt(s, i, depth + 1)
      t[k] = v
    end
    return t, i + 1
  end
  error("unknown part")
end
local function sum(s)
  local n = 7
  for i = 1, #s do n = (n * 31 + s:byte(i)) % 1000003 end
  return tostring(n)
end
function A.Encode(tag, t)
  local out = {}
  pack(t, out)
  local body = table.concat(out)
  return "TC1." .. tag .. "." .. sum(body) .. "." .. b64(body)
end
-- returns the table, or nil and a sentence for the player
function A.Decode(tag, code)
  code = tostring(code or ""):gsub("%s+", "")
  if #code > 200000 then return nil, "That code is too long." end
  local t, s, body = code:match("^TC1%.([%w]+)%.(%d+)%.([%w%-_]+)$")
  if not t then return nil, "That doesn't look like one of our codes." end
  if t ~= tag then return nil, "That code belongs to another addon." end
  body = unb64(body)
  if not body or sum(body) ~= s then return nil, "Part of the code is missing. Copy it again, from the first to the last letter." end
  local ok, v = pcall(unpackAt, body, 1, 0)
  if not ok or type(v) ~= "table" then return nil, "The code can't be read." end
  return v
end
function A:Share() return A.Encode(A.cfg.slug, A.db) end
function A:Import(code, name)
  local t, why = A.Decode(A.cfg.slug, code)
  if not t then return false, why end
  -- only settings we know, in the shapes we know. What may cost you something (cfg.mine) is never taken from a code
  local function keep(src, d, path)
    local o = {}
    for k, v in pairs(d) do
      local p = path and (path .. "." .. tostring(k)) or tostring(k)
      if A.cfg.mine and A.cfg.mine[p] then o[k] = A.Copy(A:Get(p))
      elseif type(v) == "table" and type(src[k]) == "table" then
        o[k] = A.cfg.open[p] and A.Copy(src[k]) or keep(src[k], v, p)
      elseif type(src[k]) == type(v) then o[k] = src[k] end
    end
    return o
  end
  name = name or "Shared"
  local base, n = name, 2
  while A.sv.profiles[name] do name = base .. " " .. n; n = n + 1 end
  A.sv.profiles[name] = keep(t, A.cfg.defaults)
  clean(A.sv.profiles[name], A.cfg.defaults); tidy(A.sv.profiles[name])
  if A.cfg.check then try(A.cfg.check, A.sv.profiles[name]) end
  A:UseProfile(name)
  return true, name
end

-- ---------------------------------------------------------------- on and off
function A:Live() return live end
-- another addon that does the same job: ours rests, so there are never two of a thing on the screen. "anyway" uses ours all the same.
function A:Rival()
  for _, n in ipairs(A.cfg.rivals or {}) do if C_AddOns.IsAddOnLoaded(n) then return n end end
  return A.cfg.rival and try(A.cfg.rival) or nil
end
function A:Switch()
  local other = A.ready and A:Rival() or nil
  A.held = not A.db.anyway and other or nil
  local want = A.db.on and A.ready and not A.held or false
  if want == live then return end
  live = want
  for e in pairs(onEvents) do sync(e) end
  for _, f in ipairs(unitf) do
    if live then pcall(f.RegisterUnitEvent, f, f.event, f.unit) else pcall(f.UnregisterEvent, f, f.event) end
  end
  if live then if A.OnOn then try(A.OnOn) end if A.OnRefresh then try(A.OnRefresh) end
  elseif A.OnOff then try(A.OnOff) end
  A:Fire("SWITCHED", live)
end

function A:Print(msg)
  local f = DEFAULT_CHAT_FRAME or ChatFrame1
  if f then f:AddMessage("|cffe0a87f" .. A.cfg.name .. "|r: " .. tostring(msg)) end
end

-- is a part of Command Center switched on? path: words into its saved settings ("unitFrames.on"). Only read, never written.
function A.CC(path)
  if not C_AddOns.IsAddOnLoaded("CommandCenter") then return false end
  local t = rawget(_G, "CommandCenterDB"); t = type(t) == "table" and t.global
  for k in path:gmatch("[^%.]+") do if type(t) ~= "table" then return false end t = t[k] end
  return t ~= nil and t ~= false, t
end
-- the game's own frame made see-through while ours does its work. It keeps running, and comes back the moment ours rests.
-- Two of ours may want the same frame gone: it comes back when nobody does.
hub.veils = hub.veils or {}
local busyVeil = {}
function A.Veil(names, on)
  for _, n in ipairs(names) do
    local f = type(n) == "string" and rawget(_G, n) or n
    if type(f) == "table" and f.SetAlpha and (on or hub.veils[f] and hub.veils[f][ADDON]) then
      local v = hub.veils[f]
      if not v then
        v = {}; hub.veils[f] = v
        hooksecurefunc(f, "SetAlpha", function(_, a) if next(v) and not busyVeil[f] and (A.Secret(a) or a ~= 0) then busyVeil[f] = true; f:SetAlpha(0); busyVeil[f] = nil end end)
      end
      v[ADDON] = on and true or nil
      busyVeil[f] = true; f:SetAlpha(next(v) and 0 or 1); busyVeil[f] = nil
    end
  end
end

-- ---------------------------------------------------------------- start
-- cfg: name, slug, rev, version, slash, about, icon, defaults, looks, pages, open, start(), command(word, rest)
function A:Setup(cfg)
  A.cfg = cfg
  cfg.open = cfg.open or {}
  cfg.open.pos, cfg.open.ties = true, true
  if cfg.dress then cfg.open.ed = true; cfg.defaults.ed = cfg.defaults.ed or {} end          -- (parts can be dressed, the addon has its own place for that)
  if cfg.editor then cfg.open.ed = true; cfg.defaults.ed = cfg.defaults.ed or {}; table.insert(cfg.pages, 1, { name = "Editor", noPreview = true, { "custom", 452, function(row) return A.E.Page(row) end } }) end
  cfg.looks = cfg.looks or {}
  cfg.defaults.on = cfg.defaults.on ~= false
  cfg.defaults.anyway = false
  if cfg.defaults.round == nil then cfg.defaults.round = 5 end
  A.limits.round = { 0, 12 }
  cfg.defaults.look = cfg.defaults.look or (cfg.looks[1] and cfg.looks[1].id) or "custom"
  cfg.defaults.pos, cfg.defaults.ties = cfg.defaults.pos or {}, cfg.defaults.ties or {}
  for _, l in ipairs(cfg.looks) do for path in pairs(l.values) do A.lookKeys[path] = true end end
  for _, page in ipairs(cfg.pages or {}) do
    for _, o in ipairs(page) do
      if o[1] == "colour" then A.colours[o[2]] = true
      elseif o[1] == "slider" then A.limits[o[2]] = { o[4], o[5] }
      elseif o[1] == "choice" and type(o[4]) == "table" then
        local a = {}
        for _, c in ipairs(o[4]) do a[c[1]] = true end
        A.allowed[o[2]] = a
      end
    end
  end
  hub.addons[cfg.slug] = A
  local CC = _G.CommandCenter
  if type(CC) == "table" and CC.ModuleRev then pcall(CC.ModuleRev, CC, cfg.name, cfg.rev or 1) end
  local up, i = cfg.slug:upper(), 0
  for _, s in ipairs(cfg.slash or { cfg.slug }) do i = i + 1; _G["SLASH_" .. up .. i] = "/" .. s end
  SlashCmdList[up] = function(input)
    local word, rest = tostring(input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "" then A:ToggleWindow()
    elseif word == "on" or word == "off" then A:Set("on", word == "on"); A:Print(word == "on" and "on." or "off. Nothing of it runs now.")
    elseif word == "move" then A:Arrange(not A.arranging)
    elseif word == "reset" then A:ResetProfile(); A:Print("back to how it came.")
    elseif word == "debug" then
      A:Print(("version %s, r%d. On: %s. Events %d, clocks %d. Problems: %d."):format(cfg.version or "?", cfg.rev or 1, tostring(live), A:EventCount(), A:Running(), #A.errs))
      for _, e in ipairs(A.errs) do A:Print(e) end
    elseif not (cfg.command and try(cfg.command, word, rest)) then
      A:Print("/" .. (cfg.slash and cfg.slash[1] or cfg.slug) .. " opens the settings. Also: on, off, move, reset, debug" .. (cfg.words and ", " .. cfg.words or "") .. ".")
    end
  end
end
A:Always("ADDON_LOADED", function(name)
  if name ~= ADDON or A.sv then return end
  local key = ADDON .. "DB"
  if type(_G[key]) ~= "table" then _G[key] = {} end
  local sv = _G[key]
  for _, k in ipairs({ "profiles", "chars", "layouts", "global" }) do if type(sv[k]) ~= "table" then sv[k] = {} end end
  A.sv, A.char = sv, charKey()
  open(A:Profile())
end)
A:Always("PLAYER_LOGIN", function()
  if not A.sv then return end
  local key = charKey()          -- (the name can be missing before this moment)
  if key ~= A.char then A.char = key; open(A:Profile()) end
  A.ready = true
  if A.cfg.start then try(A.cfg.start) end
  A:Switch()
  A:PlaceAll()
  if A.MinimapButton then try(A.MinimapButton) end
  for _, fn in ipairs(hub.listeners) do try(fn, "READY", A) end
end)
