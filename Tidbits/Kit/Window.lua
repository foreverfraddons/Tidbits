-- The settings: one page builder that fills any frame (the addon's own window, or The Collective's), and the button at the minimap.
local ADDON, A = ...
local U = A.UI
A.Page = {}
local ROW = 40

-- one line of settings. o = { kind, path, label, ... , adv = true, show = function, hint = "" }
local function control(row, o, w)
  local kind, path = o[1], o[2]
  local function get() return A:Get(path) end
  local function set(v) A:Set(path, v) end
  local c
  if kind == "toggle" then c = U.Check(row, get, set)
  elseif kind == "slider" then c = U.Slider(row, 250, o[4], o[5], o[6], get, set, o[7])
  elseif kind == "choice" then c = U.Choice(row, 210, o[4], get, set)
  elseif kind == "colour" then c = U.Swatch(row, get, set)
  elseif kind == "button" then c = U.Button(row, o[4] or "Do it", o.w or 130, o[2])
  elseif kind == "edit" then c = U.Edit(row, 210, o[4], function(v) o[2](v) end) end
  c:SetPoint("RIGHT", row, "RIGHT", -14, 0)
  return c
end
local function buildRow(page, o)
  local kind = o[1]
  local row = CreateFrame("Frame", nil, page.child)
  row.o = o
  if kind == "head" then
    row:SetHeight(34)
    local t = U.Text(row, 14, "accent", true); t:SetPoint("BOTTOMLEFT", 14, 6); t:SetText(o[2])
    local l = U.Flat(row, "line", 1); l:SetPoint("BOTTOMLEFT", 14, 0); l:SetPoint("BOTTOMRIGHT", -14, 0); l:SetHeight(1)
  elseif kind == "text" then
    local t = U.Text(row, 13, "soft")
    t:SetPoint("TOPLEFT", 14, -8); t:SetPoint("RIGHT", -14, 0); t:SetWordWrap(true); t:SetText(type(o[2]) == "function" and o[2]() or o[2])
    row.words = t
    row:SetHeight(36)
  elseif kind == "custom" then
    row:SetHeight(o[2])
    row.c = A.Try(o[3], row)
  else
    row:SetHeight(o.hint and ROW + 8 or ROW)
    local t = U.Text(row, 13, "text"); t:SetText(o[3])
    t:SetPoint("LEFT", 14, o.hint and 8 or 0)
    if o.hint then
      local h = U.Text(row, 11, "soft"); h:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2); h:SetPoint("RIGHT", row, "RIGHT", -285, 0); h:SetWordWrap(false); h:SetText(o.hint)
      row.hint = h
      row:EnableMouse(true); U.Hint(row, o[3], o.hint)
    end
    row.c = control(row, o)
  end
  return row
end
local function layout(page, simple)
  local y = 0
  for _, row in ipairs(page.rows) do
    local o = row.o
    local ok = (simple ~= true or not o.adv) and (not o.show or A.Try(o.show))
    row:SetShown(ok and true or false)
    if ok then
      if row.words then
        if type(o[2]) == "function" then row.words:SetText(A.Try(o[2]) or "") end
        row.words:SetWidth(math.max((page.child:GetWidth() or 400) - 28, 100))
        row:SetHeight((row.words:GetStringHeight() or 16) + 16)
      end
      if o[1] == "custom" and row.c and row.c.Height then row:SetHeight(row.c:Height()) end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, -y); row:SetPoint("RIGHT", 0, 0)
      y = y + row:GetHeight()
      if row.c and row.c.Read then A.Try(row.c.Read, row.c) end
    end
  end
  page.child:SetHeight(math.max(y + 12, 1))
  page.Draw()
end

