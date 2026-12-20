-- The order of states, switching between them, the per-frame update and /furas.
-- See Core.lua for how the files work together.

local F = FURAS
local Print = F.Print
local frame = F.frame

-- Checked from the top; the first matching state is shown. The tests come from the other
-- files (F.Test).
local ORDER = {
    "ghost", "dead",
    -- one-time events: your own actions and news win over debuffs and combat
    "levelup", "victory", "defeat", "honor_kill", "skill_up", "fish_caught", "fish_escaped", "gardening",
    "war_stomp", "escape_artist", "blink", "totem", "spirit_link", "holy_shock", "judgement", "charge", "mortal_strike", "shout", "trap",
    "roll_won", "roll_lost", "auction_sold", "pet", "dance", "wave",
    "emote_thumbs_up", "emote_thumbs_down", "emote_heart", "emote_joy", "emote_cry", "emote_angry", "emote_facepalm",
    "emote_shock", "emote_confused", "emote_please", "emote_sad", "emote_blush", "emote_flirt", "emote_neutral",
    "emote_sick", "emote_cool", "emote_money", "emote_sleep",
    -- debuffs: loss of control first (the mage's own Icicles freeze wins over ice); drowning wins
    -- over roots and damage over time
    "knockdown", "stun", "icicles", "frozen", "sleep", "polymorph", "charmed", "fear", "silence",
    "underwater_3", "underwater_2", "underwater_1",
    "rooted", "disarmed", "burning", "drained", "drained_mana", "bleeding",
    "curse", "magic", "disease", "poison",
    -- PvP buffs, class abilities (casts and channels, then cooldown buffs) and racial buffs:
    -- these win over combat, which nearly always comes with them
    "flag_carrier_red", "flag_carrier_blue", "flag_carrier_purple", "berserk", "duel",
    -- (a resto druid heals all the time in tree form, so the tree wins over healing)
    "pyroblast", "evocation", "tree_of_life", "healing", "resurrecting", "poisoning", "chain_lightning",
    "dark_harvest", "rain_of_fire", "ritual_summoning", "summon_demon", "aimed_shot",
    -- cooldowns; Slice and Dice is kept up all fight, so it comes last
    "divine_shield", "shield_wall", "feign_death", "arcane_power", "bestial_wrath", "ascendance", "power_shield", "cold_blood", "adrenaline_rush", "stormstrike",
    "holy_shield", "power_overwhelming", "feed_pet", "slice_and_dice", "seal_of_command",
    "exit_strategy", "stoneform", "fury", "perception", "shadowmeld", "stealth", "running",
    -- forms last, as they last long; below stealth, running and fury, which druids use in them
    -- (Prowl and Dash in cat form, Enrage in bear form)
    "shadowform", "moonkin", "cat_form", "bear_form", "ghost_wolf",
    "mounted_combat", "combat_lowhp", "combat_mage", "combat_priest", "combat_druid", "combat_rogue", "combat_shaman", "combat_warlock", "combat_paladin", "combat_warrior", "combat_hunter", "combat", "boss_target",
    "pvp_prep", "hearthstone", "meditation", "cannibalize",
    -- professions: they are casts (gathering, camp, bandages, fishing) or come with crafting
    -- casts in their window, so they win over plain casting
    "herbalism", "mining", "woodcutting", "skinning", "camp", "first_aid", "fishing",
    "alchemy", "blacksmithing", "smelting", "engineering", "sewing", "enchanting", "jewelcrafting",
    "cooking", "whittling",
    "casting", "bags_full", "whisper", "typing",
    -- windows
    "auction", "bank", "mail", "npc_talk",
    "eating_orange", "eating", "drinking", "taxi", "mounted", "plainsrunning_3", "plainsrunning_2", "plainsrunning_1",
    "asleep", -- /sleep: lasts until you move, so only over the states of doing nothing
    "lowhp", "afk", "broken_gear", "resting",
    "idle",
}

local STATES = {}
local inOrder = {}
for i = 1, table.getn(ORDER) do
    local state = F.states[ORDER[i]]
    if state then
        table.insert(STATES, state)
    else
        Print('state "' .. ORDER[i] .. '" has no test')
    end
    inOrder[ORDER[i]] = true
end
for key in pairs(F.states) do
    if not inOrder[key] then Print('state "' .. key .. '" is missing from the order (Main.lua)') end
end

-- How long a one-time event (or a preview of a state) stays on screen.
local function DurationOf(key)
    local animation = FURAS_ANIMATIONS[key]
    return animation and animation.duration or FURAS_TUNING.eventDuration
end

---------------------------------------------------------------------------
-- Switching states
---------------------------------------------------------------------------

F.current = nil          -- state being shown
local previewKey, previewEnds -- a state shown for a few seconds by F.PreviewState

-- A state on screen stays at least FurasConfig.minShow seconds before a lower-priority one may
-- replace it (no flicker from instant casts and short debuffs); a higher-priority state
-- replaces it at once.
local rank, shownSince   -- position of the current state in STATES (0 = a preview), when it appeared
local waiting = false    -- a lower-priority state is waiting for the current one's minimum time

-- A state whose test fails (e.g. it needs an API function this client does not have) is
-- turned off for the session, so it cannot stop the states below it; the error is printed once.
local function Matches(state)
    if state.broken then return false end
    local ok, result = pcall(state.test)
    if ok then return result end
    state.broken = true
    Print('state "' .. state.key .. '" disabled (error: ' .. tostring(result) .. ")")
    return false
end

-- What the party is told your cat shows (Party.lua): the state on screen, but states you
-- switched off in the menu still count - they change only what you see.
local partyKey

local function UpdateState()
    local state, newRank, top -- top: the first matching state, even if switched off
    if previewKey and previewEnds > GetTime() then
        state, newRank = F.states[previewKey], 0
    else
        previewKey = nil
        local off = FurasConfig.statesOff -- switched off in the menu: the next matching one shows
        for i = 1, table.getn(STATES) do
            local s = STATES[i]
            if (not top or not off[s.key]) and Matches(s) then
                top = top or s
                if not off[s.key] then
                    state, newRank = s, i
                    break
                end
            end
        end
    end
    waiting = false
    local current = F.current
    if state ~= current then
        if current and newRank > rank and GetTime() - shownSince < FurasConfig.minShow then
            waiting = true
        else
            F.current, rank, shownSince = state, newRank, GetTime()
            F.cat.ShowState(state)
        end
    end
    if newRank == 0 then return end -- the menu's previews are not sent
    -- The state on screen keeps its minimum time for the party too; a state switched off for you
    -- goes to the party as it comes.
    local told = top
    if top == state and rank > 0 then told = F.current end
    partyKey = told.key
    F.PartyState(partyKey)
end
F.UpdateState = UpdateState

-- Shows a one-time event. Triggering the event already on screen restarts its effects
-- (e.g. every pet click), on party members' screens too.
function F.Trigger(key)
    local before, partyBefore = F.current, partyKey
    F.eventEnds[key] = GetTime() + DurationOf(key)
    UpdateState()
    if F.current == before and F.current.key == key then F.cat.StartEffects() end
    if partyKey == partyBefore and partyKey == key then F.PartyState(key, true) end
end

-- Shows a state for a few seconds (or `seconds`), whatever is going on and even when switched
-- off (the menu's Test buttons).
function F.PreviewState(key, seconds)
    previewKey = key
    previewEnds = GetTime() + (seconds or DurationOf(key))
    UpdateState()
end

-- Ends the preview early (an animation played by the menu's Test has ended).
function F.EndPreview()
    previewKey = nil
    UpdateState()
end

-- Animations step every frame. AFK, resting, flight and ending events have no reliable
-- 1.12 events, so the state is also re-checked twice a second, and right away when a
-- waiting state's turn comes.
local sinceUpdate = 0
frame:SetScript("OnUpdate", function()
    F.cat.Step(arg1)
    sinceUpdate = sinceUpdate + arg1
    if sinceUpdate >= 0.5 or (waiting and GetTime() - shownSince >= FurasConfig.minShow) then
        sinceUpdate = 0
        F.CheckWindows()
        UpdateState()
    end
end)

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------

-- Prints each buff or debuff (auraOf = UnitBuff or UnitDebuff) with what the addon makes of
-- it; returns how many there were.
local function ListAuras(label, auraOf, kindOf)
    local i = 1
    while true do
        local icon = auraOf("player", i)
        if not icon then return i - 1 end
        local _, _, name = string.find(icon, "([^\\]+)$")
        Print(label .. " " .. i .. ": " .. (name or icon) .. " -> " .. (kindOf(i, icon) or "-"))
        i = i + 1
    end
end

SLASH_FURAS1 = "/furas"
SlashCmdList["FURAS"] = function(msg)
    msg = string.lower(msg or "")
    if msg == "" then
        FurasConfig.shown = not FurasConfig.shown
        Print(FurasConfig.shown and "on" or "off")
    elseif msg == "lock" then
        FurasConfig.locked = not FurasConfig.locked
        Print(FurasConfig.locked and "locked" or "unlocked - drag to move, drag the corner to resize")
    elseif msg == "reset" then
        F.ResetPosition()
        Print("position and size reset (and the party cats' place)")
    elseif msg == "config" then
        F.ToggleOptions()
        return
    elseif msg == "buffs" then
        -- For reporting auras the addon does not recognise (new mounts, event food, stuns).
        if ListAuras("buff", UnitBuff, F.BuffKind) == 0 then Print("no buffs") end
        ListAuras("debuff", UnitDebuff, F.DebuffKind)
        return
    else
        Print("/furas - show/hide, /furas config - settings (or the gear in the frame's corner),"
            .. " /furas lock - lock/unlock, /furas reset - reset position and size,"
            .. " /furas buffs - list buffs and debuffs and what they mean")
        return
    end
    F.ApplyLayout()
    F.RefreshOptions()
end
