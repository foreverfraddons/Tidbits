-- The game's menu buttons and its bags, for an addon that shows them another way. (Part of the shared base, only for addons that ask for it: "kit": ["Menu"].)
-- Our buttons press the game's own ones: a protected click, so it works in a fight too. The game's row itself is only put away, never changed.
local ADDON, A = ...
local U = A.UI
local P = A.Plain
local M = {}
A.M = M
local hub = A.hub
local FILE = A.MEDIA .. "menu"          -- (one picture with all sixteen signs, four in a row)
local WHERE = {}
for i, n in ipairs({ "you", "craft", "book", "talent", "shield", "quest", "guild", "eye", "horse", "shop", "help", "bag", "key", "menu", "house", "journal" }) do WHERE[n] = { (i - 1) % 4 / 4, math.floor((i - 1) / 4) / 4 } end
function M.Sign(t, n) local w = WHERE[n] or WHERE.menu; t:SetTexture(FILE); t:SetTexCoord(w[1] + 0.002, w[1] + 0.248, w[2] + 0.002, w[2] + 0.248) end
-- id, picture, name, its key, the game's button (the first that is in use)
local ALL = {
  { "char", "you", "Character", "TOGGLECHARACTER0", "CharacterMicroButton" }, { "craft", "craft", "Professions", "TOGGLEPROFESSIONBOOK", "ProfessionMicroButton" },
  { "spells", "book", "Spellbook", "TOGGLESPELLBOOK", "SpellbookMicroButton", "PlayerSpellsMicroButton" }, { "talents", "talent", "Talents", "TOGGLETALENTS", "TalentMicroButton" },
  { "legacy", "shield", "Legacy", "TOGGLELEGACYSYSTEM", "LegacyMicroButton" }, { "achieve", "shield", "Achievements", "TOGGLEACHIEVEMENT", "AchievementMicroButton" }, { "quests", "quest", "Quest log", "TOGGLEQUESTLOG", "QuestLogMicroButton" },
  { "house", "house", "Housing", "TOGGLEHOUSINGDASHBOARD", "HousingMicroButton" }, { "guild", "guild", "Guild", "TOGGLEGUILDTAB", "GuildMicroButton" }, { "finder", "eye", "Group finder", "TOGGLEGROUPFINDER", "LFDMicroButton" },
  { "mounts", "horse", "Mounts and pets", "TOGGLECOLLECTIONS", "CollectionsMicroButton" }, { "journal", "journal", "Adventure guide", "TOGGLEENCOUNTERJOURNAL", "EJMicroButton" }, { "shop", "shop", "Shop", nil, "StoreMicroButton" },
  { "help", "help", "Help", nil, "HelpMicroButton" }, { "menu", "menu", "Game menu", "TOGGLEGAMEMENU", "MainMenuMicroButton" },
}
M.ALL = ALL
local function real(e)
  local bar = rawget(_G, "MicroMenu")
  for i = 5, #e do local b = rawget(_G, e[i]); if type(b) == "table" and b.Click and b:IsShown() and (b:GetParent() == bar or not bar) then return b, e[i] end end
