-- FURAS: shows a picture that follows what your character is doing.
-- Written for the 1.12 client (Lua 5.0): handlers use the globals `this`, `event` and `arg1`.
--
-- The addon is split into files (loaded in the order of FURAS.toc). The 1.12 client gives
-- files no private shared space, so they share the global table FURAS ("F" in each file):
--   Core.lua       shared helpers, events, the list of state tests, aura scanning
--   Picture.lua    a cat's picture in any frame: blinking, animation frames, variants
--   Effects.lua    its moving parts, squash and shake, particles, the quest symbol
--   Display.lua    your own cat's frame (moving, resizing, petting)
--   States.lua     detection of the basic states (combat, casting, windows, chat, water, ...)
--   Racials.lua    racial abilities (Shadowmeld, Stoneform, War Stomp, Plainsrunning, ...)
--   Classes.lua    class abilities (Arcane Power, Icicles, Pyroblast, ...) and class combat pictures
--   Debuffs.lua    detection of debuffs (stun, frozen, sleep, fear, roots, burning, curse, ...)
--   Professions.lua  gathering, profession windows, fishing, skill ups
--   PvP.lua        getting ready, duels, flags, battleground results, honorable kills
--   Items.lua      items you use (eating the Conjured Mana Orange)
--   Emotes.lua     emotes you pick from a ring of bubbles around your cat, /sleep
--   Party.lua      party cats: telling the party your cat's state, drawing theirs
--   Options.lua    the settings menu (gear in the frame's corner, /furas config)
--   Main.lua       the order of states, switching between them, /furas
-- A file adds a state with F.Test and listens to an event with F.On; Main.lua decides the order.

FURAS = {}
local F = FURAS

F.IMAGE_DIR = "Interface\\AddOns\\FURAS\\Images\\"

-- Some clients' math.sin takes degrees, others radians; this works with both.
local PI = 3.14159265
F.DEGREE = math.abs(math.sin(PI / 2) - 1) < 0.01 and PI / 180 or 1

function F.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("FURAS: " .. msg)
end

function F.RandomBetween(min, max)
    return min + math.random() * (max - min)
end

function F.Clamp(v, low, high)
    return math.max(low, math.min(high, v))
end

-- A class's colour (RAID_CLASS_COLORS, e.g. "MAGE"), or nil.
function F.ClassColor(class)
    return RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
end

function F.HasAny(text, list)
    for i = 1, table.getn(list) do
        if string.find(text, list[i], 1, true) then return true end
    end
    return false
end

-- Turns a client format string ("You won: %s|Hitem:%d:...") into a search pattern, so it works
-- in any language. With `capture`, the pattern captures each %s.
function F.FormatToPattern(format, capture)
    local pattern = string.gsub(format, "([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    pattern = string.gsub(pattern, "%%s", capture and "(.+)" or ".+")
    pattern = string.gsub(pattern, "%%d", "%%-?%%d+")
    return "^" .. pattern
end

-- Lua 5.0 keeps a function's extra arguments in the table `arg`, with their count in `arg.n`
-- (nils included); this turns a list of values into such a table.
local function Pack(...) return arg end

-- A game function FURAS hooks, wrapped so the hook changes nothing for the game or other
-- addons: the game function gets every argument and its results are passed back (DLLs may
-- add some), and `ours` runs with the same arguments before it (first = true) or after it.
-- An error in `ours` is printed once and never stops the game function.
function F.Wrap(name, original, ours, first)
    local reported = false
    local function RunOurs(args)
        local ok, err = pcall(ours, unpack(args, 1, args.n))
        if not ok and not reported then
            reported = true
            F.Print("error in the " .. name .. " hook: " .. tostring(err))
        end
    end
    return function(...)
        if first then RunOurs(arg) end
        local results = Pack(original(unpack(arg, 1, arg.n)))
        if not first then RunOurs(arg) end
        return unpack(results, 1, results.n)
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame", "FurasFrame", UIParent)
F.frame = frame

-- Event -> functions listening to it, in the order they were added.
local handlers = {}

-- Calls fn on every `event` (its arguments are in the globals arg1, arg2, ...). When fn returns
-- true, the state is checked again afterwards (Main.lua).
function F.On(name, fn)
    if not handlers[name] then
        handlers[name] = {}
        frame:RegisterEvent(name)
    end
    table.insert(handlers[name], fn)
end

-- Hidden frames still receive events, so this runs even while the picture is off.
frame:SetScript("OnEvent", function()
    local list = handlers[event]
    if not list then return end
    local changed = false
    for i = 1, table.getn(list) do
        if list[i]() then changed = true end
    end
    if changed then F.UpdateState() end
end)

---------------------------------------------------------------------------
-- States
---------------------------------------------------------------------------

-- State key -> { key, label, test }; the label shows when the state has no picture.
-- Main.lua puts them in order.
F.states = {}

function F.Test(key, label, test)
    F.states[key] = { key = key, label = label, test = test }
end

F.eventEnds = {} -- one-time event key -> GetTime() when it stops showing (F.Trigger sets it)
F.moments = {}   -- one-time event keys: on party cats, the same one again plays again

-- Test of a one-time event (Main.lua F.Trigger starts it).
function F.OneTime(key)
    F.moments[key] = true
    local eventEnds = F.eventEnds
    return function() return eventEnds[key] and eventEnds[key] > GetTime() end
end

-- Test of an aura kind (F.auras).
function F.Has(kind)
    return function() return F.auras[kind] end
end

---------------------------------------------------------------------------
-- Windows
---------------------------------------------------------------------------

-- A game window may go away without its closing event (a summon takes you away from the
-- mailbox), so the windows on screen are watched too: `closed` runs when the game's frame `name`
-- was shown and no longer is, and after every loading screen. The game's frames end the visit in
-- their OnHide; an addon with a window of its own (aux) takes that script away and may show and hide
-- the frame as it likes: then only the events count.
local windows = {}
function F.Window(name, closed)
    table.insert(windows, { name = name, closed = closed, shown = false })
end

-- Main.lua calls it twice a second.
function F.CheckWindows()
    for i = 1, table.getn(windows) do
        local w = windows[i]
        local window = getglobal(w.name)
        local shown = window and window:IsShown()
        if w.shown and not shown and window and window:GetScript("OnHide") then w.closed() end
        w.shown = shown
    end
end

F.On("PLAYER_ENTERING_WORLD", function()
    for i = 1, table.getn(windows) do windows[i].closed() end
    return true
end)

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------

-- What the player's buffs and debuffs mean right now: kind -> true (buffs: kind -> how many
-- buffs of that kind, e.g. the three stages of Plainsrunning). Kinds come from the rules below
-- and from the debuff type ("Curse", "Magic", "Disease", "Poison").
F.auras = {}

-- Rules that tell what an aura means, added by the detection files (F.BuffRule, F.DebuffRule):
--   icon(icon) -> kind, "shared" (an icon used by different effects: read the tooltip every
--                 time) or nil (this rule does not know it)
--   tooltip(lines, count) -> kind or false; lines[i] is the tooltip's text, false for an
--                 empty line
-- The first rule with an answer wins.
local buffRules, debuffRules = {}, {}
function F.BuffRule(rule) table.insert(buffRules, rule) end
function F.DebuffRule(rule) table.insert(debuffRules, rule) end

local tooltip = CreateFrame("GameTooltip", "FurasTooltip", nil, "GameTooltipTemplate")
local lines = {}

-- Reads a player aura's tooltip (method "SetUnitBuff" or "SetUnitDebuff") with the rules.
local function TooltipKind(rules, method, index)
    tooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    tooltip[method](tooltip, "player", index)
    local count = tooltip:NumLines()
    for line = 1, count do
        local fontString = getglobal("FurasTooltipTextLeft" .. line)
        lines[line] = fontString and fontString:GetText() or false
    end
    for i = 1, table.getn(rules) do
        local kind = rules[i].tooltip and rules[i].tooltip(lines, count)
        if kind then return kind end
    end
    return false
end

-- Aura icon -> kind, so each aura is read from its tooltip once per session, not on every
-- aura change (a raid has many buffs and auras change often in combat). Icons shared by
-- different effects are marked "shared" and read every time.
local function AuraKind(rules, known, method, index, icon)
    local kind = known[icon]
    if kind == nil then
        for i = 1, table.getn(rules) do
            if kind == nil and rules[i].icon then kind = rules[i].icon(icon) end
        end
        if kind == nil then kind = TooltipKind(rules, method, index) end
        known[icon] = kind
    end
    if kind == "shared" then return TooltipKind(rules, method, index) end
    return kind
end

local buffKinds, debuffKinds = {}, {}
function F.BuffKind(index, icon) return AuraKind(buffRules, buffKinds, "SetUnitBuff", index, icon) end
function F.DebuffKind(index, icon) return AuraKind(debuffRules, debuffKinds, "SetUnitDebuff", index, icon) end

local function ScanAuras()
    local auras = F.auras -- emptied and filled again, not made anew on every change
    for kind in pairs(auras) do auras[kind] = nil end
    local i = 1
    while true do
        local icon = UnitBuff("player", i)
        if not icon then break end
        local kind = F.BuffKind(i, icon)
        if kind then auras[kind] = (auras[kind] or 0) + 1 end
        i = i + 1
    end

    i = 1
    while true do
        local icon, _, kind = UnitDebuff("player", i)
        if not icon then break end
        if kind then auras[kind] = true end -- "Curse", "Magic", "Disease" or "Poison"
        local control = F.DebuffKind(i, icon)
        if control then auras[control] = true end
        i = i + 1
    end
end

F.On("PLAYER_ENTERING_WORLD", function() ScanAuras() return true end)
F.On("PLAYER_AURAS_CHANGED", function() ScanAuras() return true end)
