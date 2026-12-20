-- Detection of the basic states: death, one-time events, combat, casting, windows, chat,
-- water, food, mounts, AFK, gear. See Core.lua for how the files work together.

local F = FURAS
local HasAny, FormatToPattern, OneTime, Has = F.HasAny, F.FormatToPattern, F.OneTime, F.Has

-- Buff icons do not depend on the client language, so they are checked first.
local FOOD_ICONS = { "INV_Misc_Fork&Knife" }
local DRINK_ICONS = { "INV_Drink_" }
local MOUNT_ICONS = { "Ability_Mount_", "INV_Misc_Foot_Kodo", "Spell_Nature_Swiftness", "INV_Misc_QirajiCrystal" }
-- Buff icons shared by different effects, read from the tooltip every time: hunter aspects
-- (Cheetah, Pack, Beast, Wolf) and other buffs reuse mount icons, and OctoWoW's own mounts use
-- icons of other buffs (a riding bear and Unity of the Timbermaw, drakes and dragon buffs, a
-- gryphon and Fluidity Potion, ...; from Spell.dbc).
local SHARED_BUFF_ICONS = {
    "Ability_Mount_JungleTiger", "Ability_Mount_WhiteTiger", "Ability_Mount_PinkTiger",
    "Ability_Mount_WhiteDireWolf", "Ability_Mount_BlackDireWolf", "Spell_Nature_Swiftness",
    "Ability_Hunter_EagleEye", "Ability_Hunter_Pet_Bear", "Ability_Hunter_Pet_Boar", "Ability_Hunter_Pet_Crab",
    "Ability_Hunter_Pet_Raptor", "Ability_Hunter_Pet_Scorpid", "Ability_Rogue_DeviousPoisons", "Ability_WarStomp",
    "INV_Misc_Branch_01", "INV_Misc_Head_Dragon_", "INV_Misc_Horn_03", "INV_Misc_MonsterClaw_03",
    "INV_Misc_MonsterSpiderCarapace_01", "INV_Potion_13", "INV_ValentinesBoxOfChocolates02", "INV_ValentinesCard01",
    "INV_Waepon_Bow_ZulGrub_D_02", "Spell_Arcane_StarFire", "Spell_Magic_PolymorphChicken", "Spell_Magic_PolymorphPig",
    "Spell_Nature_Sentinal", "Spell_Shadow_SummonFelHunter", "ability_hunter_pet_stag1", "inv_misc_foxkit",
}
-- Fallback for buffs with unknown icons (English tooltip text): mounts, and food or drink
-- such as event candy. Food and drink buffs are named "Food"/"Drink" and say "Restores 61
-- health over 18 sec." or "Restores 3% of your health and mana per second."; totems and
-- blessings ("Restores 10 mana every 5 seconds.") are not food.
-- Mounts: "Increases speed by 60%."; OctoWoW's own mounts (about 150) say "Speed scales with
-- your Riding skill.", its flying gryphon "Increases flying speed by ...", the riding turtle
-- "Slow and steady..." (only mounts have these texts in Spell.dbc).
local MOUNT_TEXT = { "Increases speed", "Speed scales with your Riding skill", "Increases flying speed",
                     "Slow and steady" }
local FOOD_NAME, DRINK_NAME = "Food", "Drink"

-- Emote tokens passed to DoEmote, mapped to states.
local EMOTES = { DANCE = "dance", WAVE = "wave", HELLO = "wave" } -- and SLEEP: F.FallAsleep

local AUCTION_SOLD = FormatToPattern(ERR_AUCTION_SOLD_S or "A buyer has been found for your auction of %s.")
local ROLL_WON = FormatToPattern(LOOT_ROLL_YOU_WON or "You won: %s")
local ROLL_LOST = FormatToPattern(LOOT_ROLL_WON or "%s won: %s")
local QUEST_ACCEPTED = FormatToPattern(ERR_QUEST_ACCEPTED_S or "Quest accepted: %s")
local QUEST_DONE = FormatToPattern(ERR_QUEST_COMPLETE_S or "%s completed.")
-- The 1.12 client has no UnitIsAFK (only the ClassicAPI DLL adds it): the server's system
-- messages tell when you become AFK and when you come back.
local AFK_ON = MARKED_AFK or "You are now AFK."
local AFK_ON_MESSAGE = FormatToPattern(MARKED_AFK_MESSAGE or "You are now AFK: %s")
local AFK_OFF = CLEARED_AFK or "You are no longer AFK."
local BAGS_FULL = ERR_INV_FULL or "Inventory is full."
-- Spells that take you home (English client): the hearthstone item and the shaman's Astral Recall.
local RECALL_SPELLS = { ["Hearthstone"] = true, ["Astral Recall"] = true }
local GEAR_SLOTS = 11 -- durability alert slots: head ... ranged

