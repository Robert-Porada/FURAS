-- Detection of racial abilities: buffs (Shadowmeld, Stoneform, Cannibalize, Quel'dorei Meditation,
-- Exit Strategy, Blood Fury, the troll's Berserking, Perception, Plainsrunning) and casts (War
-- Stomp, Escape Artist). See Core.lua for how the files work together. Names are those of the
-- English client (Spell.dbc); High Elf and Goblin are OctoWoW races. Loaded before Debuffs.lua, so
-- its debuff rule comes first.

local F = FURAS
local OneTime, Test, On, Has = F.OneTime, F.Test, F.On, F.Has

-- Buff name -> state.
local BUFF_STATES = {
    ["Shadowmeld"] = "shadowmeld",
    ["Stoneform"] = "stoneform",
    ["Cannibalize"] = "cannibalize",
    ["Quel'dorei Meditation"] = "meditation", -- mana, rage or energy, by class
    ["Exit Strategy"] = "exit_strategy",
    ["Plainsrunning"] = "plainsrunning",      -- up to three buffs: one per stage of speed
}
-- Buffs whose name is also used by other auras, told apart by their description.
local DESCRIBED_STATES = {
    { "Blood Fury", "Attack power increased", "fury" },
    { "Berserking", "speed increased", "fury" }, -- the troll's; the battleground one is PvP.lua's berserk
    { "Perception", "Stealth detection", "perception" },
}
-- Icons of these buffs are also used by other buffs (Sprint, Frenzied Regeneration, Zandalari
-- Vigil, ...), so they are read from the tooltip every time.
local SHARED_ICONS = { "Ability_Ambush", "Spell_Shadow_UnholyStrength", "Ability_Racial_Cannibalize",
                       "Spell_Holy_MindSooth", "Ability_Rogue_Sprint", "Racial_Orc_BerserkerStrength",
                       "Racial_Troll_Berserk", "Spell_Nature_Sleep", "Ability_BullRush" }
-- Spells with a cast time, shown as one-time events when cast.
local CAST_EVENTS = { ["War Stomp"] = "war_stomp", ["Escape Artist"] = "escape_artist" }
local MEDITATION = "Quel'dorei Meditation" -- also cast (1.5 s) before its buff
local CANNIBALIZE = "Cannibalize"          -- channelled
-- Exit Strategy ends with the debuff "Fleeing" ("Cannot attack or cast spells."), which is not
-- a polymorph (Debuffs.lua).
local FLEEING = "Fleeing"

F.BuffRule({
    icon = function(icon)
        if F.HasAny(icon, SHARED_ICONS) then return "shared" end
    end,
    tooltip = function(lines, count)
        local name, text = lines[1], lines[2] or ""
        if not name then return false end
        if BUFF_STATES[name] then return BUFF_STATES[name] end
        for i = 1, table.getn(DESCRIBED_STATES) do
            local rule = DESCRIBED_STATES[i]
            if name == rule[1] and string.find(text, rule[2], 1, true) then return rule[3] end
        end
        return false
    end,
})

F.DebuffRule({
    tooltip = function(lines)
        return lines[1] == FLEEING and "exit_strategy"
    end,
})

-- Plainsrunning stage: how many of its buffs you have (1 to 3).
local function Plainsrunning(stage)
    return function() return (F.auras.plainsrunning or 0) >= stage end
end

Test("war_stomp",       "War Stomp",      OneTime("war_stomp"))
Test("escape_artist",   "Escape Artist",  OneTime("escape_artist"))
Test("exit_strategy",   "Exit Strategy",  Has("exit_strategy"))
Test("stoneform",       "Stoneform",      Has("stoneform"))
Test("fury",            "Fury",           Has("fury"))
Test("perception",      "Perception",     Has("perception"))
Test("shadowmeld",      "Shadowmeld",     Has("shadowmeld"))
Test("meditation",      "Meditation",     function()
    return F.auras.meditation or F.casting and F.castName == MEDITATION
end)
Test("cannibalize",     "Cannibalize",    function()
    return F.auras.cannibalize or F.channeling and F.channelName == CANNIBALIZE
end)
Test("plainsrunning_3", "Plainsrunning",  Plainsrunning(3))
Test("plainsrunning_2", "Plainsrunning",  Plainsrunning(2))
Test("plainsrunning_1", "Plainsrunning",  Plainsrunning(1))

On("SPELLCAST_START", function() -- arg1 = spell name
    local key = arg1 and CAST_EVENTS[arg1]
    if key then F.Trigger(key) end
end)
