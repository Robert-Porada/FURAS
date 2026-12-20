-- Detection of professions: gathering, setting up camp, bandaging and fishing (by the spell
-- being cast), profession windows, skill ups, fishing results and gardening. See Core.lua for how the
-- files work together. Spell and window names are those of the English client, as in
-- Spell.dbc and the client's trade skill window (OctoWoW).

local F = FURAS
local OneTime, Test, On = F.OneTime, F.Test, F.On

-- Spells cast while gathering or setting up camp, by state.
local CAST_STATES = {
    ["Herb Gathering"] = "herbalism",
    ["Mining"] = "mining",            -- also OctoWoW's gemstone deposits
    ["Cut Wood"] = "woodcutting",     -- Survival (OctoWoW)
    ["Skinning"] = "skinning",
    -- Campfires (Cooking, Survival), and the Survival tent, fishing boat and planter (OctoWoW)
    -- (Bright Campfire is only the trainer spell that teaches a campfire, with no cast)
    ["Basic Campfire"] = "camp", ["Simple Campfire Kit"] = "camp",
    ["Cooking Fire"] = "camp", ["Traveler's Tent"] = "camp", ["Fishing Boat"] = "camp",
    ["Simple Wooden Planter"] = "camp",
}
-- Channelled spells. SPELLCAST_CHANNEL_START names the spell only for a few (Fishing and
-- Cannibalize do; most say "Channeling" - checked in the client's WoW.exe).
local CHANNEL_STATES = { ["Fishing"] = "fishing" }
-- Bandaging yourself puts this buff on you while you channel (Spell.dbc: "Healing 66 damage
-- every 1 seconds."). Its icon is also used by other buffs (Divine Favor, Self Protection),
-- so it is read every time.
local BANDAGE_BUFF, BANDAGE_ICON = "First Aid", "\\Spell_Holy_Heal$"
-- Profession windows (GetTradeSkillLine, or GetCraftName for Enchanting), by state. Smelting
-- opens the Mining window; Survival (OctoWoW) is the whittling window. Other craft windows
-- (Beast Training, a rogue's poisons) are not professions here.
local WINDOW_STATES = {
    ["Alchemy"] = "alchemy", ["Blacksmithing"] = "blacksmithing", ["Mining"] = "smelting",
    ["Engineering"] = "engineering", ["Tailoring"] = "sewing", ["Leatherworking"] = "sewing",
    ["Enchanting"] = "enchanting", ["Jewelcrafting"] = "jewelcrafting", ["Cooking"] = "cooking",
    ["First Aid"] = "first_aid", ["Survival"] = "whittling",
}

-- "Your skill in %s has increased to %d." with the skill's name captured. The same message comes
-- for weapon skills and Defense, so only these skills count: every skill of the Professions and
-- Secondary Skills categories of the client's SkillLine.dbc that has a rank to raise (not riding,
-- racials or languages). Survival is OctoWoW's (woodcutting, whittling, gardening), and so is
-- Jewelcrafting.
local SKILL_UP = F.FormatToPattern(SKILL_RANK_UP or "Your skill in %s has increased to %d.", true)
local PROFESSIONS = {
    ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true,
    ["Herbalism"] = true, ["Jewelcrafting"] = true, ["Leatherworking"] = true, ["Mining"] = true,
    ["Skinning"] = true, ["Tailoring"] = true,
    ["Cooking"] = true, ["First Aid"] = true, ["Fishing"] = true, ["Survival"] = true,
}
local RECIPE_LEARNED = F.FormatToPattern(ERR_LEARN_RECIPE_S or "You have learned how to create a new item: %s.")
local FISH_ESCAPED = ERR_FISH_ESCAPED or "Your fish got away!"
local FISH_NOT_HOOKED = ERR_FISH_NOT_HOOKED or "No fish are hooked."

local tradeWindow, craftWindow -- state of the open trade skill / craft window, or nil

-- Gardening (OctoWoW, part of Survival; octowow.st "Survival & Gardening", forum "Gardening
-- Guide"): a seed is planted in a Simple Wooden Planter, and every 9 minutes the
-- sproutling needs Un'Goro Soil or Refreshing Spring Water, until it is harvested. The planter
-- and the crops are game objects worked by clicking them: the item is used up from the bags,
-- with no spell the client knows (Spell.dbc has none) - so an item of these, one used up,
-- means gardening. Seeds: OctoWoW item cache.
local SEEDS = {
    ["Country Pumpkin Seeds"] = true, ["Mountain Berry Bush Seeds"] = true, ["Striped Melon Seeds"] = true,
    ["Magic Mushroom Spores"] = true, ["Wild Grape Seeds"] = true, ["Wildhammer Yam Roots"] = true,
    ["Sandswept Carrot Seeds"] = true, ["Ordinary Cabbage Seeds"] = true,
}
local SOIL, WATER = "Un'Goro Soil", "Refreshing Spring Water"
-- Windows where items leave the bags for other reasons (selling, the bank, mail, trading, a
-- quest that takes Un'Goro Soil).
local ITEM_WINDOWS = { "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "QuestFrame", "GossipFrame",
                       "AuctionFrame" }
local SETTLE = 0.3     -- seconds after the last bag change before counting (moving an item fires
                       -- one event per bag: out of one, then into the other)
local DRINK_WAIT = 1   -- seconds to wait for a drink buff: drinking the water is not watering

F.BuffRule({
    icon = function(icon)
        if string.find(icon, BANDAGE_ICON) then return "shared" end
    end,
    tooltip = function(lines)
        return lines[1] == BANDAGE_BUFF and "first_aid"
    end,
})

-- Test of a profession state: its spell is being cast or channelled, or its window is open.
local function Doing(key)
    return function()
        return F.auras[key] -- only first_aid: bandaging yourself
            or F.casting and CAST_STATES[F.castName] == key
            or F.channeling and CHANNEL_STATES[F.channelName] == key
            or tradeWindow == key or craftWindow == key
    end
end

Test("herbalism",     "Herbalism",     Doing("herbalism"))
Test("mining",        "Mining",        Doing("mining"))
Test("woodcutting",   "Woodcutting",   Doing("woodcutting"))
Test("skinning",      "Skinning",      Doing("skinning"))
Test("camp",          "Camp",          Doing("camp"))
Test("first_aid",     "First aid",     Doing("first_aid"))
Test("fishing",       "Fishing",       Doing("fishing"))
Test("alchemy",       "Alchemy",       Doing("alchemy"))
Test("blacksmithing", "Blacksmithing", Doing("blacksmithing"))
Test("smelting",      "Smelting",      Doing("smelting"))
Test("engineering",   "Engineering",   Doing("engineering"))
Test("sewing",        "Sewing",        Doing("sewing"))
Test("enchanting",    "Enchanting",    Doing("enchanting"))
Test("jewelcrafting", "Jewelcrafting", Doing("jewelcrafting"))
Test("cooking",       "Cooking",       Doing("cooking"))
Test("whittling",     "Whittling",     Doing("whittling"))
Test("skill_up",      "Skill up!",     OneTime("skill_up"))
Test("fish_caught",   "Fish caught!",  OneTime("fish_caught"))
Test("fish_escaped",  "Fish got away", OneTime("fish_escaped"))

Test("gardening",     "Gardening",     OneTime("gardening"))

-- The same event comes again when another profession's window opens over the first one.
On("TRADE_SKILL_SHOW", function() tradeWindow = WINDOW_STATES[GetTradeSkillLine()] return true end)
On("TRADE_SKILL_CLOSE", function() tradeWindow = nil return true end)
On("CRAFT_SHOW", function() craftWindow = WINDOW_STATES[GetCraftName()] return true end)
On("CRAFT_CLOSE", function() craftWindow = nil return true end)
F.Window("TradeSkillFrame", function() tradeWindow = nil end)
F.Window("CraftFrame", function() craftWindow = nil end)

On("CHAT_MSG_SKILL", function()
    local _, _, skill = string.find(arg1 or "", SKILL_UP)
    if skill and PROFESSIONS[skill] then F.Trigger("skill_up") end
end)
On("CHAT_MSG_SYSTEM", function()
    if arg1 and string.find(arg1, RECIPE_LEARNED) then F.Trigger("skill_up") end
end)
On("LOOT_OPENED", function()
    if IsFishingLoot() then F.Trigger("fish_caught") end
end)
On("UI_ERROR_MESSAGE", function()
    if arg1 == FISH_ESCAPED or arg1 == FISH_NOT_HOOKED then F.Trigger("fish_escaped") end
end)

-- Gardening: the gardening items in the bags are counted a moment after they change.
local function CountGardening()
    local count = { seeds = 0, soil = 0, water = 0 }
    for bag = 0, 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            local _, _, name = string.find(GetContainerItemLink(bag, slot) or "", "%[(.+)%]")
            local kind = SEEDS[name] and "seeds" or name == SOIL and "soil" or name == WATER and "water"
            if kind then
                local _, items = GetContainerItemInfo(bag, slot)
                count[kind] = count[kind] + (items or 1)
            end
        end
    end
    return count
end

local function ItemWindowOpen()
    for i = 1, table.getn(ITEM_WINDOWS) do
        local window = getglobal(ITEM_WINDOWS[i])
        if window and window:IsVisible() then return true end
    end
    return false
end

local counted        -- the last count, or nil before the first one
local countAt        -- when to count again (bags changed), or nil
local waterUsedAt    -- when a Refreshing Spring Water was used up, until the drink buff could show
local garden = CreateFrame("Frame", "FurasGardenWatcher")
garden:Hide()
garden:SetScript("OnUpdate", function()
    local now = GetTime()
    if countAt and now >= countAt then
        countAt = nil
        local count, before = CountGardening(), counted
        counted = count
        if before and not ItemWindowOpen() then
            if count.seeds < before.seeds or count.soil < before.soil then F.Trigger("gardening") end
            if count.water < before.water then waterUsedAt = now end
        end
    end
    if waterUsedAt and now - waterUsedAt >= DRINK_WAIT then
        if not F.auras.drinking then F.Trigger("gardening") end
        waterUsedAt = nil
    end
    if not countAt and not waterUsedAt then garden:Hide() end
end)

local function BagsChanged()
    countAt = GetTime() + SETTLE
    garden:Show()
end
On("BAG_UPDATE", BagsChanged)
On("PLAYER_ENTERING_WORLD", BagsChanged)