-- Window events: which window opens (true) or closes (false).
local WINDOW_EVENTS = {
    AUCTION_HOUSE_SHOW = { "auction", true }, AUCTION_HOUSE_CLOSED = { "auction", false },
    BANKFRAME_OPENED = { "bank", true },      BANKFRAME_CLOSED = { "bank", false },
    MAIL_SHOW = { "mail", true },              MAIL_CLOSED = { "mail", false },
    GOSSIP_SHOW = { "gossip", true },          GOSSIP_CLOSED = { "gossip", false },
    MERCHANT_SHOW = { "merchant", true },      MERCHANT_CLOSED = { "merchant", false },
    QUEST_GREETING = { "quest", true }, QUEST_DETAIL = { "quest", true }, QUEST_PROGRESS = { "quest", true },
    QUEST_COMPLETE = { "quest", true }, QUEST_FINISHED = { "quest", false },
}

-- The game's frame of each window, in case its closing event never comes (F.Window).
local WINDOW_FRAMES = { auction = "AuctionFrame", bank = "BankFrame", mail = "MailFrame",
                        gossip = "GossipFrame", merchant = "MerchantFrame", quest = "QuestFrame" }

-- Facts about the player, kept up to date by events. Shared with the other files:
F.inCombat, F.casting, F.channeling = false, false, false
F.castName, F.channelName = nil, nil -- spell being cast / channelled (English client)
local typing, afk = false, false
local open = {}     -- window -> true while open (see WINDOW_EVENTS)
local gearBroken = false
local rolledOn = {} -- names of items you rolled need or greed on, until someone wins them
-- Breath bar while under water: value and max in seconds, scale = change per second
-- (negative while holding breath), time = when value was read, paused.
local breath

---------------------------------------------------------------------------
-- Buffs: food, drink, mounts
---------------------------------------------------------------------------

F.BuffRule({
    icon = function(icon)
        if HasAny(icon, SHARED_BUFF_ICONS) then return "shared" end
        if HasAny(icon, FOOD_ICONS) then return "eating" end
        if HasAny(icon, DRINK_ICONS) then return "drinking" end
        if HasAny(icon, MOUNT_ICONS) then return "mounted" end
    end,
    -- "mounted", "eating", "drinking" or false.
    tooltip = function(lines, count)
        local kind = false
        for line = 1, count do
            local text = lines[line]
            if text then
                if HasAny(text, MOUNT_TEXT) then return "mounted" end
                if text == FOOD_NAME then return "eating" end
                if text == DRINK_NAME then kind = "drinking" end
                if string.find(text, "^Restores ") and not string.find(text, " every ", 1, true) then
                    if string.find(text, "health", 1, true) then return "eating" end
                    if string.find(text, "mana", 1, true) then kind = "drinking" end
                end
            end
        end
        return kind
    end,
})

---------------------------------------------------------------------------
-- Tests
---------------------------------------------------------------------------

local function LowHealth()
    local max = UnitHealthMax("player")
    return max > 0 and UnitHealth("player") / max < FurasConfig.lowHealth
end

local function BreathValue()
    if breath.paused then return breath.value end
    return breath.value + breath.scale * (GetTime() - breath.time)
end

-- Part of the breath left (0 = drowning) while it runs out under water, or nil.
local function BreathLeft()
    if not breath or breath.scale >= 0 then return nil end
    return math.max(0, BreathValue()) / breath.max
end

-- Under water with at most this part of the breath left (states are checked from the lowest).
local function Underwater(most)
    return function()
        local left = BreathLeft()
        return left and left <= most
    end
end

-- A boss or a skull-level enemy in the target.
local function BossTarget()
    if not UnitExists("target") or UnitIsDead("target") or not UnitCanAttack("player", "target") then
        return false
    end
    return UnitClassification("target") == "worldboss" or UnitLevel("target") == -1
end

