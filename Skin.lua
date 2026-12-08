-- Skillet Blizzard Skin: re-dresses Skillet's windows with the pieces Blizzard's own profession
-- window (ProfessionsFrame) is built from on this client:
--   * PortraitFrameTemplate: metal border, round portrait (the profession icon), title bar, rock
--     background with "Profession-Background-Template2" over it,
--   * the recipe list on "Professions-background-summarylist" in an inset, gold selection bar,
--   * the recipe details on the profession's art card, in an inset,
--   * the profession skill bar frame.
-- Skillet itself is not modified: everything is applied after Skillet builds its windows, so a
-- Skillet update keeps the skin. Every atlas is checked first; a missing one keeps the plain
-- Blizzard inset look instead.
local ADDON_NAME, ns = ...

local skinned = {} -- [frame] = skin data

local function hasAtlas(name)
  return name and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function setAtlasOr(texture, atlas, fallbackFile)
  if hasAtlas(atlas) then
    texture:SetAtlas(atlas)
    return true
  end
  if fallbackFile then texture:SetTexture(fallbackFile) end
  return false
end

local function tryCreate(kind, parent, template)
  local ok, frame = pcall(CreateFrame, kind, nil, parent, template)
  if ok then return frame end
  return CreateFrame(kind, nil, parent)
end

-- Skillet's own window dressing: the tooltip-style backdrop and the green gradient title bar
-- (textures in the frame's BACKGROUND layer).
local function stripWindow(frame)
  if frame.SetBackdrop then frame:SetBackdrop(nil) end
  for _, region in ipairs({ frame:GetRegions() }) do
    if region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
      region:Hide()
      region:SetAlpha(0)
    end
  end
end

-- An inset (InsetFrameTemplate: marble background and thin border) behind a Skillet panel,
-- optionally with an atlas over the marble.
local function addInset(panel, atlas)
  local data = skinned[panel]
  if not data then
    if panel.SetBackdrop then panel:SetBackdrop(nil) end
    data = { inset = tryCreate("Frame", panel, "InsetFrameTemplate") }
    data.inset:SetAllPoints()
    data.inset:SetFrameLevel(panel:GetFrameLevel())
    data.art = data.inset:CreateTexture(nil, "BACKGROUND", nil, -4)
    data.art:SetPoint("TOPLEFT", 2, -2)
    data.art:SetPoint("BOTTOMRIGHT", -2, 2)
    data.art:Hide()
    if not data.inset.NineSlice and data.inset.SetBackdrop == nil then
      Mixin(data.inset, BackdropTemplateMixin)
      data.inset:SetBackdrop({ bgFile = "Interface\\FrameGeneral\\UI-Background-Marble",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, tile = true, tileSize = 256,
        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    end
    skinned[panel] = data
  end
  -- Skillet re-applies its backdrop whenever it rebuilds the window
  if panel.SetBackdrop then panel:SetBackdrop(nil) end
  if atlas and hasAtlas(atlas) then
    data.art:SetAtlas(atlas)
    data.art:Show()
  else
    data.art:Hide()
  end
  return data
end

-- The window frame: a PortraitFrameTemplate under all of Skillet's controls.
local function addPortraitFrame(frame, withPortrait)
  local data = skinned[frame]
  if data then return data end
  data = {}
  skinned[frame] = data
  local skin = tryCreate("Frame", frame, "PortraitFrameTemplateNoCloseButton")
  skin:SetAllPoints()
  skin:SetFrameLevel(frame:GetFrameLevel())
  skin:EnableMouse(false)
  data.skin = skin
  if not skin.NineSlice then
    -- no Blizzard template on this client: a dialog border at least
    Mixin(skin, BackdropTemplateMixin)
    skin:SetBackdrop({ bgFile = "Interface\\FrameGeneral\\UI-Background-Rock",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 32, tile = true, tileSize = 256,
      insets = { left = 11, right = 11, top = 11, bottom = 11 } })
    return data
  end
  if not withPortrait then
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
      pcall(NineSliceUtil.ApplyLayoutByName, skin.NineSlice, "ButtonFrameTemplateNoPortrait")
    end
    if skin.PortraitContainer then skin.PortraitContainer:Hide() end
  end
  -- One even background for the whole window. The template's own layers (rock, the lighter
  -- "streaks" band under the title) and Blizzard's professions art (which has the crafting page's
  -- panels painted in, so it doesn't line up with Skillet's layout) made the top two-toned.
  for _, region in ipairs({ skin:GetRegions() }) do
    region:Hide()
    region:SetAlpha(0)
  end
  -- the same dark brown art as Blizzard's recipe list, else the stone texture
  local bg = skin:CreateTexture(nil, "BACKGROUND", nil, -6)
  if hasAtlas("Professions-background-summarylist") then
    bg:SetAtlas("Professions-background-summarylist")
  else
    bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    bg:SetHorizTile(true)
    bg:SetVertTile(true)
  end
  bg:SetPoint("TOPLEFT", 2, -21)
  bg:SetPoint("BOTTOMRIGHT", -2, 2)
  data.bg = bg
  return data
end
ns.addPortraitFrame = addPortraitFrame -- also dresses the welcome window (Welcome.lua)

-- Skillet's title (a GameFontNormalLarge string over the green bar) moves into the Blizzard title bar.
local function moveTitle(data, titleText)
  if not titleText or not data.skin then return end
  local container = data.skin.TitleContainer or data.skin
  titleText:SetParent(container)
  titleText:ClearAllPoints()
  titleText:SetPoint("TOP", container, "TOP", 0, data.skin.TitleContainer and -5 or -6)
  titleText:SetPoint("LEFT", container, "LEFT", data.skin.TitleContainer and 0 or 60, 0)
  titleText:SetPoint("RIGHT", container, "RIGHT", data.skin.TitleContainer and 0 or -30, 0)
  titleText:SetHeight(12)
  titleText:SetFontObject(GameFontNormal)
  titleText:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
  titleText:SetShadowOffset(1, -1)
  titleText:SetWordWrap(false)
  titleText:SetDrawLayer("OVERLAY")
end

local function placeCloseButton(frame, button)
  if not button then return end
  button:ClearAllPoints()
  button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 1, 0)
  button:SetFrameLevel(frame:GetFrameLevel() + 520)