end
-- the ones this game has now, in their order
function M.List() local o = {}; for _, e in ipairs(ALL) do local b, g = real(e); if b then o[#o + 1] = { id = e[1], pic = e[2], name = e[3], key = e[4], btn = b, global = g } end end return o end
function M.Get(id) for _, x in ipairs(M.List()) do if x.id == id then return x end end end
function M.KeyOf(x) local k = x.key and GetBindingKey(x.key); return k and (GetBindingText and GetBindingText(k) or k) or nil end
local function lit(t) return type(t) == "table" and t.IsShown and t:IsShown() and true or false end
function M.Open(x) return lit(x.btn.PushedBackground) end
function M.Off(x) return x.btn.IsEnabled ~= nil and not x.btn:IsEnabled() end
function M.Calls(x) return lit(x.btn.FlashBorder) end          -- (it pulses: something new is in there)
function M.Free() local n = 0; for b = 0, 4 do local f, kind = C_Container.GetContainerNumFreeSlots(b); if P(kind, 0) == 0 then n = n + (P(f, 0)) end end return n end          -- (quivers and such are not counted)

-- ---------------------------------------------------------------- one button. It has a picture of its own (v) that may move and fade in a fight; the button itself may not
local paints = setmetatable({}, { __mode = "k" })
local function light(b)          -- (on the picture itself: that lies above the button, so the game's own way of lighting up would be under it)
  local v = b.v; local h, l = v:CreateTexture(nil, "ARTWORK", nil, -1), v:CreateTexture(nil, "OVERLAY"); h:SetAllPoints(); l:SetAllPoints(); U.Shape(h, "r"); U.Shape(l, "e"); U.Wear(h, "accent", 0.16, "tint"); U.Wear(l, "accent", 1, "tint"); b.light = { h, l }
  local function on(x) h:SetShown(x); l:SetShown(x) end
  on(false); b:HookScript("OnEnter", function() on(true) end); b:HookScript("OnLeave", function() on(false) end); b:HookScript("OnHide", function() on(false) end)
end
local function tip(b)
  if not b.tipName then return end
  GameTooltip:SetOwner(b, "ANCHOR_TOP"); local k = b.x and M.KeyOf(b.x); GameTooltip:SetText(b.tipName .. (k and "  |cffffd200" .. k .. "|r" or ""), U.Hex(U.c.text))
  if b.x and M.Off(b.x) then GameTooltip:AddLine("Not available now.", 0.65, 0.65, 0.65) end if b.tipMore then GameTooltip:AddLine(b.tipMore(), 1, 1, 1, true) end GameTooltip:Show()
end
-- plain: for a picture in the settings, no click
-- more: another protected template beside it
function M.New(parent, name, plain, more)
  local b = CreateFrame("Button", name, parent, not plain and "SecureActionButtonTemplate" .. (more and ", " .. more or "") or nil)
  local v = CreateFrame("Frame", nil, b); v:SetAllPoints(); v:EnableMouse(false); b.v = v
  v.bg = U.Round(v, "bg", 0.92); v.bg:SetAllPoints(); v.edge = U.Round(v, "line", 1, "BORDER", "edge"); v.edge:SetAllPoints()
  v.pic = v:CreateTexture(nil, "ARTWORK"); v.pic:SetPoint("CENTER"); v.n = U.WorldText(v, 11, "text", true); v.n:SetPoint("BOTTOMRIGHT", -2, 1); v.dot = U.Pic(v, "dot", 7, "gold", "OVERLAY"); v.dot:SetPoint("TOPRIGHT", 1, 1); v.dot:Hide()
  A:Part(v, "pic", "Sign", v.pic); A:Part(v, "n", "Number", v.n, { text = true })          -- (b.kind: what you changed on them in the editor)
  if not plain then b:RegisterForClicks("AnyUp"); b:HookScript("PostClick", function(_, btn) if b.gameMenu and btn ~= "RightButton" then M.GameMenu() end end); b:SetAttribute("useOnKeyDown", false); b:HookScript("OnEnter", tip); b:HookScript("OnLeave", function() GameTooltip:Hide() end) end          -- (hooked: another template may need these for itself)
  light(b); paints[b] = true
  return b
end
-- the game's own menu button only works with the mouse on itself, so that one we open ourselves
local MENU = "MainMenuMicroButton"
function M.GameMenu() local f = rawget(_G, "GameMenuFrame"); if InCombatLockdown() then A:Print("not during a fight. Esc opens it.") elseif f then GameTooltip:Hide(); f:SetShown(not f:IsShown()) end end
-- (never in a fight)
function M.Press(b, global) b.gameMenu = global == MENU; if b.gameMenu then global = nil end b:SetAttribute("type", global and "click" or nil); b:SetAttribute("clickbutton", global and rawget(_G, global) or nil) end
function M.Set(b, x) b.x = x; b.tipName = not b.label and x.name or nil; M.Sign(b.v.pic, x.pic); if b.SetAttribute and b.RegisterForClicks and b:GetAttribute("useOnKeyDown") == false then M.Press(b, x.global) end M.Paint(b) end
function M.Size(b, w, h, share) b:SetSize(w, h); local s = math.min(w, h) * (share or 0.6); b.v.pic:SetSize(s, s); b.v.n:SetFont(U.BOLD, math.max(8, math.floor(math.min(w, h) * 0.34)), "OUTLINE") end
M.colour = "cfc4b8"
local function paintOne(b)
  local v, x = b.v, b.x
  if b.bag then
    if b.bag == 0 then M.Sign(v.pic, "bag"); U.Wear(v.pic, "gold", 1, "tint"); v.n:SetText(b.noCount and "" or tostring(M.Free())); U.Wear(v.n, M.Free() <= 3 and "bad" or "text")
    elseif b.bag == "key" then M.Sign(v.pic, "key"); U.Wear(v.pic, b.colour or M.colour, 1, "tint"); v.n:SetText("")
    else
      local t = P(GetInventoryItemTexture("player", C_Container.ContainerIDToInventoryID(b.bag))); v.n:SetText("")
      if t then v.pic:SetTexture(t); v.pic:SetTexCoord(0.08, 0.92, 0.08, 0.92); U.Wear(v.pic, "ffffff", 1, "tint") else M.Sign(v.pic, "bag"); U.Wear(v.pic, "soft", 0.5, "tint") end
    end
    return
  end
  if not x then return end
  local open, off = M.Open(x), M.Off(x)
  if not b.bare then U.Wear(v.bg, open and "chosen" or "bg", open and 1 or 0.92); U.Wear(v.edge, open and "accent" or "line") end
  U.Wear(v.pic, open and "gold" or off and "soft" or b.colour or M.colour, off and 0.45 or 1, "tint"); v.dot:SetShown(M.Calls(x)); v.n:SetText("")
  if b.label then U.Wear(b.label, open and "gold" or off and "soft" or "text") end
end
function M.Paint(b) paintOne(b); if b.kind then A:Fit(b.v, b.kind) end end
-- bag: 0 the backpack with all free places, 1 to 4 a bag, "key" the key ring
local NAMES = { [0] = "Bags", key = "Key ring" }
function M.Bag(parent, name, bag, plain)
  local b = M.New(parent, name, plain); b.bag = bag; b.tipName = NAMES[bag] or "Bag " .. bag
  if bag == 0 then b.tipMore = function() return M.Free() .. " places free" end end
  if plain then M.Paint(b) return b end
  b.global = bag == 0 and "MainMenuBarBackpackButton" or bag == "key" and "KeyRingButton" or "CharacterBag" .. bag - 1 .. "Slot"
  if type(bag) == "number" then
    b:RegisterForDrag("LeftButton")
    local function drop() if InCombatLockdown() then return end if bag == 0 then A.Try(PutItemInBackpack) else A.Try(PutItemInBag, C_Container.ContainerIDToInventoryID(bag)) end end
    b:SetScript("OnReceiveDrag", drop); if bag > 0 then b:SetScript("OnDragStart", function() if not InCombatLockdown() then A.Try(PickupBagFromSlot, C_Container.ContainerIDToInventoryID(bag)) end end) end
  end
  M.Paint(b)
  return b
end
local due
local function repaint() if due then return end due = true; C_Timer.After(0.05, function() due = nil; for b in pairs(paints) do if b:IsVisible() then A.Try(M.Paint, b) end end end) end
M.Repaint = repaint
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "UPDATE_BINDINGS" }) do A:On(e, repaint) end
if type(rawget(_G, "UpdateMicroButtons")) == "function" then hooksecurefunc("UpdateMicroButtons", function() if A.sv and A:Live() then repaint() end end) end