local function CheckGear()
    gearBroken = false
    for slot = 1, GEAR_SLOTS do
        if GetInventoryAlertStatus(slot) == 4 then gearBroken = true end -- 3 = yellow: damaged, 4 = red: broken
    end
end

local Test = F.Test
Test("ghost",          "Ghost",          function() return UnitIsGhost("player") end)
Test("dead",           "Dead",           function() return UnitIsDead("player") end)
Test("levelup",        "Level up!",      OneTime("levelup"))
Test("roll_won",       "Roll won",       OneTime("roll_won"))
Test("roll_lost",      "Roll lost",      OneTime("roll_lost"))
Test("auction_sold",   "Auction sold",   OneTime("auction_sold"))
Test("pet",            "Pet",            OneTime("pet"))
Test("dance",          "Dance",          OneTime("dance"))
Test("wave",           "Wave",           OneTime("wave"))
Test("underwater_3",   "Drowning",       Underwater(0))
Test("underwater_2",   "Out of breath",  Underwater(0.5))
Test("underwater_1",   "Underwater",     Underwater(1))
Test("mounted_combat", "Mounted combat", function() return F.inCombat and F.auras.mounted end)
Test("combat_lowhp",   "Low HP combat",  function() return F.inCombat and LowHealth() end)
Test("combat",         "Combat",         function() return F.inCombat end)
Test("boss_target",    "Boss!",          BossTarget)
Test("hearthstone",    "Hearthstone",    function() return F.casting and RECALL_SPELLS[F.castName] end)
Test("casting",        "Casting",        function() return F.casting or F.channeling end)
Test("bags_full",      "Bags full",      OneTime("bags_full"))
Test("whisper",        "Whisper",        OneTime("whisper"))
Test("typing",         "Typing",         function() return typing end)
Test("auction",        "Auction house",  function() return open.auction end)
Test("bank",           "Bank",           function() return open.bank end)
Test("mail",           "Mail",           function() return open.mail end)
Test("npc_talk",       "Talking",        function() return open.gossip or open.quest or open.merchant end)
Test("eating",         "Eating",         Has("eating"))
Test("drinking",       "Drinking",       Has("drinking"))
Test("taxi",           "Flying",         function() return UnitOnTaxi("player") end)
Test("mounted",        "Mounted",        Has("mounted"))
Test("lowhp",          "Low HP",         LowHealth)
Test("afk",            "AFK",            function() return afk end)
Test("broken_gear",    "Broken gear",    function() return gearBroken end)
Test("resting",        "Resting",        function() return IsResting() end)
Test("idle",           "Idle",           function() return true end)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local On = F.On
local function Changed() return true end -- for events that only ask for a new check