-- the pages every addon has: its looks, and its profiles
local function looksPage()
  local rows = { { "text", function()
    local l = A:Look(A.db.look)
    return "Looks are starting points. Pick one, then change what you like: your changes make it your own layout, which you can keep under a name. Now: " ..
      (l and l.name or A.sv.layouts[A.db.look] and A.db.look or "your own changes") .. "."
  end } }
  if #A.cfg.looks > 0 then
    rows[#rows + 1] = { "custom", 96, function(row)
      local cards, n = {}, #A.cfg.looks
      for i, l in ipairs(A.cfg.looks) do
        local b = U.Button(row, "", 10, function() A:UseLook(l.id) end, 34)
        b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", 12, -10); b.text:SetText(l.name); U.Wear(b.text, "gold")
        b.about = U.Text(b, 11, "soft"); b.about:SetPoint("TOPLEFT", 12, -31); b.about:SetPoint("BOTTOMRIGHT", -10, 6); b.about:SetJustifyV("TOP"); b.about:SetText(l.about or "")
        cards[i] = b
      end
      local r = {}
      function r:Read()
        local w = math.max(row:GetWidth() or 0, 300) - 28
        local per = math.min(n, w > 640 and 4 or 3)
        local cw = (w - (per - 1) * 8) / per
        for i, b in ipairs(cards) do
          b:SetSize(cw, 78); b:ClearAllPoints()
          b:SetPoint("TOPLEFT", 14 + ((i - 1) % per) * (cw + 8), -8 - math.floor((i - 1) / per) * 86)
          b:Mark(A.db.look == A.cfg.looks[i].id)
        end
        r.h = math.ceil(n / per) * 86 + 12
      end
      function r:Height() r:Read(); return r.h end
      return r
    end }
  end
  rows[#rows + 1] = { "slider", "round", "Roundness of every corner", 0, 12, 1, function(v) return v == 0 and "Square" or tostring(v) end, hint = "In every look: bars, icons, boxes and buttons.", show = function() return A.hub.round == nil end }
  rows[#rows + 1] = { "text", "The roundness is set for all addons at once, in CollectiveUI.", show = function() return A.hub.round ~= nil end }
  rows[#rows + 1] = { "head", "Your own layouts" }
  rows[#rows + 1] = { "edit", function(v) if A:KeepLayout(v) then A:Print("kept as " .. v .. ".") else A:Print("that name can't be used.") end end, "Keep how it is now as", "A name, then Enter" }
  rows[#rows + 1] = { "custom", 40, function(row)
    local r = { list = {} }
    function r:Read()
      local names = {}
      for n in pairs(A.sv.layouts) do names[#names + 1] = n end
      table.sort(names)
      for i, n in ipairs(names) do
        local x = r.list[i]
        if not x then
          x = CreateFrame("Frame", nil, row); x:SetHeight(32)
          x.name = U.NameText(x, 13); x.name:SetPoint("LEFT", 14, 0)
          x.drop = U.Button(x, "Delete", 80, function() A:DropLayout(x.id) end); x.drop:SetPoint("RIGHT", -14, 0)
          x.use = U.Button(x, "Use", 80, function() A:UseLook(x.id) end); x.use:SetPoint("RIGHT", x.drop, "LEFT", -6, 0)
          r.list[i] = x
        end
        x.id = n
        x.name:SetText(n); x.use:Mark(A.db.look == n)
        x:ClearAllPoints(); x:SetPoint("TOPLEFT", 0, -(i - 1) * 34); x:SetPoint("RIGHT"); x:Show()
      end
      for i = #names + 1, #r.list do r.list[i]:Hide() end
      if not r.none then r.none = U.Text(row, 13, "soft"); r.none:SetPoint("LEFT", 14, 0); r.none:SetText("None yet.") end
      r.none:SetShown(#names == 0)
      r.h = math.max(#names * 34, 34)
    end
    function r:Height() r:Read(); return r.h end
    return r
  end }
  if #A.pieceOrder > 0 then
    rows[#rows + 1] = { "head", "Place on the screen" }
    rows[#rows + 1] = { "button", function() A:Arrange(not A.arranging) end, "Layout Editor", "Open", hint = "Drag, snap, tie one piece to another. Not during a fight." }
    rows[#rows + 1] = { "button", function() wipe(A.db.pos); wipe(A.db.ties); A:PlaceAll(); A:FitBoxes() end, "Put every piece back where it started", "Put back" }
  end
  return rows
end
local function profilesPage()
  return {
    { "text", function() return "A profile holds every setting of " .. A.cfg.name .. ". This character uses: " .. A:Profile() .. "." end },
    { "custom", ROW, function(row)
      local t = U.Text(row, 13); t:SetPoint("LEFT", 14, 0); t:SetText("Profile for this character")
      local c = U.Choice(row, 210, function() local o = {}; for _, n in ipairs(A:Profiles()) do o[#o + 1] = { n, n } end if #o == 0 then o[1] = { "Default", "Default" } end return o end,
        function() return A:Profile() end, function(v) A:UseProfile(v) end)
      c:SetPoint("RIGHT", -14, 0)
      return c
    end },
    { "edit", function(v) v = v:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 32); if v ~= "" then A:UseProfile(v, A:Profile()) end end, "New profile, starting as a copy of this one", "A name, then Enter" },
    { "button", function() A:ResetProfile() end, "Put every setting of this profile back", "Reset" },
    { "button", function() if not A:DropProfile(A:Profile()) then A:Print("the Default profile stays.") end end, "Delete this profile", "Delete" },
    { "head", "Share" },
    { "custom", 78, function(row)
      local e = U.Edit(row, 100, "Paste a code here, or press Make my code")
      e:ClearAllPoints(); e:SetPoint("TOPLEFT", 14, -8); e:SetPoint("RIGHT", -14, 0)
      e.box:SetMaxLetters(0)
      local make = U.Button(row, "Make my code", 130, function() e.box:SetText(A:Share()); e.box:SetFocus(); e.box:HighlightText(); A:Print("press Ctrl+C to copy the code.") end)
      make:SetPoint("TOPLEFT", e, "BOTTOMLEFT", 0, -8)
      local take = U.Button(row, "Use this code", 130, function()
        local ok, why = A:Import(e.box:GetText())
        A:Print(ok and ("the code is now your profile \"" .. why .. "\". Your old one is still there.") or why)
        if ok then e.box:SetText("") end
      end)
      take:SetPoint("LEFT", make, "RIGHT", 8, 0)
    end },
  }
end

-- fills parent (at least 620 x 400). Built once per parent; Page.Build may be called again for another parent.
-- o (optional): { pages = {...}, bare = true } shows other pages than the addon's own, without its switch, looks and profiles
function A.Page.Build(parent, o)
  if parent.collectivePage then return parent.collectivePage end
  local cfg = o or A.cfg
  local P = { pages = {}, tabs = {} }
  parent.collectivePage = P
  local top = CreateFrame("Frame", nil, parent)
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(38)
  P.top = top
  local sw = U.Check(top, function() return A.db.on end, function(v) A:Set("on", v) end)
  sw:SetPoint("TOPRIGHT", -14, -9)
  U.Hint(sw, "Use " .. A.cfg.name, "Switched off, nothing of it runs.")
  P.sw = sw; sw:SetShown(not cfg.bare)
  local adv = U.Button(top, "Advanced", 86, function() A.sv.global.adv = not A.sv.global.adv; P:Read() end, 24)
  adv:SetPoint("RIGHT", sw, "LEFT", -10, 0); adv:SetShown(not cfg.bare)
  U.Hint(adv, "Fine controls", "Shows or hides the fine controls on every page.")
  local list = {}
  for i, pg in ipairs(cfg.pages or {}) do
    if i == 1 and not cfg.bare then          -- (says so when another addon does this job)
      pg = { name = pg.name, noPreview = pg.noPreview, unpack(pg) }
      table.insert(pg, 1, { "toggle", "anyway", "Use " .. cfg.name .. " all the same", show = function() return A:Rival() ~= nil end })
      table.insert(pg, 1, { "text", function() local r = A:Rival(); return A.held and "|cfff0c060Resting: " .. r .. " does this job now.|r Switch it off there, or use both." or "|cfff0c060Both " .. tostring(r) .. " and " .. cfg.name .. " are at work.|r Switch one of them off if you see things twice." end, show = function() return A:Rival() ~= nil end })
    end
    list[#list + 1] = { pg.name, pg, pg.noPreview }
  end
  if not cfg.bare then list[#list + 1] = { "Looks", looksPage() }; list[#list + 1] = { "Profiles", profilesPage() } end

  local show
  if cfg.preview then
    show = U.Panel(parent, "foot", "line")
    show:SetPoint("TOPLEFT", 12, -42); show:SetPoint("RIGHT", -12, 0); show:SetHeight(cfg.previewHeight or 150)
    show:SetClipsChildren(true)
    local ground = show:CreateTexture(nil, "BACKGROUND", nil, 1)
    ground:SetTexture(U.M .. "ground"); ground:SetPoint("TOPLEFT", 1, -1); ground:SetPoint("BOTTOMRIGHT", -1, 1)
    P.preview = show
    P.redraw = A.Try(cfg.preview, show)
  end
  P.single = cfg.bare and #list == 1
  local under = P.single and 0 or show and (42 + (cfg.previewHeight or 150) + 6) or 42
  for i, l in ipairs(list) do
    local b = U.Button(top, l[1], 10, function() P:Open(i) end, 24); b:SetShown(not P.single)
    P.tabs[i] = b
  end
  -- the names of the pages: on one line when they fit next to the switch, closer together when that is enough, or on two lines
  P.dy = 0
  local function place(i) local s = P.pages[i]; if s then s:SetPoint("TOPLEFT", 0, -(list[i][3] and 42 or under) - P.dy) end end
  local function tabs()
    local w = top:GetWidth() or 0
    if P.single or w < 100 then return end
    local room, sum, pad, gap = w - 12 - (cfg.bare and 12 or 172), 0, 22, 5
    for _, b in ipairs(P.tabs) do sum = sum + (b.text:GetStringWidth() or 40) end
    local n = #P.tabs
    if sum + n * 22 + (n - 1) * 5 > room then pad, gap = 12, 3 end
    local x, line = 12, 0
    for _, b in ipairs(P.tabs) do
      local bw = math.max((b.text:GetStringWidth() or 40) + pad, pad == 22 and 54 or 40)
      if line == 0 and x + bw > room + 12 then x, line = 12, 1 end
      b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -7 - line * 28); x = x + bw + gap
    end
    local dy = line * 28
    if dy ~= P.dy then P.dy = dy; top:SetHeight(38 + dy); if show then show:SetPoint("TOPLEFT", 12, -42 - dy) end for i in pairs(P.pages) do place(i) end end
  end
  top:SetScript("OnSizeChanged", function() tabs() end)
  function P:Open(i)
    U.CloseMenu()
    P.now = i
    for n, b in ipairs(P.tabs) do b:Mark(n == i) end
    for n, pg in pairs(P.pages) do pg:SetShown(n == i) end
    if show then show:SetShown(not list[i][3]) end          -- (the editor has the whole place to itself)
    if not P.pages[i] then
      local s = U.Scroll(parent)
      s.P = P; s:SetPoint("BOTTOMRIGHT", 0, 8)
      s.rows = {}
      P.pages[i] = s; place(i)
      s.child:SetWidth(math.max((parent:GetWidth() or 640) - 12, 100))
      for n, o in ipairs(list[i][2]) do s.rows[n] = buildRow(s, o) end
      s.sized = function() if P.now == i then layout(s, not A.sv.global.adv) end end
    end
    P:Read()
  end
  function P:Read()
    tabs(); adv:Mark(A.sv.global.adv)
    sw:Read()
    local s = P.pages[P.now]
    if s then layout(s, not A.sv.global.adv) end
    if P.redraw then A.Try(P.redraw) end
  end
  function P:OpenNamed(name) for i, l in ipairs(list) do if l[1] == name then P:Open(i) end end end
  local function later() if parent:IsVisible() then P:Read() end end
  A:Listen("REFRESHED", later)
  A:Listen("SWITCHED", later)
  parent:HookScript("OnShow", later)
  P:Open(1)
  return P
end

function A:ToggleWindow(page)
  local f = A.window
  if not f then
    f = U.Panel(UIParent, "bg", "line")
    A.window = f
    f:SetSize(A.cfg.wide and math.max(800, math.min(A.cfg.wide - 230, UIParent:GetWidth() - 20)) or 800, A.cfg.wide and 620 or 560); f:SetPoint("CENTER"); f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:EnableMouse(true)
    f:SetMovable(true); f:SetClampedToScreen(true)
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(38)
    head.bg = U.Round(head, "head"); head.bg:SetAllPoints()
    head:EnableMouse(true); head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local pic = head:CreateTexture(nil, "ARTWORK"); pic:SetTexture(A.MEDIA .. "icon"); pic:SetSize(24, 24); pic:SetPoint("LEFT", 10, 0)
    local t = U.Text(head, 17, "accent", true); t:SetPoint("LEFT", pic, "RIGHT", 8, 0); t:SetText(A.cfg.name)
    local v = U.Text(head, 11, "soft"); v:SetPoint("LEFT", t, "RIGHT", 8, -2); v:SetText(A.cfg.version or "")
    local x = U.Button(head, "", 26, function() f:Hide() end); x:SetPoint("RIGHT", -6, 0)
    local cross = U.Pic(x, "cross", 12, "button"); cross:SetPoint("CENTER")
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", 1, -42); body:SetPoint("BOTTOMRIGHT", -1, 1)
    f.body = body
    f:SetScript("OnHide", U.CloseMenu)
    _G[ADDON .. "Window"] = f
    if UISpecialFrames then table.insert(UISpecialFrames, ADDON .. "Window") end      -- (Esc closes it)
    f:Hide()
  end
  if f:IsShown() and not page then f:Hide(); return end
  f:Show()
  local P = A.Page.Build(f.body)
  if page then P:OpenNamed(page) end
end

-- ---------------------------------------------------------------- the button at the minimap (stays away when The Collective shows this addon)
function A:MinimapButton()
  local g = A.sv.global
  if A.hub.collective or g.noButton or not Minimap then if A.mini then A.mini:Hide() end return end
  local b = A.mini
  if not b then
    b = CreateFrame("Button", nil, Minimap)
    A.mini = b
    b:SetSize(28, 28); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
    local back = U.Pic(b, "dot", 28, "bg", "BACKGROUND"); back:SetPoint("CENTER")
    local pic = b:CreateTexture(nil, "ARTWORK"); pic:SetTexture(A.MEDIA .. "icon"); pic:SetSize(20, 20); pic:SetPoint("CENTER")
    local ring = U.Pic(b, "ring", 30, "accent", "OVERLAY"); ring:SetPoint("CENTER")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
    local function at()
      local a = math.rad(tonumber(g.angle) or 215)
      local r = (Minimap:GetWidth() or 140) / 2 + 8
      b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
    end
    b.At = at
    b:SetScript("OnDragStart", function() b:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      g.angle = math.deg(math.atan2(cy / s - my, cx / s - mx)); at()
    end) end)
    b:SetScript("OnDragStop", function() b:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(_, btn) if btn == "RightButton" then A:Set("on", not A.db.on); A:Print(A.db.on and "on." or "off.") else A:ToggleWindow() end end)
    U.Hint(b, A.cfg.name, "Click: settings. Right-click: on or off. Drag to move this button.")
  end
  b.At()
  b:Show()
end
