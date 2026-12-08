-- A welcome window for Skillet, in place of Blizzard's Professions pane. With no profession open,
-- the game's Professions keybind and menu button show ProfessionsFrame on its overview. Skillet
-- only takes over once a profession is open, so this lists them, Skillet's way. Its "Toggle Blizzard
-- UI" button still shows Blizzard's pane, as Skillet's own button does for a profession.
--
-- Opening a profession is a spell cast, which only a click on a secure button may do for an addon.
-- So the rows are secure buttons, and the window can't be shown or hidden in combat: it closes when
-- combat starts (the last moment the game allows it), and in combat Blizzard's pane is left alone.
local _, ns = ...

local WIDTH, ROW_HEIGHT, MARGIN = 500, 46, 18
local ICON = "Interface\\Icons\\Trade_BlackSmithing"
local SPELL_SIZE, SPELL_GAP = 36, 4

-- What Skillet casts for these (Skillet:ChangeTradeSkill): the spell that opens the profession's
-- window, not the gathering skill itself
local OPENS_WITH = {
  [2575] = 2656,     -- Mining: Smelting
  [2366] = 1278062,  -- Herbalism: Gardening
  [7620] = 1278067,  -- Fishing: Bait and Tackle
  [8613] = 1278068,  -- Skinning: Tanning
}
local SECONDARY = { [2550] = true, [3273] = true, [7620] = true } -- Cooking, First Aid, Fishing
-- A profession's own spell comes first; these are the ones it comes with. The spellbook adds any others.
local ALSO_KNOWN = {
  [2575] = { 2656, 2580 },    -- Mining: Smelting, Find Minerals
  [2366] = { 1278062, 2383 }, -- Herbalism: Gardening, Find Herbs
  [7620] = { 1278067 },       -- Fishing: Bait and Tackle
  [8613] = { 1278068 },       -- Skinning: Tanning
  [7411] = { 13262 },         -- Enchanting: Disenchant
}

local window
local rows = {}
local sessionOpen = false   -- the game has a profession open
local allowBlizzard = false -- our button is showing Blizzard's pane: leave it

---------------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------------

-- Each profession's spell per training tier, from its first spell: Journeyman, Expert, Artisan.
-- Training replaces the spell. Only what the character knows counts, so one that doesn't exist on a
-- client does no harm.
local HIGHER_RANKS = {
  [2259] = { 3101, 3464, 11611 },   -- Alchemy
  [2018] = { 3100, 3538, 9785 },    -- Blacksmithing
  [7411] = { 7412, 7413, 13920 },   -- Enchanting
  [4036] = { 4037, 4038, 12656 },   -- Engineering
  [2108] = { 3104, 3811, 10662 },   -- Leatherworking
  [3908] = { 3909, 3910, 12180 },   -- Tailoring
  [2550] = { 3102, 3413, 18260 },   -- Cooking
  [3273] = { 3274, 7924, 10846 },   -- First Aid
  [2575] = { 2576, 3564, 10248 },   -- Mining
  [2366] = { 2368, 3570, 11993 },   -- Herbalism
  [7620] = { 7731, 7732, 18248 },   -- Fishing
  [8613] = { 8617, 8618, 10768 },   -- Skinning
}

-- The spell as this character knows it, or nil when it doesn't: its highest rank known, or the spell
-- itself. Else asked by name (which only answers for known spells), for ranks this list doesn't
-- have; that can answer with a rank that has another icon, so it comes last.
local function knownSpell(id)
  local name = C_Spell.GetSpellName(id)
  if not name then return nil end
  local higher = IsPlayerSpell and HIGHER_RANKS[id]
  for i = higher and #higher or 0, 1, -1 do
    if IsPlayerSpell(higher[i]) then
      return { id = higher[i], name = name, icon = C_Spell.GetSpellTexture(id) or 134400 }
    end
  end
  if IsPlayerSpell and IsPlayerSpell(id) then
    return { id = id, name = name, icon = C_Spell.GetSpellTexture(id) or 134400 }
  end
  if not C_Spell.GetSpellName(name) then return nil end
  local info = C_Spell.GetSpellInfo(name)
  return { id = info and info.spellID or id, name = name, icon = info and info.iconID or C_Spell.GetSpellTexture(id) or 134400 }
end