-- ---------------------------------------------------------------- a sheet with all of them (or those that aren't somewhere else): opened by a click, shut by the next one or by a fight
local sheet
function M.Sheet(owner, skip)
  if InCombatLockdown() then A:Print("not during a fight. Their keys work.") return false end
  if sheet and sheet:IsShown() then sheet:Hide(); if sheet.owner == owner then return false end end
  if not sheet then
    sheet = U.Panel(UIParent, "bg", "accent", 0.97); sheet:SetFrameStrata("DIALOG"); sheet:EnableMouse(true); sheet:SetClampedToScreen(true); sheet:Hide(); sheet.b = {}; _G[ADDON .. "MenuSheet"] = sheet; table.insert(UISpecialFrames, ADDON .. "MenuSheet")          -- (Esc shuts it)
    sheet.catch = CreateFrame("Button", nil, sheet); sheet.catch:SetFrameStrata("HIGH"); sheet.catch:SetAllPoints(UIParent); sheet.catch:RegisterForClicks("AnyUp"); sheet.catch:SetScript("OnClick", function() if not InCombatLockdown() then sheet:Hide() end end)
    A:Always("PLAYER_REGEN_DISABLED", function() if sheet:IsShown() then sheet:Hide() end end)          -- (still allowed at this very moment)
  end
  sheet.owner = owner
  local n = 0
  for _, x in ipairs(M.List()) do if not (skip and skip[x.id]) then
    n = n + 1
    local b = sheet.b[n]
    if not b then
      b = M.New(sheet); sheet.b[n] = b; b.bare = true; b.v.bg:Hide(); b.v.edge:Hide(); b.colour = "accent"
      b.v.pic:ClearAllPoints(); b.v.pic:SetPoint("LEFT", 8, 0); b.label = U.Text(b.v, 13); b.label:SetPoint("LEFT", 34, 0); b.keyText = U.Text(b.v, 11, "button"); b.keyText:SetPoint("RIGHT", -8, 0); b.tipName = nil
      b:HookScript("PostClick", function() if not InCombatLockdown() then sheet:Hide() end end)
    end
    M.Size(b, 166, 26); b.v.pic:SetSize(16, 16); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 6 + (n - 1) % 2 * 170, -6 - math.floor((n - 1) / 2) * 27); b.label:SetText(x.name); b.keyText:SetText(M.KeyOf(x) or ""); b:Show(); M.Set(b, x)
  end end
  for i = n + 1, #sheet.b do sheet.b[i]:Hide() end
  if n == 0 then return nil end
  sheet:SetSize(n > 1 and 348 or 178, math.ceil(n / 2) * 27 + 11); sheet:ClearAllPoints()
  -- (placed by numbers, never hung on the owner: what a protected frame hangs on is locked in a fight too)
  local s = (owner:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1); local x, y = owner:GetCenter(); x, y = (P(x) or 0) * s, (P(y) or 0) * s
  local half = sheet:GetWidth() / 2 + 6; x = A.Clamp(x, half, math.max(half, UIParent:GetWidth() - half))
  local h = (P(owner:GetHeight(), 0) or 0) * s / 2 + 8
  if y > UIParent:GetHeight() / 2 then sheet:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, y - h) else sheet:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y + h) end
  sheet:Show(); return true
