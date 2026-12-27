-- The blocks. read() returns: text, state (nil fine / "soon" / "now"), share 0-1 for a fill. card(add) fills the hover card. click(button) does the obvious thing.
local _, A = ...
local U = A.UI
local B = { list = {}, by = {} }
A.B = B
local P = A.Plain
local function block(b) B.list[#B.list + 1] = b; B.by[b.id] = b end
local login = { t = 0 }
B.login = login
local GOLD, SOFT, GOOD, BAD = "|cfff0c060", "|cffa6a6a6", "|cff40ff59", "|cffff5c4d"
local function chars() local g = A.sv.global; g.gold = g.gold or {}; return g.gold end
function B.Note()                       -- (never at logout: the game answers 0 there)
  local m = P(GetMoney())
  if not m then return end
  local _, class = UnitClass("player")
  chars()[A.char] = { m = m, c = class, l = P(UnitLevel("player")) }
  local day = date("%Y-%m-%d")
  local g = A.sv.global
  g.days = g.days or {}
  if login.last then
    local d = m - login.last
    if d > 0 then login.made = login.made + d elseif d < 0 then login.spent = login.spent - d end
    if d ~= 0 then g.days[day] = (g.days[day] or 0) + d end
  end
  login.last = m
end
function B.Login()
  login.t, login.made, login.spent, login.last, login.kills, login.loot = GetTime(), 0, 0, nil, 0, 0
  login.xp, login.level = 0, P(UnitLevel("player"), 0); login.lastXP, login.lastMax = P(UnitXP("player"), 0), P(UnitXPMax("player"), 0)
  B.Note()
  local g, keep = A.sv.global.days or {}, {}
  for i = 0, 6 do local k = date("%Y-%m-%d", time() - i * 86400); keep[k] = g[k] end
  A.sv.global.days = keep
end
function B.XP()
  local x, m = P(UnitXP("player")), P(UnitXPMax("player"))
  if not x or not m then return end
  local d = x - login.lastXP
  if m ~= login.lastMax then d = login.lastMax - login.lastXP + x end
  if d > 0 then login.xp = login.xp + d end
  login.lastXP, login.lastMax = x, m
end
local function hours() return math.max((GetTime() - login.t) / 3600, 1 / 60) end

block({ id = "gold", name = "Gold", events = { "PLAYER_MONEY" }, read = function() local m = P(GetMoney()); return m and U.Money(m) end,
  card = function(add)
    local all, n = 0, {}
    for k, c in pairs(chars()) do n[#n + 1] = { k, c }; all = all + (c.m or 0) end
    table.sort(n, function(a, b) return a[2].m > b[2].m end)
    for i = 1, math.min(#n, 12) do add((n[i][1]:match("^(.-)%-") or n[i][1]), U.Money(n[i][2].m), U.ClassHex(n[i][2].c)) end
    add("Together", U.Money(all), "e0a87f"); local t = (A.sv.global.days or {})[date("%Y-%m-%d")] or 0; add("Today", (t < 0 and "-" or "") .. U.Money(math.abs(t)), "a6a6a6")
  end, click = function() if InCombatLockdown() then A:Print("open your bags with their key during a fight.") elseif ToggleAllBags then ToggleAllBags() end end })
block({ id = "hour", name = "Gold per hour", events = { "PLAYER_MONEY" }, every = 30, read = function() local d = (login.made - login.spent) / hours(); return (d < 0 and "-" or "") .. U.Money(math.floor(math.abs(d))) .. SOFT .. " /h|r" end,
  card = function(add) add("Made since you logged in", U.Money(login.made)); add("Spent", U.Money(login.spent)); add("Played", U.Time(GetTime() - login.t)) 
    for i = 0, 6 do local k = date("%Y-%m-%d", time() - i * 86400); local v = (A.sv.global.days or {})[k]; if v then add(date("%A", time() - i * 86400), (v < 0 and "-" or "") .. U.Money(math.abs(v)), "a6a6a6") end end
  end })
-- the extra one: everything since you logged in, in one place
block({ id = "today", name = "Since you logged in", events = { "PLAYER_XP_UPDATE", "PLAYER_MONEY", "ENCOUNTER_END", "PLAYER_LEVEL_UP" }, every = 30, read = function() return (U.Time(GetTime() - login.t):gsub(":%d%d$", " m"):gsub(" h$", " h")) end,
  card = function(add)
    add("Played", U.Time(GetTime() - login.t)); add("Gold", (login.made < login.spent and "-" or "") .. U.Money(math.abs(login.made - login.spent)))
    add("Experience", ("%d"):format(login.xp)); local l = P(UnitLevel("player"), login.level) - login.level; if l > 0 then add("Levels", "+" .. l, "40ff59") end
    add("Bosses", tostring(login.kills)); if login.rep then for f, v in pairs(login.rep) do add(f, (v > 0 and "+" or "") .. v, "8fb7ff") end end
  end })
block({ id = "bags", name = "Bag space", events = { "BAG_UPDATE_DELAYED" }, read = function()
    local free, all = 0, 0
    for b = 0, 4 do local n = C_Container.GetContainerNumSlots(b); all = all + n; if n > 0 then local f, kind = C_Container.GetContainerNumFreeSlots(b); if kind == 0 then free = free + f else all = all - n end end end
    return A.db.bagsUsed and (all - free) .. SOFT .. "/" .. all .. "|r" or free .. SOFT .. " free|r", free == 0 and "now" or free <= A.db.limits.bags and "soon" or nil
  end, card = function(add)
    local junk = 0
    for b = 0, 4 do
      local n = C_Container.GetContainerNumSlots(b)
      if n > 0 then
        add(b == 0 and "Backpack" or "Bag " .. b, (C_Container.GetContainerNumFreeSlots(b)) .. " of " .. n .. " free")
        for s = 1, n do local i = C_Container.GetContainerItemInfo(b, s); if i and i.quality == 0 and i.itemID then junk = junk + (select(11, C_Item.GetItemInfo(i.itemID)) or 0) * (i.stackCount or 1) end end
      end
    end
    add("Grey items are worth", U.Money(junk), "a6a6a6")
  end, click = function() if InCombatLockdown() then A:Print("open your bags with their key during a fight.") elseif ToggleAllBags then ToggleAllBags() end end })
local SLOTS = { { 1, "Head" }, { 3, "Shoulders" }, { 5, "Chest" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 9, "Wrists" }, { 10, "Hands" }, { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged" } }
local function gear()
  local worst, sum, n, l = 1, 0, 0, {}
  for _, s in ipairs(SLOTS) do
    local c, m = GetInventoryItemDurability(s[1]); c, m = P(c), P(m)
    if c and m and m > 0 then local v = c / m; worst = math.min(worst, v); sum = sum + v; n = n + 1; l[n] = { s[2], v } end
  end
  table.sort(l, function(a, b) return a[2] < b[2] end)
  return n > 0 and worst or nil, n > 0 and sum / n, l
end
block({ id = "gear", name = "Gear", events = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED" }, read = function()
    local w = gear(); if not w then return "100%" end
    return ("%d%%"):format(w * 100 + 0.5), w <= 0.1 and "now" or w <= A.db.limits.gear / 100 and "soon" or nil
  end, card = function(add)
    local _, avg, l = gear()
    for i = 1, math.min(4, #(l or {})) do add(l[i][1], ("%d%%"):format(l[i][2] * 100 + 0.5), l[i][2] <= 0.1 and "ff5c4d" or l[i][2] <= A.db.limits.gear / 100 and "f0c060" or "40ff59") end
    if avg then add("All together", ("%d%%"):format(avg * 100 + 0.5), "a6a6a6") end
    if A.sv.global.repair then add("Last repair price seen", U.Money(A.sv.global.repair), "a6a6a6") end
  end, click = function() if ToggleCharacter and not InCombatLockdown() then ToggleCharacter("PaperDollFrame") end end })
local function rep() local f = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData(); if f and f.factionID and f.factionID ~= 0 then local lo, hi, v = P(f.currentReactionThreshold), P(f.nextReactionThreshold), P(f.currentStanding); if lo and hi and v then return f, hi > lo and (v - lo) / (hi - lo) or 1, v - lo, hi - lo end end end
local function standing(r) return rawget(_G, "FACTION_STANDING_LABEL" .. tostring(r)) or "" end
block({ id = "rep", name = "Reputation", events = { "UPDATE_FACTION" }, read = function() local f, s = rep(); if not f then return SOFT .. "No faction followed|r" end return f.name .. " " .. ("%d%%"):format(s * 100), nil, s end,
  card = function(add) local f, _, v, m = rep(); if f then add(f.name, standing(f.reaction), "8fb7ff"); if m > 0 then add("So far", ("%d of %d"):format(v, m)) end else add("Follow a faction in the reputation window to see it here.", "") end end,
  click = function() if ToggleCharacter and not InCombatLockdown() then ToggleCharacter("ReputationFrame") end end })
block({ id = "xp", name = "Experience", events = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "UPDATE_FACTION" }, read = function()
    local l = P(UnitLevel("player"), 1)
    if l >= GetMaxPlayerLevel() then return B.by.rep.read() end                  -- (at the top the followed faction takes its place)
    local x, m = P(UnitXP("player")), P(UnitXPMax("player"))
    if not x or not m or m == 0 then return end
    return ("Level %d  %d%%"):format(l, x / m * 100), nil, x / m
  end, card = function(add)
    local l = P(UnitLevel("player"), 1)
    if l >= GetMaxPlayerLevel() then return B.by.rep.card(add) end
    local x, m, r = P(UnitXP("player"), 0), math.max(P(UnitXPMax("player"), 1), 1), P(GetXPExhaustion() or 0, 0)
    add("Still to go", ("%d"):format(m - x)); add("Rested", ("%d%%"):format(r / m * 100), "8fb7ff")
    local h = login.xp / hours(); if h > 0 then add("An hour", ("%d"):format(h)); add("Next level in about", U.Time((m - x) / h * 3600), "e0a87f") end
  end })
local function online()
  local o = {}
  if C_FriendList and C_FriendList.GetNumFriends then for i = 1, C_FriendList.GetNumFriends() do local f = C_FriendList.GetFriendInfoByIndex(i); if f and f.connected then o[#o + 1] = { P(f.name, "?"), P(f.level, 0), P(f.area, ""), P(f.className, "") } end end end
  if C_BattleNet and C_BattleNet.GetFriendAccountInfo and BNGetNumFriends then
    for i = 1, (BNGetNumFriends()) or 0 do local f = C_BattleNet.GetFriendAccountInfo(i); local g = f and f.gameAccountInfo; if g and g.isOnline and g.characterName then o[#o + 1] = { P(g.characterName, "?"), P(g.characterLevel, 0), P(g.areaName, ""), P(g.className, ""), P(f.accountName) } end end
  end
  return o
end
B.Online = online
block({ id = "friends", name = "Friends", events = { "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED" }, read = function() return #online() .. SOFT .. " friends|r" end,
  card = function(add) local o = online(); if #o == 0 then add("Nobody is on right now.", "") end for i = 1, math.min(#o, 15) do add(o[i][1] .. SOFT .. "  " .. o[i][2] .. "|r", o[i][3]) end end,
  click = function() if ToggleFriendsFrame and not InCombatLockdown() then ToggleFriendsFrame(1) end end })
block({ id = "guild", name = "Guild", events = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE" }, read = function() if not IsInGuild() then return SOFT .. "No guild|r" end local _, on = GetNumGuildMembers(); return P(on, 0) .. SOFT .. " in guild|r" end,
  card = function(add)
    if not IsInGuild() then return end
    local m = GetGuildRosterMOTD and P(GetGuildRosterMOTD()); if m and m ~= "" then add(m, "", "f0c060") end
    local n = 0
    for i = 1, GetNumGuildMembers() do local name, _, _, l, _, zone, _, _, on, _, class = GetGuildRosterInfo(i); if P(on) then n = n + 1; if n <= 15 then add((P(name, "?"):match("^[^-]+") or "?") .. SOFT .. "  " .. P(l, 0) .. "|r", P(zone, ""), U.ClassHex(P(class))) end end end
    if n > 15 then add("and " .. n - 15 .. " more", "", "a6a6a6") end
  end, click = function() if ToggleGuildFrame and not InCombatLockdown() then ToggleGuildFrame() end end })
block({ id = "mail", name = "Mail", events = { "UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE" }, read = function() local h = HasNewMail(); return h and "New mail" or SOFT .. "No mail|r", h and "soon" or nil end,
  card = function(add) if not HasNewMail() then add("Nothing new.", ""); return end add("From", "", "e0a87f"); if GetLatestThreeSenders then for _, s in ipairs({ GetLatestThreeSenders() }) do s = P(s); if s then add(s, "") end end end end })
local function clock(h, m) if A.db.clock24 then return ("%02d:%02d"):format(h, m) end return ("%d:%02d %s"):format((h - 1) % 12 + 1, m, h < 12 and "am" or "pm") end
block({ id = "clock", name = "Clock", every = 5, read = function() if A.db.clockServer then return clock(GetGameTime()) end return clock(tonumber(date("%H")), tonumber(date("%M"))) end,
  card = function(add)
    add("Your time", clock(tonumber(date("%H")), tonumber(date("%M")))); add("Server time", clock(GetGameTime()))
    if GetNumSavedInstances then for i = 1, GetNumSavedInstances() do local name, _, reset, _, locked = GetSavedInstanceInfo(i); if P(locked) and P(reset, 0) > 0 then add(P(name, "?"), ("%d days %d h"):format(reset / 86400, reset % 86400 / 3600), "f0c060") end end end
  end, click = function() if ToggleTimeManager then ToggleTimeManager() end end })
block({ id = "place", name = "Location", events = { "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }, every = 1, read = function()
    local z = P(GetMinimapZoneText()) or P(GetRealZoneText()) or ""
    if A.db.coords and not IsInInstance() then
      local map = C_Map.GetBestMapForUnit("player"); local p = map and C_Map.GetPlayerMapPosition(map, "player")
      if p then local x, y = p:GetXY(); if P(x) and P(y) then z = z .. SOFT .. ("  %.0f, %.0f|r"):format(x * 100, y * 100) end end
    end
    return z
  end, card = function(add) add(P(GetRealZoneText(), ""), ""); local s = P(GetSubZoneText(), ""); if s ~= "" then add(s, "") end if IsResting() then add("You rest here", "", "8fb7ff") end end,
  click = function() if ToggleWorldMap and not InCombatLockdown() then ToggleWorldMap() end end })
block({ id = "speed", name = "Speed", every = 0.5, read = function() local s = P((GetUnitSpeed("player"))); return s and ("%d%%"):format(s / 7 * 100 + 0.5) end, card = function(add) add("100% is running on foot.", "") end })
block({ id = "delay", name = "Delay and frames", every = 3, read = function() local _, _, h, w = GetNetStats(); local ms = math.max(h or 0, w or 0); return ms .. SOFT .. " ms  |r" .. math.floor(GetFramerate() + 0.5) .. SOFT .. " fps|r", ms > 400 and "now" or ms > 200 and "soon" or nil end,
  card = function(add) local d, u, h, w = GetNetStats(); add("Home", h .. " ms"); add("World", w .. " ms"); add("Pictures a second", ("%d"):format(GetFramerate())) end })
local REAGENT = { WARLOCK = { 6265 }, MAGE = { 17031, 17032, 17020 }, PRIEST = { 17029, 17028 }, SHAMAN = { 17030, 17057, 17058 }, DRUID = { 17026, 17021 }, PALADIN = { 17033, 21177 }, ROGUE = { 5140, 8923 } }
local function carried()
  local o = {}
  local ammo = GetInventoryItemID("player", 0)
  if ammo then o[1] = ammo end
  local _, class = UnitClass("player")
  for _, id in ipairs(REAGENT[class] or {}) do o[#o + 1] = id end
  for _, id in ipairs(A.db.items) do o[#o + 1] = id end
  return o
end
block({ id = "items", name = "Ammo and reagents", events = { "BAG_UPDATE_DELAYED" }, read = function()
    local l = carried(); if #l == 0 then return SOFT .. "Nothing to count|r" end
    local id, n = l[1], C_Item.GetItemCount(l[1])
    for _, q in ipairs(l) do local c = C_Item.GetItemCount(q); if c > 0 and c < n or n == 0 and c > 0 then id, n = q, c end end
    return n .. SOFT .. " " .. (C_Item.GetItemNameByID(id) or "") .. "|r", n > 0 and n <= A.db.limits.items and "soon" or nil
  end, card = function(add) for _, id in ipairs(carried()) do add(C_Item.GetItemNameByID(id) or "Item " .. id, tostring(C_Item.GetItemCount(id))) end add("Add more in the settings, by item number.", "", "a6a6a6") end })
block({ id = "skills", name = "Professions", events = { "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL" }, read = function()
    local a = GetProfessions and { GetProfessions() } or {}
    if a[1] then local n, _, r, m = GetProfessionInfo(a[1]); if P(n) then return n .. " " .. P(r, 0) .. SOFT .. "/" .. P(m, 0) .. "|r" end end
    return SOFT .. "No profession|r"
  end, card = function(add) if GetProfessions then for i = 1, 6 do local p = select(i, GetProfessions()); if p then local n, _, r, m = GetProfessionInfo(p); add(P(n, "?"), P(r, 0) .. " of " .. P(m, 0)) end end end end })
block({ id = "menu", name = "Game menu", read = function() return "Menu" end, card = function(add) add("Opens the game's menu.", "") end,
  click = function() if InCombatLockdown() then A:Print("not during a fight.") elseif GameMenuFrame then GameMenuFrame:Show() end end })
-- other addons that offer a text (the usual broker way): each becomes a block of its own
function B.Feeds()
  local LS = rawget(_G, "LibStub")
  local ldb = LS and LS("LibDataBroker-1.1", true)
  if not ldb then return end
  local function take(name, o)
    if B.by["f:" .. name] or name:find("^Tidbits") then return end
    block({ id = "f:" .. name, name = name, feed = true, icon = o.icon, read = function() return P(o.text) or o.label or name end, enter = o.OnTooltipShow and function(f) GameTooltip:SetOwner(f, "ANCHOR_NONE"); o.OnTooltipShow(GameTooltip); return GameTooltip end or nil,
      card = function(add) add(name, "") end, click = function(btn, f) if o.OnClick then o.OnClick(f, btn) end end })
    ldb.RegisterCallback(B, "LibDataBroker_AttributeChanged_" .. name .. "_text", function() A:Fire("FEED", "f:" .. name) end)
  end
  for name, o in ldb:DataObjectIterator() do take(name, o) end
  ldb.RegisterCallback(B, "LibDataBroker_DataObjectCreated", function(_, name, o) take(name, o); A:Changed("feeds") end)
end