On("PLAYER_ENTERING_WORLD", function()
    F.inCombat = UnitAffectingCombat("player")
    F.casting, F.channeling = false, false -- the end of a cast may be lost in a loading screen
    F.CombatChanged()
    CheckGear()
    return true
end)
On("PLAYER_REGEN_DISABLED", function() F.inCombat = true F.CombatChanged() return true end)
On("PLAYER_REGEN_ENABLED", function() F.inCombat = false F.CombatChanged() return true end)
On("SPELLCAST_START", function() F.casting, F.castName = true, arg1 return true end) -- arg1 = spell name
On("SPELLCAST_STOP", function() F.casting = false return true end)
-- arg1 = duration in ms, arg2 = spell name (the client's casting bar shows it)
On("SPELLCAST_CHANNEL_START", function() F.channeling, F.channelName = true, arg2 return true end)
On("SPELLCAST_CHANNEL_STOP", function() F.channeling = false return true end)
local function CastEnded()
    F.casting = false
    F.channeling = false
    return true
end
On("SPELLCAST_FAILED", CastEnded)
On("SPELLCAST_INTERRUPTED", CastEnded)
On("PLAYER_DEAD", Changed)
On("PLAYER_ALIVE", Changed)
On("PLAYER_UNGHOST", Changed)
On("PLAYER_TARGET_CHANGED", Changed)
-- Health changes often in combat; only crossing the low health threshold changes a state.
local wasLow = false
On("UNIT_HEALTH", function()
    if arg1 ~= "player" or LowHealth() == wasLow then return end
    wasLow = not wasLow
    return true
end)
On("PLAYER_LEVEL_UP", function() F.Trigger("levelup") return true end)
On("CHAT_MSG_WHISPER", function() F.Trigger("whisper") return true end)

-- Chat and error messages arrive often: messages that mean nothing here return early.
On("CHAT_MSG_SYSTEM", function()
    if not arg1 then return end
    if arg1 == AFK_ON or string.find(arg1, AFK_ON_MESSAGE) then
        afk = true
        return true
    elseif arg1 == AFK_OFF then
        afk = false
        return true
    elseif string.find(arg1, AUCTION_SOLD) then
        F.Trigger("auction_sold")
    elseif string.find(arg1, QUEST_ACCEPTED) then
        F.cat.ShowMark("quest_accept")
    elseif string.find(arg1, QUEST_DONE) then
        F.cat.ShowMark("quest_done")
    end
end)

On("CHAT_MSG_LOOT", function()
    if not arg1 then return end
    local won = string.find(arg1, ROLL_WON)
    if not won and not string.find(arg1, ROLL_LOST) then return end
    local _, _, item = string.find(arg1, "%[(.+)%]")
    if won then
        F.Trigger("roll_won")
    elseif item and rolledOn[item] then
        F.Trigger("roll_lost")
    end
    if item then rolledOn[item] = nil end
end)

On("UI_ERROR_MESSAGE", function()
    if arg1 == BAGS_FULL then F.Trigger("bags_full") end
end)

On("UPDATE_INVENTORY_ALERTS", function() CheckGear() return true end)

On("MIRROR_TIMER_START", function()
    if arg1 == "BREATH" then
        -- value and max come in milliseconds; scale is per second (negative while losing breath)
        breath = { value = arg2 / 1000, max = arg3 / 1000, scale = arg4, paused = arg5 and arg5 ~= 0,
                   time = GetTime() }
    end
    return true
end)
On("MIRROR_TIMER_STOP", function()
    if arg1 == "BREATH" then breath = nil end
    return true
end)
-- arg1 = the timer ("BREATH"), arg2 = 1 when it pauses, 0 when it runs again (WoW.exe; the
-- client's own MirrorTimer.lua reads arg1 here, which is the timer's name).
On("MIRROR_TIMER_PAUSE", function()
    if arg1 == "BREATH" and breath then
        breath.value, breath.time = BreathValue(), GetTime()
        breath.paused = arg2 and arg2 ~= 0
    end
    return true
end)

for name, window in pairs(WINDOW_EVENTS) do
    local which, isOpen = window[1], window[2]
    On(name, function() open[which] = isOpen return true end)
end
for name, frameName in pairs(WINDOW_FRAMES) do
    local which = name
    F.Window(frameName, function() open[which] = false end)
end

---------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------

local function HookTyping()
    local editBox = ChatFrameEditBox
    if not editBox then return end
    local onShow, onHide = editBox:GetScript("OnShow"), editBox:GetScript("OnHide")
    editBox:SetScript("OnShow", function()
        if onShow then onShow() end
        typing = true
        F.UpdateState()
    end)
    editBox:SetScript("OnHide", function()
        if onHide then onHide() end
        typing = false
        F.UpdateState()
    end)
end

-- /dance, /wave, /hello and /sleep all go through DoEmote(token, target).
local function HookEmotes()
    if not DoEmote then return end
    DoEmote = F.Wrap("DoEmote", DoEmote, function(token)
        token = token and string.upper(token)
        if token == "SLEEP" then
            F.FallAsleep()
        elseif token and EMOTES[token] then
            F.PlayEmote(EMOTES[token])
        end
    end)
end

-- Accepting a group invite waves hello: the invite popup's Accept button calls AcceptGroup().
local function HookAcceptGroup()
    if not AcceptGroup then return end
    AcceptGroup = F.Wrap("AcceptGroup", AcceptGroup, function() F.Trigger("wave") end)
end

-- Remembers the items you roll need or greed on (rollType 1 or 2; 0 = pass), so losing
-- one of them can be told apart from rolls you were not part of. Runs before the roll,
-- while the item can still be read.
local function HookRollOnLoot()
    if not RollOnLoot then return end
    RollOnLoot = F.Wrap("RollOnLoot", RollOnLoot, function(id, rollType)
        local _, name = GetLootRollItemInfo(id)
        if name and rollType and rollType > 0 then rolledOn[name] = true end
    end, true)
end

On("ADDON_LOADED", function()
    if arg1 ~= "FURAS" then return end
    HookTyping()
    HookEmotes()
    HookAcceptGroup()
    HookRollOnLoot()
end)