end
function M.view() return sheet end

-- ---------------------------------------------------------------- the game's own row. Away while anybody of us shows it another way; the last one to let go puts it back
local FRAMES = { menu = "MicroMenuContainer", bags = "BagsBar" }
function M.Quiet(which, on)
  hub.away = hub.away or { menu = {}, bags = {} }; hub.away[which][A.cfg.slug] = on and true or nil
  A:Safe("away" .. which, function()
    local f = rawget(_G, FRAMES[which]); if type(f) ~= "table" or not f.SetParent then return end
    hub.attic = hub.attic or CreateFrame("Frame", nil, UIParent); hub.attic:Hide()          -- (a child of the screen: the game hangs its bars on this row, so its size must stay the same)
   ; hub.atticHome = hub.atticHome or {}
    local want, home = next(hub.away[which]) ~= nil, hub.atticHome[which]
    if want and f:GetParent() ~= hub.attic then hub.atticHome[which] = { f:GetParent() or UIParent, f:GetFrameLevel(), f:GetFrameStrata() }; f:SetParent(hub.attic)
    elseif not want and f:GetParent() == hub.attic then home = home or { UIParent }; f:SetParent(home[1]); if home[2] then f:SetFrameStrata(home[3]); f:SetFrameLevel(home[2]) end end
  end)
end
function M.Away(which, on) M.Quiet(which, on); if hub.onMenu then C_Timer.After(0, hub.onMenu) end end          -- (CollectiveUI keeps the choice for all of them)
-- CollectiveUI is there and on: then it decides, and our own switches stay away
function M.Ruled() local c = hub.addons.thecollective; return c ~= nil and (c.db == nil or c.db.on) and true or false end
