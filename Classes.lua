-- Detection of class abilities (buffs, debuffs, casts, channels) and each class's own combat
-- picture. See Core.lua for how the files work together. Names are those of the English client
-- (Spell.dbc, OctoWoW). Loaded before Debuffs.lua, so its debuff rule comes first: the mage's
-- Icicles says "Frozen in place.", like ice. All nine classes, and the states they share:
-- healing, resurrecting, stealth, running, fury.
--
-- What the client really sends (checked in its WoW.exe): SPELLCAST_START names the spell, but
-- only for spells with a cast time; SPELLCAST_CHANNEL_START names only a few channels (most say
-- "Channeling"), so a channel is known by the aura it puts on you, or by the spell you pressed
-- just before it (see "Instant spells").
-- Instant spells send neither, and the combat log's "You cast X." comes only when the server
-- sends it, so they are known by the spell you press and its cooldown (see "Instant spells").

local F = FURAS
local Test, On, Has, OneTime = F.Test, F.On, F.Has, F.OneTime

-- Buff name -> kind (F.auras), or { kind, a phrase its description must have } when other
-- auras have the same name.
local BUFF_KINDS = {
    ["Arcane Power"] = "arcane_power",          -- mage, Arcane (20 s)
    ["Blink"] = "blink",                        -- mage: "Blinking.", 1 s right after the jump
    ["Evocation"] = "evocation",                -- mage: while channelling it
    ["Power Word: Shield"] = "power_shield",    -- priest, Discipline (30 s)
    -- priest, Holy (OctoWoW, 30 s): "Reduces the cast time of healing spells ..."; the
    -- Talisman of Ascendance trinket's buffs have the same name
    ["Ascendance"] = { "ascendance", "cast time of healing spells" },
    -- priest, Shadow: "Shadow damage you deal increased by 15% ..."; OctoWoW also has
    -- "Shadowform" auras that only reduce physical damage, never cast by a spell
    ["Shadowform"] = { "shadowform", "Shadow damage" },
    -- rogue: Cold Blood (until the next strike), Adrenaline Rush (15 s), Slice and Dice
    ["Cold Blood"] = "cold_blood", ["Adrenaline Rush"] = "adrenaline_rush", ["Slice and Dice"] = "slice_and_dice",
    -- shaman: Stormstrike (OctoWoW: a 12 s buff on the shaman, "Increases Nature damage done ..."),
    -- Ghost Wolf
    ["Stormstrike"] = "stormstrike", ["Ghost Wolf"] = "ghost_wolf",
    -- paladin: Holy Shield (10 s), Seal of Command (kept up all fight), the bubbles (Blessing of
    -- Protection is "Hand of Protection" in OctoWoW)
    ["Holy Shield"] = "holy_shield", ["Seal of Command"] = "seal_of_command",
    ["Divine Shield"] = "divine_shield", ["Divine Protection"] = "divine_shield", ["Hand of Protection"] = "divine_shield",
    -- warrior: Shield Wall (10 s)
    ["Shield Wall"] = "shield_wall",
    -- hunter: Feign Death ("Feigning death.")
    ["Feign Death"] = "feign_death",
    -- druid
    ["Moonkin Form"] = "moonkin", ["Cat Form"] = "cat_form", ["Tree of Life Form"] = "tree_of_life",
    ["Bear Form"] = "bear_form", ["Dire Bear Form"] = "bear_form",
    -- shared states: hiding (druid, rogue), running (druid, rogue) and fury (Racials.lua adds the
    -- racial ones). Warriors' Enrage talent shares the name with the druid's, the shaman's Bloodlust
    -- (OctoWoW: on the shaman only) shares it with a 6 s group buff ("Increases attack and spell
    -- casting speed ...") and creature buffs.
    ["Prowl"] = "stealth", ["Stealth"] = "stealth",
    ["Travel Form"] = "running", ["Dash"] = "running", ["Sprint"] = "running",
    ["Death Wish"] = "fury", ["Berserker Rage"] = "fury",
    ["Enrage"] = { "fury", "rage per second" },
    ["Bloodlust"] = { "fury", "Increases attack speed by" },
}
-- Debuff name -> kind. Icicles (mage, Frost; OctoWoW talent): channelling it freezes the mage
-- in place ("Frozen in place.", 5 s), which would otherwise show as frozen.
local DEBUFF_KINDS = { ["Icicles"] = "icicles" }
-- Icons of these auras are also used by other auras, so they are read from the tooltip every
-- time: Arcane Power (Innervate), Blink (Wisdom of Agamaggan, Focused Casting), Evocation
-- (resistance buffs), Power Word: Shield (Holy Shield, Divine Protection), Ascendance
-- (Illumination Aura, Apotheosis), Shadowform (Shadowveil), druid forms (their passive auras,
-- Cat's Agility, Strike of the Scorpok), Prowl (Shadowmeld), Stealth (creature stealth), Dash,
-- Sprint (Exit Strategy), Death Wish (Consuming Rage), Berserker Rage (Unleashed Rage), Enrage
-- (Soul Enrage), Bloodlust (Bloodthirst), Cold Blood (Ice Barrier), Adrenaline Rush (Mind
-- Control), Slice and Dice (Sweeping Strikes), Ghost Wolf (pet passives, the Spirit Worg
-- mount), Holy Shield (Holy Protection), Seal of Command (Quick Strikes), Divine Shield
-- (Invulnerability), Divine Protection (Light of Elune), Hand of Protection (Seal of
-- Protection), Shield Wall (Bulwark of Timbermaw, Zealous Defense), Feign Death (Broken Bond);
-- Icicles (Healing Rain).
local SHARED_BUFF_ICONS = {
    ["Spell_Nature_Lightning"] = true, ["Spell_Arcane_Blink"] = true, ["Spell_Nature_Purge"] = true,
    ["Spell_Holy_PowerWordShield"] = true, ["Spell_Holy_SurgeofLight"] = true,
    ["Spell_Shadow_Shadowform"] = true,
    ["Ability_Druid_CatForm"] = true, ["Ability_Racial_BearForm"] = true, ["Spell_Nature_ForceOfNature"] = true,
    ["Ability_Druid_TreeofLife"] = true, ["Ability_Druid_TravelForm"] = true, ["Ability_Ambush"] = true,
    ["Ability_Stealth"] = true, ["Ability_Druid_Dash"] = true, ["Ability_Rogue_Sprint"] = true,
    ["Spell_Shadow_DeathPact"] = true, ["Spell_Nature_AncestralGuardian"] = true,
    ["Ability_Druid_Enrage"] = true, ["Spell_Nature_BloodLust"] = true,
    ["Spell_Ice_Lament"] = true, ["Spell_Shadow_ShadowWordDominate"] = true, ["Ability_Rogue_SliceDice"] = true,
    ["Spell_Nature_SpiritWolf"] = true,
    ["Spell_Holy_BlessingOfProtection"] = true, ["Ability_Warrior_InnerRage"] = true,
    ["Spell_Holy_DivineIntervention"] = true, ["Spell_Holy_Restoration"] = true, ["Spell_Holy_SealOfProtection"] = true,
    ["Ability_Warrior_ShieldWall"] = true, ["Ability_Rogue_FeignDeath"] = true,
}
local SHARED_DEBUFF_ICONS = { ["Spell_Frost_FrostBlast"] = true }

-- Spells with a cast time (SPELLCAST_START), by state. Healing and resurrecting are shared by
-- the healing classes (priest, paladin, shaman, druid; Shadow Mend is OctoWoW's).
local CAST_STATES = {
    ["Pyroblast"] = "pyroblast",
    ["Aimed Shot"] = "aimed_shot", -- only with the SuperWoW DLL; see "Instant spells"
    ["Chain Lightning"] = "chain_lightning",
    ["Lesser Heal"] = "healing", ["Heal"] = "healing", ["Flash Heal"] = "healing",
    ["Greater Heal"] = "healing", ["Prayer of Healing"] = "healing", ["Shadow Mend"] = "healing",
    ["Holy Light"] = "healing", ["Flash of Light"] = "healing",
    ["Healing Wave"] = "healing", ["Lesser Healing Wave"] = "healing", ["Chain Heal"] = "healing",
    ["Healing Touch"] = "healing", ["Regrowth"] = "healing",
    ["Resurrection"] = "resurrecting", ["Redemption"] = "resurrecting",
    ["Ancestral Spirit"] = "resurrecting", ["Rebirth"] = "resurrecting",
    -- warlock: demons (Incubus is OctoWoW's; Felsteed and Dreadsteed are mounts), Demon Gate
    -- (OctoWoW), and the cast before the Ritual of Doom and Ritual of Summoning channels
    ["Summon Imp"] = "summon_demon", ["Summon Voidwalker"] = "summon_demon", ["Summon Succubus"] = "summon_demon",
    ["Summon Incubus"] = "summon_demon", ["Summon Felhunter"] = "summon_demon", ["Inferno"] = "summon_demon",
    ["Demon Gate"] = "summon_demon", ["Ritual of Doom"] = "summon_demon",
    ["Ritual of Summoning"] = "ritual_summoning",
}
-- Channels, by state: named by the pressed spell (none of these puts an aura on you).
local CHANNEL_STATES = {
    ["Dark Harvest"] = "dark_harvest", ["Drain Life"] = "dark_harvest", ["Drain Soul"] = "dark_harvest",
    ["Rain of Fire"] = "rain_of_fire", ["Ritual of Summoning"] = "ritual_summoning",
    ["Ritual of Doom"] = "summon_demon",
}
-- Buffs on your pet, by name. Power Overwhelming (warlock, OctoWoW): "Empowered.", 10 s;
-- Bestial Wrath (hunter): "Enraged.", 18 s; Feed Pet Effect (hunter): "Increases happiness.", 20 s.
local PET_BUFF_STATES = {
    ["Power Overwhelming"] = "power_overwhelming", ["Bestial Wrath"] = "bestial_wrath",
    ["Feed Pet Effect"] = "feed_pet",
}
-- Rogue poisons put on a weapon (3 s cast), by name without the rank ("Instant Poison VI");
-- making them in the Poisons window has the same names. Agitating, Corrosive and Dissolvent
-- are OctoWoW's.
local POISONS = {
    ["Instant Poison"] = true, ["Deadly Poison"] = true, ["Crippling Poison"] = true,
    ["Mind-numbing Poison"] = true, ["Wound Poison"] = true, ["Agitating Poison"] = true,
    ["Corrosive Poison"] = true, ["Dissolvent Poison"] = true, ["Venomhide Poison"] = true,
}
local EVOCATION, ICICLES = "Evocation", "Icicles"

-- An aura icon's file name, without its folder.
local function IconName(icon)
    local _, _, name = string.find(icon, "([^\\]+)$")
    return name
end

-- A rule that knows auras by their name (the tooltip's first line), and by a phrase of their
-- description (the lines after it) where the name is not enough.
local function NameRule(kinds, sharedIcons)
    return {
        icon = function(icon)
            if sharedIcons[IconName(icon)] then return "shared" end
        end,
        tooltip = function(lines, count)
            local kind = lines[1] and kinds[lines[1]]
            if type(kind) ~= "table" then return kind or false end
            for line = 2, count do
                if lines[line] and string.find(lines[line], kind[2], 1, true) then return kind[1] end
            end
            return false
        end,
    }
end
F.BuffRule(NameRule(BUFF_KINDS, SHARED_BUFF_ICONS))
F.DebuffRule(NameRule(DEBUFF_KINDS, SHARED_DEBUFF_ICONS))

-- UnitClass gives the class's English name in capitals as its second value.
local function IsClass(class)
    local _, playerClass = UnitClass("player")
    return playerClass == class
end

local function CombatAs(class)
    return function() return F.inCombat and IsClass(class) end
end

-- State of the spell being cast, or nil.
local function CastState()
    local name = F.castName
    if not F.casting or not name then return nil end
    if POISONS[(string.gsub(name, " [IVX]+$", ""))] then return "poisoning" end
    return CAST_STATES[name]
end

local function Casting(key)
    return function() return CastState() == key end
end

-- A cast or a channel of this state.
local function CastingOrChanneling(key)
    return function()
        return CastState() == key or F.channeling and CHANNEL_STATES[F.channelName] == key
    end
end

-- Buff kinds on your pet (PET_BUFF_STATES), read when its auras change.
local petAuras = {}
local function PetHas(kind)
    return function() return petAuras[kind] end
end

-- Shared by several classes
Test("healing",       "Healing",            Casting("healing"))
Test("resurrecting",  "Resurrecting",       Casting("resurrecting"))
Test("stealth",       "Stealth",            Has("stealth"))   -- the shadowmeld picture
Test("running",       "Running",            Has("running"))   -- the plainsrunning picture

-- Mage
Test("blink",         "Blink",              OneTime("blink"))
Test("icicles",       "Icicles",            function()
    return F.auras.icicles or F.channeling and F.channelName == ICICLES
end)
Test("pyroblast",     "Pyroblast",          Casting("pyroblast"))
Test("evocation",     "Evocation",          function()
    return F.auras.evocation or F.channeling and F.channelName == EVOCATION
end)
Test("arcane_power",  "Arcane Power",       Has("arcane_power"))
Test("combat_mage",   "Combat",             CombatAs("MAGE"))

-- Priest. The shield is shown only on priests: other classes get it from priests too.
Test("power_shield",  "Power Word: Shield", function() return F.auras.power_shield and IsClass("PRIEST") end)
Test("ascendance",    "Ascendance",         Has("ascendance"))
Test("shadowform",    "Shadowform",         Has("shadowform"))
Test("combat_priest", "Combat",             CombatAs("PRIEST"))

-- Rogue
Test("poisoning",       "Poisoning",       Casting("poisoning"))
Test("cold_blood",      "Cold Blood",      Has("cold_blood"))
Test("adrenaline_rush", "Adrenaline Rush", Has("adrenaline_rush"))
Test("slice_and_dice",  "Slice and Dice",  Has("slice_and_dice"))
Test("combat_rogue",    "Combat",          CombatAs("ROGUE"))

-- Shaman
Test("totem",           "Totem",           OneTime("totem"))
Test("spirit_link",     "Spirit Link",     OneTime("spirit_link"))
Test("chain_lightning", "Chain Lightning", Casting("chain_lightning"))
Test("stormstrike",     "Stormstrike",     Has("stormstrike"))
Test("ghost_wolf",      "Ghost Wolf",      Has("ghost_wolf"))
Test("combat_shaman",   "Combat",          CombatAs("SHAMAN"))

-- Warlock
Test("dark_harvest",       "Dark Harvest",       CastingOrChanneling("dark_harvest"))
Test("rain_of_fire",       "Rain of Fire",       CastingOrChanneling("rain_of_fire"))
Test("ritual_summoning",   "Ritual of Summoning", CastingOrChanneling("ritual_summoning"))
Test("summon_demon",       "Summon Demon",       CastingOrChanneling("summon_demon"))
Test("power_overwhelming", "Power Overwhelming", PetHas("power_overwhelming"))
Test("combat_warlock",     "Combat",             CombatAs("WARLOCK"))

-- Paladin. The bubbles are shown only on paladins: other classes get Hand of Protection too.
Test("holy_shock",      "Holy Shock",      OneTime("holy_shock"))
Test("judgement",       "Judgement",       OneTime("judgement"))
Test("divine_shield",   "Divine Shield",   function() return F.auras.divine_shield and IsClass("PALADIN") end)
Test("holy_shield",     "Holy Shield",     Has("holy_shield"))
Test("seal_of_command", "Seal of Command", Has("seal_of_command"))
Test("combat_paladin",  "Combat",          CombatAs("PALADIN"))

-- Warrior
Test("charge",          "Charge",          OneTime("charge"))
Test("mortal_strike",   "Mortal Strike",   OneTime("mortal_strike"))
Test("shout",           "Shout",           OneTime("shout"))
Test("shield_wall",     "Shield Wall",     Has("shield_wall"))
Test("combat_warrior",  "Combat",          CombatAs("WARRIOR"))

-- Hunter. Aimed Shot is a cast, but the client sends no SPELLCAST_START for shots (only the
-- SuperWoW DLL does): its press starts the global cooldown, so it shows like an instant spell
-- for the length of the shot (Animations.lua `duration`), cut short if the cast is broken off.
Test("trap",            "Trap",            OneTime("trap"))
Test("aimed_shot",      "Aimed Shot",      function()
    return F.eventEnds.aimed_shot and F.eventEnds.aimed_shot > GetTime() or CastState() == "aimed_shot"
end)
Test("feign_death",     "Feign Death",     Has("feign_death"))
Test("bestial_wrath",   "Bestial Wrath",   PetHas("bestial_wrath"))
Test("feed_pet",        "Feed Pet",        PetHas("feed_pet"))
Test("combat_hunter",   "Combat",          CombatAs("HUNTER"))
local function ShotBroken()
    F.eventEnds.aimed_shot = nil
    return true
end
On("SPELLCAST_FAILED", ShotBroken)
On("SPELLCAST_INTERRUPTED", ShotBroken)

-- Druid
Test("moonkin",       "Moonkin Form",       Has("moonkin"))
Test("cat_form",      "Cat Form",           Has("cat_form"))
Test("bear_form",     "Bear Form",          Has("bear_form"))
Test("tree_of_life",  "Tree of Life",       Has("tree_of_life"))
Test("combat_druid",  "Combat",             CombatAs("DRUID"))

-- Blink's buff lasts 1 s, too short to show by itself: its start shows a one-time event.
local blinking = false
On("PLAYER_AURAS_CHANGED", function() -- after Core.lua's handler has read the auras
    if F.auras.blink and not blinking then F.Trigger("blink") end
    blinking = F.auras.blink
end)

---------------------------------------------------------------------------
-- Instant spells
---------------------------------------------------------------------------

-- They send no SPELLCAST_START, so the addon remembers the spell you press (an action button,
-- CastSpellByName from a macro, CastSpell from the spell book) and counts it as cast when its
-- cooldown starts (the global cooldown at least) within a second; a spell that fails starts
-- none. Pressing another spell forgets the one before.
local INSTANT_STATES = {
    ["Spirit Link"] = "spirit_link",  -- shaman, Restoration: cast on an ally
    ["Holy Shock"] = "holy_shock",    -- paladin, Holy (20 s cooldown in OctoWoW)
    ["Judgement"] = "judgement",      -- paladin (10 s cooldown)
    ["Charge"] = "charge",            -- warrior (15 s cooldown)
    ["Mortal Strike"] = "mortal_strike", -- warrior, Arms (6 s cooldown)
    ["Aimed Shot"] = "aimed_shot",    -- hunter, Marksmanship: a 2 s shot with the global cooldown
}
-- Spells known by the end of their name, all instant: every shaman totem ("Searing Totem",
-- "Mana Tide Totem", ...), warrior shout (Battle, Demoralizing, Intimidating, Challenging;
-- Battle and Demoralizing have only the global cooldown) and hunter trap (Freezing, Frost,
-- Immolation, Explosive).
local INSTANT_ENDINGS = { { " Totem$", "totem" }, { " Shout$", "shout" }, { " Trap$", "trap" } }
local WAIT = 1          -- seconds to wait for the cooldown
local EARLY = 0.1       -- a cooldown starting this much before the press still counts (timer steps)

local function InstantState(name)
    if not name then return nil end
    for i = 1, table.getn(INSTANT_ENDINGS) do
        if string.find(name, INSTANT_ENDINGS[i][1]) then return INSTANT_ENDINGS[i][2] end
    end
    return INSTANT_STATES[name]
end

local spellIndex -- spell name -> its index in the spell book (the highest rank), or nil to read again
local function SpellIndex(name)
    if not spellIndex then
        spellIndex = {}
        local i = 1
        while true do
            local spell = GetSpellName(i, "spell")
            if not spell then break end
            spellIndex[spell] = i
            i = i + 1
        end
    end
    return spellIndex[name]
end
On("SPELLS_CHANGED", function() spellIndex = nil end)
On("LEARNED_SPELL_IN_TAB", function() spellIndex = nil end)

local pending, pendingState, pendingAt -- spell just pressed, its state, when
local lastPressed, lastPressedAt       -- any spell just pressed, when (names channels)
-- Checks the cooldown every frame, only while it waits (a hidden frame gets no OnUpdate).
local watcher = CreateFrame("Frame", "FurasCastWatcher")
watcher:Hide()
watcher:SetScript("OnUpdate", function()
    if not pending or GetTime() - pendingAt > WAIT then
        pending = nil
        watcher:Hide()
        return
    end
    local start, duration = GetSpellCooldown(SpellIndex(pending), "spell")
    if start and duration and duration > 0 and start >= pendingAt - EARLY then
        pending = nil
        watcher:Hide()
        F.Trigger(pendingState)
    end
end)

local function Pressed(name)
    if name then lastPressed, lastPressedAt = name, GetTime() end
    local state = InstantState(name)
    if state and SpellIndex(name) then
        pending, pendingState, pendingAt = name, state, GetTime()
        watcher:Show()
    else
        pending = nil
    end
end

-- Most channels are not named by SPELLCAST_CHANNEL_START ("Channeling"): the spell pressed
-- just before names it (after States.lua's handler has stored the event's name).
local CHANNELING_TEXT = CHANNELING or "Channeling"
On("SPELLCAST_CHANNEL_START", function()
    if F.channelName == CHANNELING_TEXT and lastPressed and GetTime() - lastPressedAt <= WAIT then
        F.channelName = lastPressed
        return true
    end
end)

-- First line of a tooltip: the spell on an action button (a macro casts through
-- CastSpellByName, which is hooked too), or a pet buff's name.
local scanTooltip = CreateFrame("GameTooltip", "FurasScanTooltip", nil, "GameTooltipTemplate")
local function FirstLine(method, a, b)
    scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTooltip[method](scanTooltip, a, b)
    local line = getglobal("FurasScanTooltipTextLeft1")
    return line and line:GetText()
end
F.FirstLine = FirstLine -- also for items on action buttons (Items.lua)
local function ActionSpell(slot)
    if GetActionText(slot) then return nil end
    return FirstLine("SetAction", slot)
end

-- Pet buffs: a pet has few, so all are read on every change of its auras.
local function ScanPet()
    petAuras = {}
    local i = 1
    while UnitBuff("pet", i) do
        local kind = PET_BUFF_STATES[FirstLine("SetUnitBuff", "pet", i) or ""]
        if kind then petAuras[kind] = true end
        i = i + 1
    end
    return true
end
On("UNIT_AURA", function() if arg1 == "pet" then return ScanPet() end end)
On("UNIT_PET", function() if arg1 == "player" then return ScanPet() end end) -- a new pet, or none
On("PLAYER_ENTERING_WORLD", ScanPet)

On("ADDON_LOADED", function()
    if arg1 ~= "FURAS" then return end
    if UseAction then
        UseAction = F.Wrap("UseAction", UseAction, function(slot) Pressed(ActionSpell(slot)) end, true)
    end
    if CastSpellByName then
        -- "Searing Totem(Rank 3)" -> "Searing Totem"
        CastSpellByName = F.Wrap("CastSpellByName", CastSpellByName, function(text)
            Pressed((string.gsub(text or "", "%s*%(.*%)%s*$", "")))
        end, true)
    end
    if CastSpell then
        CastSpell = F.Wrap("CastSpell", CastSpell, function(index, book) Pressed(GetSpellName(index, book)) end, true)
    end
end)
