-- Items you use: eating the mage's Conjured Mana Orange shows eating_orange instead of eating.
-- See Core.lua for how the files work together.
--
-- Its food buff (spell 24707 "Food", "Restores 3% of your health and mana per second.") is
-- the same as that of Nutritious Rations and the Hallow's End candy (OctoWoW item cache), so
-- the buff cannot tell them apart: the item used just before it can. Items
-- are used from a bag (UseContainerItem; bag addons and macros call it too) or from an
-- action button (UseAction: the item's name is the first line of the button's tooltip).

local F = FURAS

local ORANGE = "Conjured Mana Orange"
local WAIT = 1 -- seconds from using the orange to its food buff

local orangeUsed        -- GetTime() when the orange was last used
local fromOrange = false -- the food buff on now came from the orange
local wasEating = false

local function Used(name)
    if name == ORANGE then orangeUsed = GetTime() end
end

-- Runs after Core.lua's aura scan, so F.auras is up to date (Core.lua's handler asks for
-- the new check).
F.On("PLAYER_AURAS_CHANGED", function()
    local eating = F.auras.eating and true or false
    if eating and not wasEating then
        fromOrange = orangeUsed ~= nil and GetTime() - orangeUsed <= WAIT
        orangeUsed = nil -- one orange, one food buff
    elseif not eating then
        fromOrange = false
    end
    wasEating = eating
end)

F.Test("eating_orange", "Eating", function() return F.auras.eating and fromOrange end)

F.On("ADDON_LOADED", function()
    if arg1 ~= "FURAS" then return end
    if UseContainerItem then
        UseContainerItem = F.Wrap("UseContainerItem", UseContainerItem, function(bag, slot)
            local link = GetContainerItemLink(bag, slot)
            local _, _, name = string.find(link or "", "%[(.+)%]")
            Used(name)
        end, true)
    end
    if UseAction then
        UseAction = F.Wrap("UseAction", UseAction, function(slot)
            if not GetActionText(slot) then Used(F.FirstLine("SetAction", slot)) end
        end, true)
    end
end)