-- What the spellbook lists under a profession, when this client tells
local function spellbookSpells(professionName)
  local ids = {}
  pcall(function()
    local list = { GetProfessions() }
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for k = 1, 6 do
      local name, _, _, _, count, offset
      if list[k] then name, _, _, _, count, offset = GetProfessionInfo(list[k]) end
      if name == professionName then
        for i = 1, count or 0 do
          local item = C_SpellBook.GetSpellBookItemInfo(offset + i, bank)
          if item and item.spellID then ids[#ids + 1] = item.spellID end
        end
      end
    end
  end)
  return ids
end

-- Every spell of a profession, for its buttons: its own spell first, each one once. link: the
-- profession's link as Skillet saved it, which holds the rank the game itself says is known.
local function spellsOf(id, professionName, link)
  local spells, seen = {}, {}
  local function add(spell)
    local known = knownSpell(spell)
    if known and not seen[known.name] then
      seen[known.name] = true
      spells[#spells + 1] = known
    end
  end
  local current = type(link) == "string" and tonumber(link:match("trade:[^:]+:(%d+):"))
  -- Skillet only saves the link when the profession is opened, so after training the next rank it
  -- names the old one, which is no longer known: then the rank is asked for by name instead
  local currentName = current and IsPlayerSpell and IsPlayerSpell(current) and C_Spell.GetSpellName(current)
  if currentName then
    seen[currentName] = true
    spells[1] = { id = current, name = currentName, icon = C_Spell.GetSpellTexture(current) or 134400 }
  else
    add(id)
  end
  -- The current rank is what is cast and dragged, but its icon comes from the profession's first
  -- spell: on this client some ranks carry another one (Leatherworking's 1240950: a Black Diamond).
  if spells[1] and spells[1].name == C_Spell.GetSpellName(id) then
    spells[1].icon = C_Spell.GetSpellTexture(id) or spells[1].icon
  end
  for _, spell in ipairs(ALSO_KNOWN[id] or {}) do add(spell) end
  for _, spell in ipairs(spellbookSpells(professionName)) do add(spell) end
  return spells
end

-- Where the spellbook has a spell, for picking it up the way Blizzard's window does
local function spellbookSlot(id, name)
  local slot
  pcall(function()
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local function check(i)
      local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
      if item and (item.spellID == id or item.name == name) then slot = i end
      return slot
    end
    if GetProfessions then
      local list = { GetProfessions() }
      for k = 1, 6 do
        if list[k] then
          local _, _, _, _, count, offset = GetProfessionInfo(list[k])
          for i = 1, count or 0 do if check(offset + i) then return end end
        end
      end
    end
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
      for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
        if check(i) then return end
      end
    end
  end)
  return slot
end

-- As Blizzard's window does: the spellbook's entry, so the action bar gets the same thing. By its
-- spell when the spellbook doesn't have it.
local function pickUp(id, name)
  local slot = spellbookSlot(id, name)
  if slot and C_SpellBook.PickupSpellBookItem then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    pcall(C_SpellBook.PickupSpellBookItem, slot, bank)
  end
  if GetCursorInfo() then return end
  if C_Spell.PickupSpell then C_Spell.PickupSpell(id) else PickupSpell(id) end
end

-- With the game's "cast on key press" on (the default), these buttons only cast on a press. Casting
-- Tanning on a press opens the profession, which closes this window before a drag can start. So it
-- is off only while the mouse is over one of them, and they cast when the mouse is let go.
local KEY_DOWN = "ActionButtonUseKeyDown"
local heldKeyDown
local function castOnRelease(on)
  if on then
    if heldKeyDown == nil and not InCombatLockdown() then
      heldKeyDown = GetCVar(KEY_DOWN)
      SetCVar(KEY_DOWN, "0")
    end
  elseif heldKeyDown ~= nil then
    SetCVar(KEY_DOWN, heldKeyDown)
    heldKeyDown = nil
  end
end

-- One button per spell: dragging puts it on an action bar, a click casts it as in Blizzard's window.
local function createSpellButton(row)
  local button = CreateFrame("Button", nil, row, "SecureActionButtonTemplate")
  button:SetSize(SPELL_SIZE, SPELL_SIZE)
  button:SetFrameLevel(row:GetFrameLevel() + 2)
  button:RegisterForClicks("AnyUp")
  button:RegisterForDrag("LeftButton")
  button:SetAttribute("type", "spell")
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints()
  local hover = button:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  hover:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
  hover:SetBlendMode("ADD")
  button:SetScript("OnDragStart", function(self)
    if InCombatLockdown() then return end
    pickUp(self.spellID, self.spellName)
  end)
  button:SetScript("OnEnter", function(self)
    castOnRelease(true)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetSpellByID(self.spellID)
    GameTooltip:AddLine("Drag to your action bar.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function()
    castOnRelease(false)
    GameTooltip:Hide()
  end)
  -- the window can close under the mouse (a profession opened, combat): no OnLeave then
  button:SetScript("OnHide", function() castOnRelease(false) end)
  return button
end

local function createRow(parent)
  local row = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
  row:SetSize(WIDTH - MARGIN * 2, ROW_HEIGHT - 4)
  row:RegisterForClicks("AnyUp", "AnyDown")
  row:SetAttribute("type", "spell")
  row.spellButtons = {}

  local hover = row:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  hover:SetColorTexture(1, 0.82, 0, 0.12)

  row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  row.label:SetWidth(120)
  row.label:SetJustifyH("LEFT")

  row.bar = CreateFrame("StatusBar", nil, row)
  row.bar:SetPoint("LEFT", row.label, "RIGHT", 8, 0)
  row.bar:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.bar:SetHeight(18)
  row.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  row.bar:SetStatusBarColor(0.1, 0.55, 0.25)
  local back = row.bar:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 0.6)
  row.value = row.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.value:SetPoint("CENTER")

  row:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.label:GetText())
    GameTooltip:AddLine("Click to open it in Skillet.", 1, 1, 1)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function toggleBlizzard()
  if ProfessionsFrame:IsShown() then
    HideUIPanel(ProfessionsFrame)
  else
    allowBlizzard = true
    ShowUIPanel(ProfessionsFrame)
    C_Timer.After(0, function() allowBlizzard = false end)
  end
end

local function createWindow()
  window = CreateFrame("Frame", "SkilletWelcomeFrame", UIParent)
  window:SetSize(WIDTH, 300)
  window:SetToplevel(true)
  window:SetClampedToScreen(true)
  window:SetMovable(true)
  window:EnableMouse(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", window.StopMovingOrSizing)
  window:Hide()
  tinsert(UISpecialFrames, "SkilletWelcomeFrame") -- Escape closes it

  local look = ns.addPortraitFrame(window, true)
  local portrait = look.skin and look.skin.PortraitContainer and look.skin.PortraitContainer.portrait
  if portrait then portrait:SetTexture(ICON) end

  -- above the window's art
  local content = CreateFrame("Frame", nil, window)
  content:SetAllPoints()
  content:SetFrameLevel(window:GetFrameLevel() + 5)
  window.content = content

  local title = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -5)
  title:SetText("Skillet")

  local close = CreateFrame("Button", nil, content, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 1, 0)
  close:SetScript("OnClick", function() window:Hide() end)

  window.heading = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  window.heading:SetPoint("TOP", 0, -44)
  window.heading:SetText("Welcome to Skillet")
  window.hint = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  window.hint:SetPoint("TOP", window.heading, "BOTTOM", 0, -6)

  window.primaryHeading = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  window.secondaryHeading = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  window.primaryHeading:SetText("Professions")
  window.secondaryHeading:SetText("Secondary Skills")

  window.toggle = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  window.toggle:SetSize(150, 22)
  window.toggle:SetPoint("BOTTOM", 0, 14)
  window.toggle:SetText("Toggle Blizzard UI")
  window.toggle:SetScript("OnClick", toggleBlizzard)
end

-- Each profession's skill level as the game has it now, by name: { rank, maxRank }
local function liveRanks()
  local ranks = {}
  pcall(function()
    if GetProfessions and GetProfessionInfo then
      for _, index in pairs({ GetProfessions() }) do
        local name, _, rank, maxRank = GetProfessionInfo(index)
        if name and rank then ranks[name] = { rank = rank, maxRank = maxRank or 0 } end
      end
    end
  end)
  -- the character pane's skill lines, for any the above didn't give (only the expanded ones)
  pcall(function()
    for i = 1, GetNumSkillLines() do
      local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
      if name and not isHeader and rank and not ranks[name] then ranks[name] = { rank = rank, maxRank = maxRank or 0 } end
    end
  end)
  return ranks
end

-- The character's professions as Skillet knows them, in Skillet's order: primary, secondary
local function professions()
  local player = Skillet:unitName("player")
  local before = Skillet.db.realm.tradeSkills and Skillet.db.realm.tradeSkills[player]
  Skillet:ScanPlayerTradeSkills(player)
  local known = Skillet.db.realm.tradeSkills and Skillet.db.realm.tradeSkills[player] or {}
  -- Since Skillet 5.66 the scan starts its list over, at rank 0 and without the links it saved when
  -- each profession was opened: put those back
  if before and before ~= known then
    for id, data in pairs(known) do
      local old = before[id]
      if old and (data.rank or 0) == 0 and (data.maxRank or 0) == 0 then
        data.rank, data.maxRank, data.link = old.rank, old.maxRank, data.link or old.link
      end
    end
  end
  local live = liveRanks()
  local primary, secondary, seen = {}, {}, {}
  for _, id in ipairs(Skillet.tradeSkillList or {}) do
    if id == 2656 then id = 2575 end -- Skillet keeps Smelting's ranks under Mining
    local data = known[id]
    if data and not seen[id] then
      seen[id] = true
      local list = SECONDARY[id] and secondary or primary
      local now = live[C_Spell.GetSpellName(id) or ""] or live[data.name or ""]
      list[#list + 1] = { id = id, name = data.name,
        rank = now and now.rank or data.rank or 0, maxRank = now and now.maxRank or data.maxRank or 0,
        spells = spellsOf(id, data.name, data.link) }
    end
  end
  return primary, secondary
end

local function placeSpellButtons(row, spells, labelX)
  for i, spell in ipairs(spells) do
    local button = row.spellButtons[i]
    if not button then
      button = createSpellButton(row)
      row.spellButtons[i] = button
    end
    button.spellID, button.spellName = spell.id, spell.name
    button:SetAttribute("spell", spell.id)
    button.icon:SetTexture(spell.icon)
    button:ClearAllPoints()
    button:SetPoint("LEFT", row, "LEFT", 4 + (i - 1) * (SPELL_SIZE + SPELL_GAP), 0)
    button:Show()
  end
  for i = #spells + 1, #row.spellButtons do row.spellButtons[i]:Hide() end
  row.label:ClearAllPoints()
  row.label:SetPoint("LEFT", row, "LEFT", labelX, 0)
end

local function placeSection(heading, list, y, used, labelX)
  heading:SetShown(#list > 0)
  if #list == 0 then return y, used end
  heading:ClearAllPoints()
  heading:SetPoint("TOPLEFT", MARGIN + 4, y)
  y = y - 20
  for _, p in ipairs(list) do
    used = used + 1
    local row = rows[used]
    if not row then
      row = createRow(window.content)
      rows[used] = row
    end
    -- the rank known, as on its icon: the profession's first spell (First Aid 3273) is gone once a
    -- higher rank is learned (3274 for a Journeyman), and casting it does nothing
    local opens = OPENS_WITH[p.id]
    local opensKnown = opens and knownSpell(opens)
    local spell = (opensKnown and opensKnown.id) or opens or (p.spells[1] and p.spells[1].id) or p.id
    row:SetAttribute("spell", spell)
    placeSpellButtons(row, p.spells, labelX)
    row.label:SetText(p.name)
    row.bar:SetMinMaxValues(0, math.max(p.maxRank, 1))
    row.bar:SetValue(p.rank)
    row.value:SetText(("%d / %d"):format(p.rank, p.maxRank))
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", MARGIN, y)
    row:Show()
    y = y - ROW_HEIGHT
  end
  return y - 8, used
end

local function refresh()
  local primary, secondary = professions()
  -- the names line up, after the row with the most buttons
  local most = 1
  for _, list in ipairs({ primary, secondary }) do
    for _, p in ipairs(list) do most = math.max(most, #p.spells) end
  end
  local labelX = 4 + most * (SPELL_SIZE + SPELL_GAP) + 6
  local y, used = -86, 0
  y, used = placeSection(window.primaryHeading, primary, y, used, labelX)
  y, used = placeSection(window.secondaryHeading, secondary, y, used, labelX)
  for i = used + 1, #rows do rows[i]:Hide() end
  window.hint:SetText(used > 0 and "Choose a profession to get started." or "You haven't learned any professions yet.")
  window:SetHeight(-y + 44)
end

local function openWindow()
  if not window then createWindow() end
  refresh()
  -- where Skillet's own window opens
  local left, top = SkilletFrame and SkilletFrame:GetLeft(), SkilletFrame and SkilletFrame:GetTop()
  window:ClearAllPoints()
  if left and top then
    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  else
    window:SetPoint("CENTER")
  end
  window:Show()
end

---------------------------------------------------------------------------------------------------
-- In place of Blizzard's pane
---------------------------------------------------------------------------------------------------

local function professionOpen() return sessionOpen or Skillet.tradeSkillOpen end

-- The game shows Blizzard's window and an addon can't stop that, but this runs before it is drawn.
-- It also shows when a profession opens, and whether one has is only certain a frame later.
local function professionsShown()
  if allowBlizzard then
    allowBlizzard = false
    return
  end
  if professionOpen() or InCombatLockdown() then return end
  ProfessionsFrame:SetAlpha(0)
  C_Timer.After(0, function()
    if not professionOpen() and not InCombatLockdown() then
      HideUIPanel(ProfessionsFrame)
      -- the keybind and the button toggle it
      if window and window:IsShown() then window:Hide() else openWindow() end
    end
    -- a frame later: it is gone by then. Always put back, whatever happened.
    C_Timer.After(0, function() ProfessionsFrame:SetAlpha(1) end)
  end)
end

local hooked = false
local function hookProfessions()
  if hooked or not ProfessionsFrame then return end
  hooked = true
  ProfessionsFrame:HookScript("OnShow", professionsShown)
end

---------------------------------------------------------------------------------------------------
-- Skillet's top row: a button back to the welcome window comes first, and no Basic Campfire
---------------------------------------------------------------------------------------------------

-- In WoW Forever Basic Campfire is a crafted recipe, not a spell for this row. Taken out of Skillet's
-- list right after Skillet builds it, so the row leaves no gap for it.
local BASIC_CAMPFIRE = 818
local function dropCampfire()
  local list = Skillet.AdditionalButtonsList
  if not (Skillet.isForever and list) then return end
  for i = #list, 1, -1 do
    if list[i][1] == BASIC_CAMPFIRE then table.remove(list, i) end
  end
end
if type(Skillet.CreateAdditionalButtonsList) == "function" then
  hooksecurefunc(Skillet, "CreateAdditionalButtonsList", dropCampfire)
end
dropCampfire()

local function backToWelcome()
  if InCombatLockdown() then return end
  Skillet:SkilletFrameForceClose()
  if ProfessionsFrame and ProfessionsFrame:IsShown() then HideUIPanel(ProfessionsFrame) end
  openWindow()
end

-- Skillet builds its row when its window first updates, and places its buttons from the left of
-- SkilletRankFrame (y 3 above it). Ours takes that spot.
local WELCOME_SIZE, WELCOME_GAP = 25, 10 -- the space Skillet leaves before its own Toggle Blizzard UI
local function addWelcomeButton()
  if _G.SkilletWelcomeButton then return end
  local button = CreateFrame("Button", "SkilletWelcomeButton", SkilletFrame)
  button:SetSize(WELCOME_SIZE, WELCOME_SIZE)
  button:SetPoint("BOTTOMLEFT", SkilletRankFrame, "TOPLEFT", 0, 3)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture(ICON)
  local hover = button:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  hover:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
  hover:SetBlendMode("ADD")
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    GameTooltip:SetText("Welcome Screen")
    GameTooltip:AddLine("Close this profession and return to the welcome screen.", 1, 1, 1)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  button:SetScript("OnClick", function()
    GameTooltip:Hide()
    backToWelcome()
  end)
end

-- Skillet places its buttons again on every update: each one moves over after that. A button it
-- didn't place this time still has the place given here, and stays.
local movedTo = {}
local function makeRoom(player)
  local row = player and _G["SkilletFrameTradeButtons-" .. player]
  if not row then return end
  for _, button in ipairs({ row:GetChildren() }) do
    local point, relativeTo, relativePoint, x, y = button:GetPoint(1)
    if relativeTo == SkilletRankFrame and x ~= movedTo[button] then
      movedTo[button] = x + WELCOME_SIZE + WELCOME_GAP
      button:SetPoint(point, relativeTo, relativePoint, movedTo[button], y)
    end
  end
end

hooksecurefunc(Skillet, "UpdateTradeButtons", function(_, player)
  -- its secure buttons can't be moved in combat, and Skillet closes when combat starts
  if not SkilletBlizzardUI or InCombatLockdown() then return end
  addWelcomeButton()
  makeRoom(player)
end)

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:RegisterEvent("TRADE_SKILL_CLOSE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LOGOUT")
hookProfessions()
events:SetScript("OnEvent", function(_, event)
  if event == "ADDON_LOADED" then
    hookProfessions()
  elseif event == "PLAYER_LOGOUT" then
    castOnRelease(false) -- the setting is saved: never leave it changed (also a /reload)
  elseif event == "TRADE_SKILL_CLOSE" then
    sessionOpen = false
  else
    if event == "TRADE_SKILL_SHOW" then
      sessionOpen = true
      hookProfessions()
    end
    if window and window:IsShown() then window:Hide() end
  end
end)
