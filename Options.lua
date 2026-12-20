-- The settings menu: a window opened by the gear in the frame's bottom-left corner
-- (Display.lua) or /furas config, built the first time it opens, and a window for each group
-- of states (and the idle animations) and for the party cats, built the first time its button
-- is clicked. The settings and their defaults are in Config.lua; every change works at once. See
-- Core.lua for how the files work together.

local F = FURAS

local window          -- the main window
local building        -- the window whose controls are being made
local bottom = 0      -- y of its lowest control so far, for its height
local refreshers = {} -- each shows its setting's saved value on its control
local refreshing = false -- the refreshers are at work: controls changing now change no setting
local groupWindows = {} -- group index -> its window, once built
local groups          -- the groups of states (Groups below), made when the menu first opens

local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end
local function Seconds(v) return v .. " s" end
local function Pixels(v) return math.floor(v + 0.5) .. " px" end
local function OnOff(v) return v and "on" or "off" end

-- After a setting changes: the frame (size, opacity, lock, shown) and the state (thresholds,
-- states switched off).
local function Changed()
    F.ApplyLayout()
    F.UpdateState()
    F.RefreshPictures()
end

local function Refresh()
    refreshing = true
    for i = 1, table.getn(refreshers) do refreshers[i]() end
    refreshing = false
end

local function Place(region, x, y)
    region:SetPoint("TOPLEFT", building, "TOPLEFT", x, y)
    if y < bottom then bottom = y end
end