end

local function findTitleText(frame)
  for _, child in ipairs({ frame:GetChildren() }) do
    if not child:GetName() then
      for _, region in ipairs({ child:GetRegions() }) do
        if region:IsObjectType("FontString") and region:GetFontObject() == GameFontNormalLarge then return region end
      end
    end
  end
end

---------------------------------------------------------------------------------------------------
-- The main window
---------------------------------------------------------------------------------------------------

local function professionIcon()
  local trade = Skillet and Skillet.currentTrade
  if not trade then return nil end
  if C_Spell and C_Spell.GetSpellTexture then
    local ok, icon = pcall(C_Spell.GetSpellTexture, trade)
    if ok and icon then return icon end
  end
  if GetSpellTexture then return (GetSpellTexture(trade)) end
end

-- "Profession-background-card-<Profession>", as Blizzard picks it (Enum.Profession name, then the
-- profession name), else the generic recipe background.
local professionKits
local function professionArt()
  local candidates = {}
  local name = Skillet and Skillet.currentTrade and Skillet:GetTradeName(Skillet.currentTrade)
  if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and Enum and Enum.Profession then
    professionKits = professionKits or tInvert(Enum.Profession)
    local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
    if ok and type(info) == "table" and (not name or info.professionName == name) then
      candidates[#candidates + 1] = info.profession and professionKits[info.profession]
    end
  end
  if name then
    candidates[#candidates + 1] = name
    candidates[#candidates + 1] = (name:gsub("%s", ""))
  end
  for _, kit in ipairs(candidates) do
    for _, format in ipairs({ "Profession-background-card-%s", "Professions-Recipe-Background-%s" }) do
      local atlas = format:format(kit)
      if hasAtlas(atlas) then return atlas end
    end
  end
  return "Professions-Recipe-Background"
end

local function skinRankBar()
  local bar = SkilletRankFrame
  if not bar or skinned[bar] then return end
  if not (hasAtlas("Professions-skillbar-frame") and hasAtlas("Professions-skillbar-bg")) then return end
  local holder = CreateFrame("Frame", nil, SkilletFrame)
  holder:SetAllPoints(bar)
  holder:SetFrameLevel(bar:GetFrameLevel() + 12) -- above Skillet's coloured difficulty bars
  local border = holder:CreateTexture(nil, "OVERLAY")
  border:SetAtlas("Professions-skillbar-frame")
  border:SetPoint("TOPLEFT", bar, "TOPLEFT", -5, 4)
  border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 5, -8)
  local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
  bg:SetAtlas("Professions-skillbar-bg")
  bg:SetPoint("TOPLEFT", bar, "TOPLEFT", -5, 4)
  bg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 5, -3)
  if SkilletRankFrameBorder then SkilletRankFrameBorder:SetAlpha(0) end
  if SkilletRankFrameBackground then SkilletRankFrameBackground:SetAlpha(0) end
  -- the rank text stays readable above the border
  local rankText = SkilletRankFrameSkillRank
  if rankText then
    rankText:SetParent(holder)
    rankText:SetDrawLayer("OVERLAY", 7)
    if Number12FontOutline then rankText:SetFontObject(Number12FontOutline) end
  end
  skinned[bar] = { holder = holder }
end

local function skinSelection()
  local frame = SkilletHighlightFrame
  if not frame or skinned[frame] or not hasAtlas("Professions_Recipe_Active") then return end
  local bar = frame:CreateTexture(nil, "OVERLAY")
  bar:SetAtlas("Professions_Recipe_Active")
  bar:SetPoint("TOPLEFT", -2, 1)
  bar:SetPoint("BOTTOMRIGHT", 2, -1)
  -- Skillet tints its own highlight by difficulty on every refresh; it stays invisible instead
  if SkilletHighlight then SkilletHighlight:SetAlpha(0) end
  skinned[frame] = { bar = bar }
end

local function updateMain()
  local data = skinned[SkilletFrame]
  if not data then return end
  local skin = data.skin
  if skin and skin.PortraitContainer and skin.PortraitContainer.portrait then
    local icon = professionIcon()
    skin.PortraitContainer.portrait:SetTexture(icon or 134400)
  end
  if SkilletReagentParent then addInset(SkilletReagentParent, professionArt()) end
  if SkilletSkillListParent then addInset(SkilletSkillListParent, "Professions-background-summarylist") end
  -- Blizzard titles name the profession; the character only when it isn't the one logged in
  local title = SkilletTitleText
  if title and Skillet and Skillet.currentTrade then
    local trade = Skillet:GetTradeName(Skillet.currentTrade) or ""
    local me = Skillet.unitName and Skillet:unitName("player")
    if Skillet.currentPlayer and me and Skillet.currentPlayer ~= me then
      trade = trade .. " - " .. Skillet.currentPlayer
    end
    title:SetText(trade)
  end
end

local function skinMain()
  local frame = SkilletFrame
  if not frame then return end
  stripWindow(frame)
  local data = addPortraitFrame(frame, true)
  if not data.done then
    data.done = true
    moveTitle(data, SkilletTitleText)
    placeCloseButton(frame, SkilletFrameCloseButton)
    if SkilletShowOptionsButton then SkilletShowOptionsButton:SetFrameLevel(frame:GetFrameLevel() + 520) end
    -- the portrait takes the top-left corner: the grouping/sorting/filter column moves right of it
    if SkilletRecipeGroupDropdown then
      SkilletRecipeGroupDropdown:ClearAllPoints()
      SkilletRecipeGroupDropdown:SetPoint("TOPLEFT", frame, "TOPLEFT", 105, -30)
    end
    if SkilletPluginButton then
      SkilletPluginButton:ClearAllPoints()
      SkilletPluginButton:SetPoint("BOTTOMRIGHT", SkilletRankFrame or frame, "TOPRIGHT", 5, 10)
    end
    skinRankBar()
    skinSelection()
  end
  for _, panel in ipairs({ SkilletQueueParentBase, SkilletQueueManagementParent, SkilletRecipeNotesFrame }) do
    if panel then addInset(panel) end
  end
  updateMain()
end

---------------------------------------------------------------------------------------------------
-- The other windows (queue, shopping list, ignore list, ...): same frame, no portrait
---------------------------------------------------------------------------------------------------

local function isTooltipBackdrop(frame)
  local b = frame.GetBackdrop and frame:GetBackdrop()
  return b and b.edgeFile and tostring(b.edgeFile):find("UI%-Tooltip%-Border") ~= nil
end

local function skinWindow(frame)
  if not frame then return end
  local fresh = not skinned[frame]
  stripWindow(frame)
  local data = addPortraitFrame(frame, false)
  if fresh then
    local name = frame:GetName()
    moveTitle(data, findTitleText(frame))
    placeCloseButton(frame, name and _G[name .. "CloseButton"])
  end
  for _, child in ipairs({ frame:GetChildren() }) do
    if child ~= data.skin and (skinned[child] or isTooltipBackdrop(child)) then addInset(child) end
  end
end

local WINDOWS = {
  CreateStandaloneQueueFrame = "SkilletStandaloneQueue",
  DisplayShoppingList = "SkilletShoppingList",
  DisplayIgnoreList = "SkilletIgnoreList",
  DisplayFinishingList = "SkilletFinishingList",
  DisplayModifiedList = "SkilletModifiedList",
  DisplayOptionalList = "SkilletOptionalList",
  DisplayRequiredList = "SkilletRequiredList",
  DisplaySalvageList = "SkilletSalvageList",
}

---------------------------------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------------------------------

local function safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok and not skinned.errorShown then
    skinned.errorShown = true
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Skillet Blizzard Skin|r: " .. tostring(err))
  end
end

-- Skillet's recipe tooltip (SkilletTradeskillTooltip) has no parent, so it doesn't inherit the UI
-- scale; Skillet then sets its scale to the "uiscale" CVar, which only matches the UI when "Use UI
-- Scale" is on. With it off (automatic scale), the tooltip came out at screen-pixel size: twice as
-- big on a 1440p screen. Its scale is set to the UI's actual scale (times Skillet's tooltip scale).
local function fixTooltipScale(tip)
  if not tip or skinned[tip] then return end
  skinned[tip] = true
  local busy = false
  local function rescale(self)
    if busy then return end
    busy = true
    local extra = Skillet and Skillet.db and Skillet.db.profile and Skillet.db.profile.ttscale or 1
    self:SetScale(UIParent:GetEffectiveScale() * extra)
    busy = false
  end
  hooksecurefunc(tip, "SetScale", rescale)
  tip:HookScript("OnShow", rescale)
