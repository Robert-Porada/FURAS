-- Emotes: states you pick yourself from a ring of bubbles around your own cat (the button in the
-- frame's top-right corner, Display.lua). Only the cat plays them, not your character; the party
-- sees them like any other state. See Core.lua for how the files work together.

local F = FURAS
local Test, OneTime, DEGREE = F.Test, F.OneTime, F.DEGREE
local frame = F.frame

-- In the order of the ring, clockwise from the bottom left, PER_PAGE on a page: { state, label }.
-- The build reads this list too (tools/bubbles.py draws a bubble for each).
local EMOTES = {
    { "emote_thumbs_up", "Thumbs up" },
    { "emote_thumbs_down", "Thumbs down" },
    { "emote_heart", "Heart" },
    { "emote_joy", "Tears of joy" },
    { "emote_cry", "Crying" },
    { "emote_angry", "Angry" },
    { "emote_facepalm", "Facepalm" },

    { "wave", "Wave" },
    { "dance", "Dance" },
    { "emote_shock", "Shocked" },
    { "emote_confused", "Confused" },
    { "emote_please", "Please" },
    { "emote_sad", "Sad" },
    { "emote_sleep", "Sleeping" },

    { "emote_blush", "Blushing" },
    { "emote_flirt", "Flirty" },
    { "emote_neutral", "Unimpressed" },
    { "emote_sick", "Sick" },
    { "emote_cool", "Cool" },
    { "emote_money", "Money" },
}
F.emotes = EMOTES -- for the tests
local PER_PAGE = 7
local PAGES = math.ceil(table.getn(EMOTES) / PER_PAGE)

---------------------------------------------------------------------------
-- States
---------------------------------------------------------------------------

-- /sleep (state "asleep") lasts until you move or something else shows for a while; the bubble with
-- the same picture ("emote_sleep") is an emote like the others.
local asleep = false
local askedAt          -- when the state was last asked for: it is not while something else shows
local sleepX, sleepY   -- your place on the map where the cat fell asleep; nil = not read yet
local otherMap = false -- the map may show another zone, and places are read from the one it shows

-- Your place on the map changed. Dungeons without a map give 0, 0 everywhere: there only another
-- state wakes the cat. Never hook the movement keys' functions for this: the client lets only its
-- own interface call them, so the player could not walk.
local function Moved()
    if WorldMapFrame:IsVisible() then otherMap = true return false end
    if otherMap then SetMapToCurrentZone() otherMap = false end
    local x, y = GetPlayerMapPosition("player")
    if not sleepX then sleepX, sleepY = x, y end
    return x ~= sleepX or y ~= sleepY
end

local function Asleep()
    if asleep and (GetTime() - askedAt > 2 or Moved()) then asleep = false end
    askedAt = GetTime()
    return asleep
end

for i = 1, table.getn(EMOTES) do
    local key, label = EMOTES[i][1], EMOTES[i][2]
    if not F.states[key] then Test(key, label, OneTime(key)) end
end
Test("asleep", "Asleep", Asleep)

-- A new emote takes the place of the one on screen.
local function StopEmotes()
    for i = 1, table.getn(EMOTES) do F.eventEnds[EMOTES[i][1]] = nil end
    asleep = false
end

function F.PlayEmote(key)
    StopEmotes()
    F.Trigger(key)
end

function F.FallAsleep()
    StopEmotes()
    asleep, askedAt = true, GetTime()
    sleepX, otherMap = nil, true
    F.UpdateState()
end

F.On("PLAYER_ENTERING_WORLD", function() asleep = false return true end) -- a loading screen: you are elsewhere

---------------------------------------------------------------------------
-- The ring of bubbles
---------------------------------------------------------------------------

local BUBBLE, MIN_BUBBLE, MAX_BUBBLE = 0.37, 36, 70 -- a bubble's width: share of the cat's size, limits
local RING = 0.76      -- the ring's radius as a share of the cat's size, or more if they don't fit
local SPACE = 1.09     -- from one bubble's middle to the next, in bubbles: they never touch
local LEAVE = 1.5      -- the mouse this many bubbles away from the ring closes it
local HOVER = 1.15     -- the bubble under the mouse grows, still without touching the next ones
local DIMMED = 0.35    -- opacity of an arrow with no page to go to

local ring             -- made when first opened
local bubbles = {}     -- PER_PAGE emotes, then the left and the right arrow
local page = 1
local width            -- of a bubble
local ringX, ringY     -- the ring's middle on screen
local reach            -- how far from it the mouse may go
local catX, catY, catSize -- the cat's place and size when the ring opened

-- An arrow on the first or last page: dimmed, and it no longer grows under the mouse. It stays
-- there, so a click too many does not go through to the game.
local function Dim(arrow, dimmed)
    arrow.dimmed = dimmed
    arrow:SetAlpha(dimmed and DIMMED or 1)
    if dimmed then arrow.Resize(1) end
end

local function ShowPage()
    for i = 1, PER_PAGE do
        local emote = EMOTES[(page - 1) * PER_PAGE + i]
        bubbles[i].emote = emote and emote[1]
        if emote then
            F.IconImage(bubbles[i].texture, "bubble_" .. emote[1])
            bubbles[i]:Show()
        else
            bubbles[i]:Hide()
        end
    end
    Dim(bubbles[PER_PAGE + 1], page == 1)
    Dim(bubbles[PER_PAGE + 2], page == PAGES)
end

-- The bubbles stand on an arc over the cat, from one arrow to the other; the arrows' bottom edge is
-- the cat's, as many players keep the cat at the bottom of the screen.
local function Layout()
    catX, catY, catSize = frame:GetLeft(), frame:GetTop(), frame:GetWidth()
    width = F.Clamp(math.floor(catSize * BUBBLE), MIN_BUBBLE, MAX_BUBBLE)
    local count = table.getn(bubbles)
    local radius, last, step = catSize * RING
    while true do
        last = math.acos((width - catSize) / 2 / radius) / DEGREE -- the arrow's angle from the top
        step = 2 * last / (count - 1)
        if 2 * radius * math.sin(step / 2 * DEGREE) >= width * SPACE then break end
        radius = radius + 1
    end
    -- The whole ring stays on the screen.
    local edge = radius + width / 2
    ringX = F.Clamp(catX + catSize / 2, edge, UIParent:GetWidth() - edge)
    ringY = math.min(catY - catSize / 2, UIParent:GetHeight() - edge)
    -- A big cat by the edge of the screen can have its corners, and the button, outside the ring.
    local cornerX = math.abs(catX + catSize / 2 - ringX) + catSize / 2
    local cornerY = math.abs(catY - catSize / 2 - ringY) + catSize / 2
    reach = math.max(edge, math.sqrt(cornerX * cornerX + cornerY * cornerY)) + LEAVE * width
    for i = 1, count do
        -- the left arrow, the emotes, the right arrow
        local place = i <= PER_PAGE and i or i == count and count - 1 or 0
        local angle = (place * step - last) * DEGREE
        local bubble = bubbles[i]
        bubble:SetWidth(width)
        bubble:SetHeight(width)
        bubble:SetHitRectInsets(width * 0.12, width * 0.12, width * 0.12, width * 0.12) -- corners of
                                        -- neighbours overlap otherwise
        bubble:ClearAllPoints()
        bubble:SetPoint("CENTER", UIParent, "BOTTOMLEFT", ringX + radius * math.sin(angle),
            ringY + radius * math.cos(angle))
    end
end

local function NewBubble(onClick)
    local bubble = CreateFrame("Button", nil, ring)
    bubble.texture = bubble:CreateTexture(nil, "ARTWORK")
    bubble.texture:SetAllPoints(bubble)
    -- Never change its frame level here: when a frame hides under the mouse, the client runs OnLeave
    -- before taking the frame off its level, and one that moved to another level stays on the screen.
    function bubble.Resize(scale)
        bubble:SetWidth(width * scale)
        bubble:SetHeight(width * scale)
    end
    bubble:SetScript("OnEnter", function()
        if not bubble.dimmed then bubble.Resize(HOVER) end
    end)
    bubble:SetScript("OnLeave", function() bubble.Resize(1) end)
    bubble:SetScript("OnClick", onClick)
    table.insert(bubbles, bubble)
    return bubble
end

local function Turn(by)
    return function()
        page = F.Clamp(page + by, 1, PAGES)
        ShowPage()
    end
end

local function Build()
    ring = CreateFrame("Frame", "FurasEmotes", UIParent)
    ring:SetWidth(1)
    ring:SetHeight(1)
    ring:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    ring:SetFrameStrata("HIGH") -- above the party's cats
    ring:Hide()
    tinsert(UISpecialFrames, "FurasEmotes") -- Escape closes it
    ring:SetScript("OnShow", function() F.EmotesOpen(true) end)
    ring:SetScript("OnHide", function() F.EmotesOpen(false) end)
    for i = 1, PER_PAGE do
        NewBubble(function()
            local key = this.emote
            ring:Hide()
            F.PlayEmote(key)
        end)
    end
    local left, right = NewBubble(Turn(-1)), NewBubble(Turn(1))
    F.IconImage(left.texture, "bubble_arrow")
    F.IconImage(right.texture, "bubble_arrow")
    left.texture:SetTexCoord(1, 0, 0, 1) -- the arrow's picture points right
    -- It closes when the mouse goes away, and when the cat moves, changes size or hides.
    ring:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        x, y = x / scale - ringX, y / scale - ringY
        if x * x + y * y > reach * reach or not frame:IsVisible() or frame:GetLeft() ~= catX
            or frame:GetTop() ~= catY or frame:GetWidth() ~= catSize then
            ring:Hide()
        end
    end)
end

-- The button in the cat's corner: always opens on the first page.
function F.ToggleEmotes()
    if not ring then Build() end
    if ring:IsShown() then
        ring:Hide()
        return
    end
    page = 1
    Layout()
    ShowPage()
    ring:Show()
end