-- A movable dialog window with a title and a close button; Escape closes it.
local function NewWindow(name, title, width)
    local w = CreateFrame("Frame", name, UIParent)
    w:SetWidth(width)
    w:SetFrameStrata("DIALOG")
    w:SetClampedToScreen(true) -- a group's window opens right of the menu, maybe past the edge
    w:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                    tile = true, tileSize = 32, edgeSize = 32,
                    insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    w:EnableMouse(true)
    w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function() this:StartMoving() end)
    w:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
    tinsert(UISpecialFrames, name)
    local close = CreateFrame("Button", name .. "Close", w, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", w, "TOPRIGHT", -6, -6)
    local text = w:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    text:SetPoint("TOP", w, "TOP", 0, -20)
    text:SetText(title)
    building, bottom = w, 0
    return w
end

-- "(?)" right of `anchor`, explaining the option in a tooltip.
local function Help(name, anchor, title, text)
    local help = CreateFrame("Frame", name, building)
    help:SetWidth(22)
    help:SetHeight(16)
    help:SetPoint("LEFT", anchor, "RIGHT", 2, 0)
    -- Above the other controls: the 1.12 check boxes take the mouse up to 100 px right of the
    -- box (their label) and the sliders 10 px above them, which covers the "(?)".
    help:SetFrameLevel(building:GetFrameLevel() + 5)
    help:EnableMouse(true)
    local mark = help:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mark:SetAllPoints(help)
    mark:SetText("(?)")
    help:SetScript("OnEnter", function()
        GameTooltip:SetOwner(help, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(text, 1, 1, 1, 1)
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return help
end

local function Header(text, x, y)
    local header = building:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetText(text)
    Place(header, x, y)
    return header
end

-- A check box; returns its label.
local function CheckBox(name, label, x, y, get, set)
    local box = CreateFrame("CheckButton", name, building, "OptionsCheckButtonTemplate")
    box:SetWidth(26)
    box:SetHeight(26)
    Place(box, x, y)
    local text = getglobal(name .. "Text")
    text:SetText(label)
    box:SetScript("OnClick", function() set(this:GetChecked() and true or false) end)
    table.insert(refreshers, function() box:SetChecked(get() and 1 or 0) end)
    return text
end

-- A check box for an on/off setting in FurasConfig.
local function Setting(key, label, x, y, help)
    local text = CheckBox("FurasOption_" .. key, label, x, y,
        function() return FurasConfig[key] end,
        function(on) FurasConfig[key] = on; Changed() end)
    Help("FurasOption_" .. key .. "Help", text, label, help .. "\n\nDefault: " .. OnOff(FURAS_DEFAULTS[key]) .. ".")
end

-- A slider for a number from min to max in steps of `step`; get() reads the number, set(value)
-- saves it. A change shows at once on the other controls too (the party cats' size in pixels
-- follows your own cat's size).
local function NumberSlider(name, label, x, y, min, max, step, format, get, set, help)
    local slider = CreateFrame("Slider", name, building, "OptionsSliderTemplate")
    slider:SetWidth(180)
    Place(slider, x, y)
    slider:SetValueStep(step)
    slider:SetMinMaxValues(min, max)
    local text, low, high = getglobal(name .. "Text"), getglobal(name .. "Low"), getglobal(name .. "High")
    local perUnit = math.floor(1 / step + 0.5) -- dividing by it keeps 0.3 exactly 0.3 (not 6 * 0.05)
    slider:SetScript("OnValueChanged", function()
        local value = math.floor(this:GetValue() * perUnit + 0.5) / perUnit
        text:SetText(label .. ": " .. format(value))
        if refreshing or get() == value then return end
        set(value)
        Changed()
        Refresh()
    end)
    -- Dragging moves several steps per pixel (Size: ~2.6 px), the mouse wheel one step.
    slider:EnableMouseWheel(true)
    slider:SetScript("OnMouseWheel", function() this:SetValue(this:GetValue() + arg1 * step) end)
    table.insert(refreshers, function()
        low:SetText(format(min))
        high:SetText(format(max))
        slider:SetValue(get())
        text:SetText(label .. ": " .. format(get()))
    end)
    Help(name .. "Help", text, label, help)
end

-- A slider for a number in FurasConfig, from min to max in steps of `step`.
local function Slider(key, label, x, y, min, max, step, format, help)
    NumberSlider("FurasOption_" .. key, label, x, y, min, max, step, format,
        function() return FurasConfig[key] end, function(value) FurasConfig[key] = value end,
        help .. "\n\nDefault: " .. format(FURAS_DEFAULTS[key]) .. ".")
end

local function Button(name, label, x, y, width, onClick)
    local button = CreateFrame("Button", name, building, "UIPanelButtonTemplate")
    button:SetWidth(width)
    button:SetHeight(22)
    Place(button, x, y)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

---------------------------------------------------------------------------
-- Groups of states and the idle animations
---------------------------------------------------------------------------

-- Each group: its title and rows - a header (a string), or a check box for some states
-- ({ "label", "key", "key", ... }; the label shows in the menu, Test shows the first key).
-- Within a group, the order of priority (Main.lua). Every state but idle is in one group. Made
-- only when the menu opens, so the tables take no memory before.
local function Groups() return {
    { "General & events", {
        { "Ghost", "ghost" }, { "Dead", "dead" }, { "Level up", "levelup" }, { "Petting", "pet" },
        { "Roll won", "roll_won" }, { "Roll lost", "roll_lost" },
        { "Auction sold", "auction_sold" }, { "Casting", "casting" }, { "Bags full", "bags_full" },
        { "Whisper", "whisper" }, { "Typing", "typing" }, { "Low HP", "lowhp" }, { "AFK", "afk" },
        { "Broken gear", "broken_gear" } } },
    { "Loss of control & debuffs", {
        { "Knocked down", "knockdown" }, { "Stunned", "stun" }, { "Frozen", "frozen" }, { "Asleep", "sleep" },
        { "Polymorphed", "polymorph" }, { "Charmed", "charmed" }, { "Feared", "fear" }, { "Silenced", "silence" },
        { "Drowning", "underwater_3" }, { "Out of breath", "underwater_2" }, { "Underwater", "underwater_1" },
        { "Rooted", "rooted" }, { "Disarmed", "disarmed" }, { "Burning", "burning" },
        { "Health drained", "drained" }, { "Mana drained", "drained_mana" }, { "Bleeding", "bleeding" },
        { "Cursed", "curse" }, { "Magic", "magic" }, { "Diseased", "disease" }, { "Poisoned", "poison" } } },
    { "Combat", {
        { "Mounted combat", "mounted_combat" }, { "Low HP combat", "combat_lowhp" },
        { "Mage combat", "combat_mage" }, { "Priest combat", "combat_priest" }, { "Druid combat", "combat_druid" },
        { "Rogue combat", "combat_rogue" }, { "Shaman combat", "combat_shaman" },
        { "Warlock combat", "combat_warlock" }, { "Paladin combat", "combat_paladin" },
        { "Warrior combat", "combat_warrior" }, { "Hunter combat", "combat_hunter" },
        { "Combat (other)", "combat" }, { "Boss target", "boss_target" } } },
    { "Class abilities", {
        "Mage", { "Blink", "blink" }, { "Icicles", "icicles" }, { "Pyroblast", "pyroblast" },
        { "Evocation", "evocation" }, { "Arcane Power", "arcane_power" },
        "Priest", { "Ascendance", "ascendance" }, { "Power Word: Shield", "power_shield" },
        { "Shadowform", "shadowform" },
        "Druid", { "Tree of Life", "tree_of_life" }, { "Moonkin Form", "moonkin" }, { "Cat Form", "cat_form" },
        { "Bear Form", "bear_form" },
        "Rogue", { "Poisoning", "poisoning" }, { "Cold Blood", "cold_blood" },
        { "Adrenaline Rush", "adrenaline_rush" }, { "Slice and Dice", "slice_and_dice" },
        "Shaman", { "Totem", "totem" }, { "Spirit Link", "spirit_link" }, { "Chain Lightning", "chain_lightning" },
        { "Stormstrike", "stormstrike" }, { "Ghost Wolf", "ghost_wolf" },
        "Warlock", { "Dark Harvest", "dark_harvest" }, { "Rain of Fire", "rain_of_fire" },
        { "Ritual of Summoning", "ritual_summoning" }, { "Summon Demon", "summon_demon" },
        { "Power Overwhelming", "power_overwhelming" },
        "Paladin", { "Holy Shock", "holy_shock" }, { "Judgement", "judgement" },
        { "Divine Shield", "divine_shield" }, { "Holy Shield", "holy_shield" },
        { "Seal of Command", "seal_of_command" },
        "Warrior", { "Charge", "charge" }, { "Mortal Strike", "mortal_strike" }, { "Shout", "shout" },
        { "Shield Wall", "shield_wall" },
        "Hunter", { "Trap", "trap" }, { "Aimed Shot", "aimed_shot" }, { "Feign Death", "feign_death" },
        { "Bestial Wrath", "bestial_wrath" }, { "Feed Pet", "feed_pet" },
        "Several classes", { "Healing", "healing" }, { "Resurrecting", "resurrecting" }, { "Fury", "fury" },
        { "Stealth", "stealth" }, { "Running", "running" } } },
    { "Racials", {
        { "War Stomp", "war_stomp" }, { "Escape Artist", "escape_artist" }, { "Exit Strategy", "exit_strategy" },
        { "Stoneform", "stoneform" }, { "Perception", "perception" }, { "Shadowmeld", "shadowmeld" },
        { "Meditation", "meditation" }, { "Cannibalize", "cannibalize" },
        { "Plainsrunning", "plainsrunning_1", "plainsrunning_2", "plainsrunning_3" } } },
    { "Professions", {
        { "Herbalism", "herbalism" }, { "Mining", "mining" }, { "Woodcutting", "woodcutting" },
        { "Skinning", "skinning" }, { "Fishing", "fishing" }, { "Fish caught", "fish_caught" },
        { "Fish got away", "fish_escaped" }, { "Gardening", "gardening" }, { "Camp", "camp" },
        { "First aid", "first_aid" }, { "Cooking", "cooking" }, { "Alchemy", "alchemy" },
        { "Blacksmithing", "blacksmithing" }, { "Smelting", "smelting" }, { "Engineering", "engineering" },
        { "Sewing", "sewing" }, { "Enchanting", "enchanting" }, { "Jewelcrafting", "jewelcrafting" },
        { "Whittling", "whittling" }, { "Skill up", "skill_up" } } },
    { "PvP", {
        { "Get ready", "pvp_prep" }, { "Duel", "duel" },
        { "Flag carrier", "flag_carrier_red", "flag_carrier_blue", "flag_carrier_purple" },
        { "Berserking", "berserk" }, { "Honor kill", "honor_kill" }, { "Victory", "victory" },
        { "Defeat", "defeat" } } },
    { "Travel & rest", {
        { "Flying", "taxi" }, { "Mounted", "mounted" }, { "Hearthstone", "hearthstone" },
        { "Eating", "eating" }, { "Eating the Mana Orange", "eating_orange" }, { "Drinking", "drinking" },
        { "Resting", "resting" } } },
    { "Windows", {
        { "Auction house", "auction" }, { "Bank", "bank" }, { "Mail", "mail" }, { "Talking to NPCs", "npc_talk" } } },
    { "Emotes", {
        { "Dance", "dance" }, { "Wave", "wave" }, { "Thumbs up", "emote_thumbs_up" },
        { "Thumbs down", "emote_thumbs_down" }, { "Heart", "emote_heart" }, { "Tears of joy", "emote_joy" },
        { "Crying", "emote_cry" }, { "Angry", "emote_angry" }, { "Facepalm", "emote_facepalm" },
        { "Shocked", "emote_shock" }, { "Confused", "emote_confused" }, { "Please", "emote_please" },
        { "Sad", "emote_sad" }, { "Blushing", "emote_blush" }, { "Flirty", "emote_flirt" },
        { "Unimpressed", "emote_neutral" }, { "Sick", "emote_sick" }, { "Cool", "emote_cool" },
        { "Money", "emote_money" }, { "Sleeping", "emote_sleep", "asleep" } } },
} end
F.StateGroups = Groups -- for the tests

-- Rows of the idle animations window: each variant and scene that can be switched off
-- (Animations.lua `name`), state by state in alphabetical order, each name once, with the state
-- it plays in (key) and the first of its name (picked), for Test.
local function AnimationRows()
    local keys = {}
    for key, animation in pairs(FURAS_ANIMATIONS) do
        if animation.variants or animation.scenes then table.insert(keys, key) end
    end
    table.sort(keys)
    local rows, seen = {}, {}
    for _, key in ipairs(keys) do
        local animation = FURAS_ANIMATIONS[key]
        for _, list in ipairs({ animation.variants or {}, animation.scenes or {} }) do
            for i = 1, table.getn(list) do
                local name = list[i].name
                if name and not seen[name] then
                    seen[name] = true
                    table.insert(rows, { name, animation = name, key = key, picked = list[i] })
                end
            end
        end
    end
    return rows
end

-- Test: shows a state for a few seconds, or plays an animation in its state (idle, taxi) until
-- it ends (Display.lua then ends the preview).
local function Preview(row)
    if not row.picked then
        F.PreviewState(row[2])
        return
    end
    F.PreviewState(row.key, 3600)
    F.cat.PlayAnimation(row.picked)
end

-- A row's switch: on when none of its states (or its animation) is switched off. `party`: its
-- switch for the party's cats (FurasConfig.partyStatesOff).
local function RowOn(row, party)
    if row.animation then return not FurasConfig.animationsOff[row.animation] end
    local off = party and FurasConfig.partyStatesOff or FurasConfig.statesOff
    for i = 2, table.getn(row) do
        if off[row[i]] then return false end
    end
    return true
end

local function SetRow(row, on, party)
    if row.animation then
        FurasConfig.animationsOff[row.animation] = not on or nil
        return
    end
    local off = party and FurasConfig.partyStatesOff or FurasConfig.statesOff
    for i = 2, table.getn(row) do off[row[i]] = not on or nil end
end

-- "All": on when every row of the group is on.
local function AllOn(rows, party)
    for i = 1, table.getn(rows) do
        if type(rows[i]) == "table" and not RowOn(rows[i], party) then return false end
    end
    return true
end

local function SetAll(rows, on, party)
    for i = 1, table.getn(rows) do
        if type(rows[i]) == "table" then SetRow(rows[i], on, party) end
    end
    Changed()
    Refresh()
end

local ROWS_PER_COLUMN = 20
local COLUMN_WIDTH = 230
local PARTY_X = 216 -- in a group of states: the party's check box, right in each column; left of
                    -- it, the 1.12 check box takes the mouse 100 px right of the box (its label)

-- The window of one group: "All" at the top, then its rows in columns, each with a Test button
-- that shows the state for a few seconds (or plays the animation). A group of states (`party`)
-- also has a check box for the party's cats on each row, and its own "All".
local function BuildGroup(index, title, rows, party)
    local name = "FurasOptionsGroup" .. index
    local w = NewWindow(name, title, 100)
    CheckBox(name .. "All", "All", 20, -44, function() return AllOn(rows) end,
        function(on) SetAll(rows, on) end)
    local width = COLUMN_WIDTH
    if party then
        width = COLUMN_WIDTH + 30
        local text = CheckBox(name .. "PartyAll", "Party", 20 + PARTY_X, -44,
            function() return AllOn(rows, true) end, function(on) SetAll(rows, on, true) end)
        Help(name .. "PartyHelp", text, "Party", "The check boxes on the right: whether party"
            .. " members' cats show these states. One switched off shows as idle on their cats."
            .. " The ones on the left are only for your own cat: your party still sees every"
            .. " state of it.\n\nDefault: all on.")
    end
    local column, line = 0, 0
    for i = 1, table.getn(rows) do
        local row = rows[i]
        -- a header never ends a column
        if line == ROWS_PER_COLUMN or (type(row) == "string" and line == ROWS_PER_COLUMN - 1) then
            column, line = column + 1, 0
        end
        local x, y = 20 + column * width, -76 - 24 * line
        if type(row) == "string" then
            Header(row, x + 4, y - 6)
        else
            Button(name .. "Test" .. i, "Test", x, y - 2, 44, function() Preview(row) end)
            CheckBox(name .. "Row" .. i, row[1], x + 48, y, function() return RowOn(row) end,
                function(on) SetRow(row, on); Changed(); Refresh() end)
            if party then
                CheckBox(name .. "Party" .. i, "", x + PARTY_X, y, function() return RowOn(row, true) end,
                    function(on) SetRow(row, on, true); Changed(); Refresh() end)
            end
        end
        line = line + 1
    end
    w:SetWidth(30 + (column + 1) * width + (party and 50 or 0)) -- room for "Party" and its (?)
    return w
end

---------------------------------------------------------------------------
-- Party cats
---------------------------------------------------------------------------

-- The party cats' window: who sees whom, their size (a share of your own cat's, pixels in
-- brackets), opacity, Move with my cat, Test, their place, and each party member's cat on or off.
local function BuildParty()
    local w = NewWindow("FurasOptionsParty", "Party cats", 440)
    w:SetScript("OnHide", function()
        F.PartySamples(false)
        FurasOptionsPartyTest:SetText("Test")
    end)
    local intro = "Party members who also have FURAS see each other's cats. FURAS tells your party"
        .. " (and only your party) the name of the state your cat shows."
    Setting("hideParty", "Hide party members", 20, -44, "Hides party members' cats. They still"
        .. " see yours.\n\n" .. intro)
    Setting("hideFromParty", "Hide me from party members", 20, -70, "Your party doesn't see your"
        .. " cat. You still see theirs.\n\n" .. intro)
    local function PartySize(v) return Percent(v) .. " (" .. Pixels(F.PartyCatSize(v)) .. ")" end
    local T = FURAS_TUNING
    NumberSlider("FurasOption_partySize", "Size", 28, -122,
        T.partyMinSize, T.partyMaxSize, 0.01, PartySize,
        function() return FurasConfig.partySize end, function(value) FurasConfig.partySize = value end,
        "Size of party members' cats as a share of your own cat's size, so they grow and shrink"
        .. " with it; in brackets, in pixels. At most " .. Pixels(T.maxSize) .. ", and less on a"
        .. " narrow screen, so a row of four fits.\n\nDefault: " .. Percent(FURAS_DEFAULTS.partySize) .. ".")
    Slider("partyOpacity", "Opacity", 28, -178, 0.2, 1, 0.05, Percent, "How see-through party"
        .. " members' cats are, apart from your own cat's opacity.")
    Setting("partyFollow", "Move with my cat", 232, -118, "Party members' cats you dragged move"
        .. " with your cat and keep their place next to it. Off: they stay where you put them on"
        .. " the screen. Cats you haven't dragged always stand in a row next to your cat.")
    local test = Button("FurasOptionsPartyTest", "Test", 232, -170, 90, function()
        local on = this:GetText() == "Test"
        F.PartySamples(on)
        this:SetText(on and "Stop" or "Test")
    end)
    Help("FurasOptionsPartyTestHelp", test, "Test", "Shows example cats until you click again or"
        .. " close this window, so you can see their size and opacity without a party. Party"
        .. " members' cats stand in a row next to your cat, on the side with more room. Drag one"
        .. " to move it. They are locked with Lock the frame; the lock in a cat's bottom-left"
        .. " corner (shown while the mouse is over the cat) locks or unlocks that one alone. FURAS"
        .. " remembers each one's place by name.")
    Button("FurasOptionsPartyReset", "Reset positions", 232, -196, 130, function()
        F.ResetPartyPosition()
        Changed()
    end)

    local header = Header("Party members", 24, -232)
    Help("FurasOptionsPartyPeopleHelp", header, "Party members", "Party members whose FURAS shows"
        .. " their cat. Untick one to hide their cat; FURAS remembers it by name.")
    local nobody = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Place(nobody, 28, -254)
    nobody:SetText("No one in your party shows a FURAS cat right now.")
    for i = 1, 4 do
        local index = i
        local box = "FurasOptionsPartyPerson" .. i
        local function Person() return F.PartyPeople()[index] end
        local text = CheckBox(box, "", 20, -250 - 24 * (i - 1),
            function() return Person() and not FurasConfig.partyOff[Person().name] end,
            function(on)
                if Person() then FurasConfig.partyOff[Person().name] = not on or nil end
                Changed()
            end)
        table.insert(refreshers, function()
            local person = Person()
            if not person then
                getglobal(box):Hide()
                if index == 1 then nobody:Show() end
                return
            end
            if index == 1 then nobody:Hide() end
            getglobal(box):Show()
            text:SetText(person.name)
            local color = F.ClassColor(person.class)
            if color then text:SetTextColor(color.r, color.g, color.b) end
        end)
    end
    return w
end

-- Opens a group's window (closing any other), or closes it when open.
local function ToggleGroup(index)
    local w = groupWindows[index]
    local open = w and w:IsVisible()
    for _, other in pairs(groupWindows) do other:Hide() end
    if open then return end
    if not w then
        local saved, savedBottom = building, bottom
        if index == 0 then
            w = BuildGroup(0, "Idle animations", AnimationRows())
        elseif index == "party" then
            w = BuildParty()
        else
            w = BuildGroup(index, groups[index][1], groups[index][2], true)
        end
        w:SetHeight(24 - bottom + 26)
        w:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, 0)
        w:Hide()
        groupWindows[index] = w
        building, bottom = saved, savedBottom
    end
    Refresh()
    w:Show()
end

---------------------------------------------------------------------------
-- The main window
---------------------------------------------------------------------------

local function Build()
    window = NewWindow("FurasOptions", "FURAS settings", 440)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    window:SetScript("OnHide", function() -- Escape or the close button: the group goes too
        for _, w in pairs(groupWindows) do w:Hide() end
    end)

    Header("Frame", 24, -48)
    Setting("shown", "Show the picture", 20, -64, "Shows or hides the picture. The same as /furas.")
    Setting("locked", "Lock the frame", 230, -64, "A locked frame can't be moved or resized, and clicks go"
        .. " through it, except on the head (petting) and on the gear in its corner. The same as /furas lock."
        .. " Party members' cats too; the lock in a party cat's corner then locks or unlocks that one"
        .. " alone.")
    Setting("hideInCombat", "Hide in combat", 20, -90, "Hides the picture while you are in combat,"
        .. " and party members' cats too. Your party still sees your cat.")
    Slider("size", "Size", 28, -142, FURAS_TUNING.minSize, FURAS_TUNING.maxSize, 1, Pixels,
        "Width and height of the picture. You can also drag the frame's bottom-right corner."
        .. " Dragging the slider jumps a few pixels at a time; the mouse wheel over it changes the"
        .. " size by 1 px.")
    Slider("opacity", "Opacity", 232, -142, 0.2, 1, 0.05, Percent, "How see-through the whole frame is."
        .. " States that are see-through on their own (ghost, Blink) get more see-through too.")
    Button("FurasOptionsReset", "Reset position", 24, -176, 130, function()
        F.ResetPosition()
        Changed()
        Refresh()
    end)
    Button("FurasOptionsPartyOpen", "Party cats", 226, -176, 190, function() ToggleGroup("party") end)

    Header("Behaviour", 24, -212)
    Slider("lowHealth", "Low health", 28, -248, 0.1, 0.6, 0.05, Percent, "Some states show when your"
        .. " health is low: Low HP, and Low HP combat while in combat. They show below this share of"
        .. " your health.")
    Slider("minShow", "Minimum state time", 232, -248, 0, 3, 0.25, Seconds, "Seconds a state stays on"
        .. " screen before a less important one may replace it, so short debuffs and instant spells"
        .. " don't flicker. More important states replace it at once.")
    Setting("blink", "Blinking", 20, -284, "The eyes close now and then, and a few times after a yawn"
        .. " or a popped gum bubble.")
    Setting("seasonal", "Seasonal look", 230, -284, "On holidays the cat wears something festive while"
        .. " idle or resting: Feast of Winter Veil, Lunar Festival, Love is in the Air, Noblegarden,"
        .. " Midsummer Fire Festival and Hallow's End. The dates follow your computer's clock.")

    local header = Header("States", 24, -322)
    Help("FurasOptionsStatesHelp", header, "States", "The picture changes with what your character is"
        .. " doing. Each button opens a group, where you can switch off a state (the next matching one"
        .. " shows instead) or the whole group, and see a state with Test. Idle animations play now"
        .. " and then while nothing else is going on.\n\nDefault: all on.")
    Button("FurasOptionsGroup0Open", "Idle animations", 24, -342, 190, function() ToggleGroup(0) end)
    groups = Groups()
    for i = 1, table.getn(groups) do
        local index = i
        Button("FurasOptionsGroup" .. i .. "Open", groups[i][1], math.mod(i, 2) == 1 and 226 or 24,
            -342 - 26 * math.floor(i / 2), 190, function() ToggleGroup(index) end)
    end

    Button("FurasOptionsDefaults", "Defaults", 24, bottom - 40, 130, function()
        F.ApplyDefaults(true) -- the position stays
        Changed()
        Refresh()
    end)
    window:SetHeight(24 - bottom + 22)
    window:Hide()
end

function F.ToggleOptions()
    if not window then Build() end
    if window:IsVisible() then
        window:Hide() -- its OnHide closes the group too
    else
        Refresh()
        window:Show()
    end
end

-- Shows settings changed elsewhere (/furas, /furas lock, /furas reset) on the open window.
function F.RefreshOptions()
    if window and window:IsVisible() then Refresh() end
end

