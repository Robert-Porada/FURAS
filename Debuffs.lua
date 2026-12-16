-- Detection of debuffs: loss of control (knockdown, stun, frozen, sleep, polymorph, charm, fear,
-- silence, roots, disarm), damage over time (burning, draining, bleeding) and debuff types
-- (curse, magic, disease, poison). See Core.lua for how the files work together.

local F = FURAS
local HasAny = F.HasAny

-- Loss of control, from the English debuff tooltip ("Stunned.", "Feared.", "Running in fear.",
-- "Cowering in fear.", Death Coil's "Horrified."). Icons are mostly not used: Dazed shares its
-- icon with stuns, and creature spells reuse player icons.
-- Phrases from the client's spell data (Spell.dbc). A debuff with no description shows only
-- its name, so "Stun" also catches "Stunning Blow". Case matters: "stunned" also appears in
-- "Holy damage taken when stunned." (Judgement of Command), which is not a stun.
local KNOCKDOWN_TEXT = { "Knockdown", "Knock Down" } -- creature stuns named so (also "Stunned.")
-- Gouge, Sap, Repentance ("Incapacitated."), Blind, Scatter Shot ("Disoriented.") show as a stun.
local STUN_TEXT = { "Stun", "Incapacitated", "Disoriented", "Blinded" }
local FEAR_TEXT = { "Feared", "in fear", "in Fear", "in terror", "Horrified", "Compelled to flee", "Intimidated" }
-- Ice (Frost Nova, Freezing Trap, Freeze, Frostbite): exactly these, since "Frozen in fear."
-- is a fear and "Frozen in time!" (Chromaggus) is no ice. Creatures' Frost Nova says only
-- "Immobilized." (as roots do), so its icon means ice too.
local FROZEN_TEXT, FROZEN_IN_PLACE = "Frozen.", "Frozen in place"
local FROZEN_ICON = "Spell_Frost_FrostNova"
local SLEEP_TEXT = { "Asleep", "Sleeping", "Dreamless Sleep" }       -- Sleep, Wyvern Sting, Hibernate
local POLYMORPH_TEXT = { "Cannot attack or cast spells", "Hexed" }    -- Polymorph (all animals), Hex
local CHARM_TEXT = { "Charmed", "Enslaved" }                          -- Mind Control, Seduction, ...
-- Not "cast spells" alone: polymorph says "Cannot attack or cast spells."
local SILENCE_TEXT = { "Silenced", "Cannot cast spells", "Unable to cast spells", "prevents casting spells" }
-- Roots, nets, webs, Counterattack, Shackle Undead, Chains of Ice ("Rooted in place.").
local ROOT_TEXT = { "Immobilized", "Rooted", "Immobile", "Unable to move", "Shackled", "Entangled" }
local DISARM_TEXT = { "Disarmed", "Not wielding a weapon" }
-- Damage over time. Burning: "... Fire damage every 3 seconds.", "Fire damage inflicted every
-- 2 sec.", "... Fire damage inflicted over 8 sec." Draining: "Periodically drains 10 health to the
-- caster.", "40 health leeched every 1 sec.", "Drains 50 mana every 3 seconds." (Viper Sting).
-- Bleeding: "Bleeding for 9 damage every 3 sec." (Rend, Rake), "Bleed damage every 2 seconds."
-- (Rip), "Physical damage inflicted every 3 sec."; Rupture and Garrote say only "... damage
-- every 2 seconds.", so they are known by name.
local BURNING_TEXT, BURNING_OVER_TIME = "[Ff]ire damage", { " every ", " over ", "per second" }
local DRAIN_TEXT = { "leeched", "to the caster", "healing the caster", "Drains ", "drains ", "drained every" }
local MANA_TEXT = { "mana", "Mana" }
local BLEED_TEXT = { "Bleeding", "Bleed damage", "Physical damage inflicted every", "bleeding for" }
local BLEED_NAMES = { ["Rupture"] = true, ["Garrote"] = true }
-- Debuff icons shared by different effects: read from the tooltip every time (Dazed and stuns;
-- Fleeing and many others; Freezing Trap, which is ice, and Chains of Ice, which roots).
local SHARED_DEBUFF_ICONS = { "Spell_Frost_Stun", "Spell_Shadow_AuraOfDarkness", "Spell_Frost_ChainsOfIce" }

-- What one line of a debuff tooltip means (in this order), or nil.
local function LineKind(text)
    if HasAny(text, KNOCKDOWN_TEXT) then return "knockdown" end
    if HasAny(text, STUN_TEXT) then return "stun" end
    if text == FROZEN_TEXT or string.find(text, FROZEN_IN_PLACE, 1, true) then return "frozen" end
    if HasAny(text, SLEEP_TEXT) then return "sleep" end
    if HasAny(text, POLYMORPH_TEXT) then return "polymorph" end
    if HasAny(text, CHARM_TEXT) then return "charmed" end
    if HasAny(text, FEAR_TEXT) then return "fear" end
    if HasAny(text, SILENCE_TEXT) then return "silence" end
    if HasAny(text, ROOT_TEXT) then return "rooted" end
    if HasAny(text, DISARM_TEXT) then return "disarmed" end
    if string.find(text, BURNING_TEXT) and HasAny(text, BURNING_OVER_TIME) then return "burning" end
    if HasAny(text, DRAIN_TEXT) then
        if string.find(text, "health", 1, true) then return "drained" end
        if HasAny(text, MANA_TEXT) then return "drained_mana" end
    end
    if HasAny(text, BLEED_TEXT) then return "bleeding" end
end

F.DebuffRule({
    icon = function(icon)
        if HasAny(icon, SHARED_DEBUFF_ICONS) then return "shared" end
        if string.find(icon, FROZEN_ICON, 1, true) then return "frozen" end
    end,
    -- The name (first line) comes before the description, so a knockdown is found before
    -- "Stunned."
    tooltip = function(lines, count)
        if lines[1] and BLEED_NAMES[lines[1]] then return "bleeding" end
        for line = 1, count do
            local kind = lines[line] and LineKind(lines[line])
            if kind then return kind end
        end
        return false
    end,
})

local Test = F.Test
local Has = F.Has
Test("knockdown",    "Knocked down", Has("knockdown"))
Test("stun",         "Stunned",      Has("stun"))
Test("frozen",       "Frozen",       Has("frozen"))
Test("sleep",        "Asleep",       Has("sleep"))
Test("polymorph",    "Polymorphed",  Has("polymorph"))
Test("charmed",      "Charmed",      Has("charmed"))
Test("fear",         "Feared",       Has("fear"))
Test("silence",      "Silenced",     Has("silence"))
Test("rooted",       "Rooted",       Has("rooted"))
Test("disarmed",     "Disarmed",     Has("disarmed"))
Test("burning",      "Burning",      Has("burning"))
Test("drained",      "Drained",      Has("drained"))
Test("drained_mana", "Mana drained", Has("drained_mana"))
Test("bleeding",     "Bleeding",     Has("bleeding"))
-- Debuff types from UnitDebuff (Core.lua).
Test("curse",        "Cursed",       Has("Curse"))
Test("magic",        "Magic",        Has("Magic"))
Test("disease",      "Diseased",     Has("Disease"))
Test("poison",       "Poisoned",     Has("Poison"))
