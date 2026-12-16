-- Detection of PvP: getting ready, duels, carrying a flag, the battleground Berserking buff,
-- wins and losses, honorable kills. See Core.lua for how the files work together.
-- Battleground and arena messages are the server's own (English).

local F = FURAS
local OneTime, Test, On, Has, HasAny = F.OneTime, F.Test, F.On, F.Has, F.HasAny

local DUEL_WAIT = 60     -- seconds a duel request waits for an answer (the client's popup)
local BG_PREP_TIME = 125 -- longest wait before a battleground starts (2 minutes), in case its start is missed

-- Buffs: flags ("You are holding the Warsong Flag.") by colour - the Horde's flags red, the
-- Alliance's blue, Thorn Gorge's own (OctoWoW) purple; the battleground Berserking power-up
-- ("Increases all damage caused by 30% and all damage taken by 10%.", not the troll racial
-- of the same name); Arena Stealth before an arena starts (OctoWoW).
local FLAGS = { ["Warsong Flag"] = "flag_carrier_red", ["Horde Flag"] = "flag_carrier_red",
                ["Silverwing Flag"] = "flag_carrier_blue", ["Alliance Flag"] = "flag_carrier_blue",
                ["Thorn Gorge Flag"] = "flag_carrier_purple" }
-- Their icons are also used by other auras (banners, Bloodlust, Bloodthirst; Arena Stealth has
-- the placeholder icon), so these buffs are read from the tooltip every time.
local SHARED_ICONS = { "INV_BannerPVP_01", "INV_BannerPVP_02", "INV_Banner_03", "Spell_Nature_BloodLust" }

F.BuffRule({
    icon = function(icon)
        if HasAny(icon, SHARED_ICONS) or string.find(icon, "\\Temp$") then return "shared" end
    end,
    tooltip = function(lines, count)
        local name, text = lines[1], lines[2] or ""
        if name and FLAGS[name] and string.find(text, "You are holding the", 1, true) then return FLAGS[name] end
        if string.find(text, "Increases all damage caused by", 1, true) and string.find(text, "damage taken", 1, true) then
            return "berserk"
        end
        if name == "Arena Stealth" then return "arena_prep" end
        return false
    end,
})

-- Duel results: "%1$s has defeated %2$s in a duel", "%2$s has fled from %1$s in a duel"; %1$s
-- is the winner. Returns the pattern with both names captured and which capture is the winner.
local function DuelResult(format)
    local first = string.find(format, "%1$s", 1, true) < string.find(format, "%2$s", 1, true)
    return F.FormatToPattern((string.gsub(format, "%%%d%$s", "%%s")), true), first and 1 or 2
end
local DUEL_RESULTS = {
    { DuelResult(DUEL_WINNER_KNOCKOUT or "%1$s has defeated %2$s in a duel") },
    { DuelResult(DUEL_WINNER_RETREAT or "%2$s has fled from %1$s in a duel") },
}
local DUEL_CANCELLED = ERR_DUEL_CANCELLED or "Duel cancelled."
local HONOR_KILL = F.FormatToPattern(COMBATLOG_HONORGAIN or "%s dies, honorable kill Rank: %s (Estimated Honor Points: %d)")

-- A duel from the request until it ends: when it was asked for, whether it came to a fight.
local duel
local bgPrepEnds -- GetTime() when a battleground's start is due at the latest, or nil
local resultShown = false -- the end of this battleground or arena was shown

local function DuelOn()
    if duel and not duel.fought and GetTime() - duel.since > DUEL_WAIT then duel = nil end -- never answered
    return duel
end

local function Ready()
    return F.auras.arena_prep or bgPrepEnds and bgPrepEnds > GetTime() or DuelOn() and not F.inCombat
end

Test("victory",             "Victory!",     OneTime("victory"))
Test("defeat",              "Defeat",       OneTime("defeat"))
Test("honor_kill",          "Honor kill",   OneTime("honor_kill"))
Test("flag_carrier_red",    "Flag carrier", Has("flag_carrier_red"))
Test("flag_carrier_blue",   "Flag carrier", Has("flag_carrier_blue"))
Test("flag_carrier_purple", "Flag carrier", Has("flag_carrier_purple"))
Test("berserk",             "Berserk",      Has("berserk"))
Test("duel",                "Duel",         function() return DuelOn() and F.inCombat end)
Test("pvp_prep",            "Get ready",    Ready)

---------------------------------------------------------------------------
-- Duels
---------------------------------------------------------------------------

local function DuelAsked()
    duel = { since = GetTime(), fought = false }
end

On("DUEL_REQUESTED", function() DuelAsked() return true end) -- someone challenges you
On("DUEL_FINISHED", function() duel = nil return true end)
On("PLAYER_REGEN_DISABLED", function()
    if duel then duel.fought = true end
end)

On("CHAT_MSG_SYSTEM", function()
    if not arg1 then return end
    if arg1 == DUEL_CANCELLED then
        duel = nil
        return true
    end
    local me = UnitName("player")
    for i = 1, table.getn(DUEL_RESULTS) do
        local pattern, winner = DUEL_RESULTS[i][1], DUEL_RESULTS[i][2]
        local _, _, a, b = string.find(arg1, pattern)
        if a then
            if winner == 2 then a, b = b, a end
            if a == me then F.Trigger("victory") elseif b == me then F.Trigger("defeat") end
            return
        end
    end
end)
On("UI_ERROR_MESSAGE", function()
    if arg1 == DUEL_CANCELLED and duel then
        duel = nil
        return true
    end
end)

-- Your own challenge (/duel, the unit menu) and saying no to one.
On("ADDON_LOADED", function()
    if arg1 ~= "FURAS" then return end
    local function Asked() DuelAsked() F.UpdateState() end
    if StartDuel then StartDuel = F.Wrap("StartDuel", StartDuel, Asked) end
    if StartDuelUnit then StartDuelUnit = F.Wrap("StartDuelUnit", StartDuelUnit, Asked) end
    if CancelDuel then CancelDuel = F.Wrap("CancelDuel", CancelDuel, function() duel = nil F.UpdateState() end) end
end)

---------------------------------------------------------------------------
-- Battlegrounds and arenas
---------------------------------------------------------------------------

On("PLAYER_ENTERING_WORLD", function() -- a new zone: a duel or a battleground start is over
    duel, bgPrepEnds = nil, nil
    return true
end)

-- "The battle for Warsong Gulch begins in 1 minute.", "Let the battle for Warsong Gulch begin!",
-- "The Battle for Arathi Basin has begun!", "1 minute until the battle for Alterac Valley begins."
local BG_STARTED = { "begin!", "begun" }
local BG_STARTING = { "begins in", "will begin in", "until the battle" }
On("CHAT_MSG_BG_SYSTEM_NEUTRAL", function()
    if not arg1 then return end
    if HasAny(arg1, BG_STARTED) then
        bgPrepEnds = nil
        return true
    elseif HasAny(arg1, BG_STARTING) then
        bgPrepEnds = bgPrepEnds or GetTime() + BG_PREP_TIME
        return true
    end
end)

-- "Name captured the Horde flag!"
local function FlagCaptured()
    local me = UnitName("player")
    if arg1 and me and string.find(arg1, me .. " captured the ", 1, true) == 1 then F.Trigger("victory") end
end
On("CHAT_MSG_BG_SYSTEM_ALLIANCE", FlagCaptured)
On("CHAT_MSG_BG_SYSTEM_HORDE", FlagCaptured)

On("CHAT_MSG_COMBAT_HONOR_GAIN", function()
    if arg1 and string.find(arg1, HONOR_KILL) then F.Trigger("honor_kill") end
end)

-- Splits text at each `delimiter` (one character).
local function Split(text, delimiter)
    local parts, start = {}, 1
    while true do
        local at = string.find(text, delimiter, start, true)
        if not at then
            table.insert(parts, string.sub(text, start))
            return parts
        end
        table.insert(parts, string.sub(text, start, at - 1))
        start = at + 1
    end
end

-- In an OctoWoW arena the scoreboard comes from the server as "...;winning team;...;players",
-- players "name|team|...:name|team|...". Whether you won, or nil when it cannot be told.
local function ArenaWon()
    local fields = Split(WorldStateScoreFrame.arenaData, ";")
    local me = UnitName("player")
    local players = Split(fields[4] or "", ":")
    for i = 1, table.getn(players) do
        local data = Split(players[i], "|")
        if data[1] == me then return data[2] == fields[2] end
    end
end

-- The scoreboard updates now and then; once it has a winner, that is shown once.
On("UPDATE_BATTLEFIELD_SCORE", function()
    local winner = GetBattlefieldWinner() -- 0 = Horde, 1 = Alliance; nil while it goes on
    if winner == nil then
        resultShown = false
        return
    end
    if resultShown then return end
    local won
    if WorldStateScoreFrame and WorldStateScoreFrame.arenaData then
        local ok, result = pcall(ArenaWon)
        if not ok or result == nil then return end -- try again with the next update
        won = result
    else
        won = winner == (UnitFactionGroup("player") == "Alliance" and 1 or 0)
    end
    resultShown = true
    F.Trigger(won and "victory" or "defeat")
end)