end

local function install()
  if not (Skillet and SkilletFrame) then return false end
  fixTooltipScale(SkilletTradeskillTooltip)
  hooksecurefunc(Skillet, "CreateTradeSkillWindow", function() safe(skinMain) end)
  if Skillet.UpdateTradeSkillWindow then
    hooksecurefunc(Skillet, "UpdateTradeSkillWindow", function() safe(updateMain) end)
  end
  for method, name in pairs(WINDOWS) do
    if type(Skillet[method]) == "function" then
      hooksecurefunc(Skillet, method, function() safe(skinWindow, _G[name]) end)
    end
  end
  -- windows Skillet built before this addon loaded
  safe(skinMain)
  for _, name in pairs(WINDOWS) do
    if _G[name] and (_G[name]:IsShown() or name == "SkilletStandaloneQueue") then safe(skinWindow, _G[name]) end
  end
  return true
end

SLASH_SKILLETBLIZZARDSKIN1 = "/sbskin"
SlashCmdList.SKILLETBLIZZARDSKIN = function()
  SkilletBlizzardSkinDB.enabled = not SkilletBlizzardSkinDB.enabled
  DEFAULT_CHAT_FRAME:AddMessage(("|cff33ff99Skillet Blizzard Skin|r: %s after a /reload."):format(
    SkilletBlizzardSkinDB.enabled and "|cff00ff00on|r" or "|cffff0000off|r"))
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
  if name ~= ADDON_NAME then return end
  self:UnregisterEvent("ADDON_LOADED")
  SkilletBlizzardSkinDB = SkilletBlizzardSkinDB or { enabled = true }
  SkilletBlizzardSkinDB.diagLog, SkilletBlizzardSkinDB.diagSession = nil, nil -- left by a diagnostic build
  if SkilletBlizzardSkinDB.enabled then install() end
end)
