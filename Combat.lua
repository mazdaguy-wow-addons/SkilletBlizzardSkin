-- Keeps Skillet's window and the game's profession window from getting in each other's way. This is
-- separate from the skin, so /sbskin doesn't turn it off.
--
-- Combat: Skillet's window holds secure buttons (its extra spell buttons), so once combat has begun
-- the game blocks hiding it. Skillet still tries, so its window stays open with its session in a
-- half-closed state.
--   * Combat starts: Skillet closes the way its own X button does. PLAYER_REGEN_DISABLED is the last
--     moment the game allows it: combat's restrictions begin after this event.
--   * A profession opened in combat: Skillet can't show itself or hide Blizzard's window, so
--     Blizzard's stays. Skillet takes over when combat ends.
--
-- Opening the Professions pane (its keybind or its button on the menu bar): with a profession open
-- it shows Blizzard's window on top of Skillet's, which Skillet doesn't notice. This watches for that
-- window, however it was asked for, and closes the profession instead, as it does without Skillet.

local openedInCombat = false
local openedAt = -10 -- when the game last opened a profession
local hooked = false

-- Blizzard's window also shows for a moment whenever a profession opens, until Skillet hides it
local OPENING_SECONDS = 0.5

-- Skillet's own "Toggle Blizzard UI" button sets BlizzardUIshowing right after showing it, so this
-- looks a frame later at the soonest. Shown while a profession is opening: it looks once that time
-- is over, when Skillet has hidden the flash, so what is still there was asked for by the player.
local function skilletOwnsProfession()
  local frame = Skillet.tradeSkillFrame
  return frame and frame:IsVisible() and Skillet.tradeSkillOpen and not Skillet.BlizzardUIshowing
    and not InCombatLockdown()
end

-- The game shows Blizzard's window and an addon can't stop that, but this runs before it is drawn:
-- it is invisible until it is clear whether it should be there, so it never appears over Skillet.
local function professionsShown()
  local veiled = skilletOwnsProfession()
  if veiled then ProfessionsFrame:SetAlpha(0) end
  C_Timer.After(math.max(0, openedAt + OPENING_SECONDS - GetTime()), function()
    if ProfessionsFrame:IsShown() and skilletOwnsProfession() then
      Skillet:SkilletFrameForceClose()
      HideUIPanel(ProfessionsFrame)
    end
    -- a frame later: it is gone by then if it was closed. Always put back, whatever happened.
    if veiled then C_Timer.After(0, function() ProfessionsFrame:SetAlpha(1) end) end
  end)
end

-- Blizzard's window loads on demand, possibly after the event that opens the first profession
local function hookProfessions()
  if hooked or not ProfessionsFrame then return end
  hooked = true
  ProfessionsFrame:HookScript("OnShow", professionsShown)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:RegisterEvent("TRADE_SKILL_CLOSE")
events:RegisterEvent("ADDON_LOADED")
hookProfessions()
events:SetScript("OnEvent", function(_, event)
  if not Skillet then return end
  if event == "ADDON_LOADED" then
    hookProfessions()
  elseif event == "PLAYER_REGEN_DISABLED" then
    local frame = Skillet.tradeSkillFrame
    if Skillet.tradeSkillOpen or (frame and frame:IsVisible()) then
      Skillet:SkilletFrameForceClose()
    end
  elseif event == "TRADE_SKILL_SHOW" then
    openedInCombat = InCombatLockdown()
    openedAt = GetTime()
    hookProfessions()
  elseif event == "TRADE_SKILL_CLOSE" then
    openedInCombat = false
  elseif event == "PLAYER_REGEN_ENABLED" and openedInCombat then
    openedInCombat = false
    if ProfessionsFrame and ProfessionsFrame:IsShown() then
      -- what Skillet does when a profession opens, now that it is allowed to
      Skillet:TRADE_SKILL_SHOW()
      if Skillet.tradeSkillOpen then Skillet:SkilletShowWindow("CHANGED") end
    else
      -- closed during combat: Skillet had removed what ends the session when that window closes
      C_TradeSkillUI.CloseTradeSkill()
    end
  end
end)
