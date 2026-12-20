-- Your own cat's frame: moving, resizing, petting, the settings gear, the emote button. Its picture comes from
-- Picture.lua. See Core.lua for how the files work together.

local F = FURAS
local IMAGE_DIR = F.IMAGE_DIR

local MIN_SIZE, MAX_SIZE = FURAS_TUNING.minSize, FURAS_TUNING.maxSize
-- The frame's place until it is moved: its bottom-left corner near the bottom-left corner of the
-- screen, just above the default chat window (ChatFrame1 in FrameXML: at 32, 95 and 120 high,
-- with its tabs on top).
local HOME_X, HOME_Y = 32, 250

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local frame = F.frame
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:RegisterForDrag("LeftButton")
frame:Hide()

-- Shown only while the mouse is over an unlocked frame, so it can be found and dragged.
local background = frame:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints(frame)
background:SetTexture(0, 0, 0, 0.4)
background:Hide()

F.cat = F.NewCat(frame) -- your own cat

-- Shows Images/<image> on a texture, or a white square without it.
function F.IconImage(texture, image)
    if FURAS_IMAGES[image] then
        texture:SetTexture(IMAGE_DIR .. image)
    else
        texture:SetTexture(1, 1, 1, 0.6)
    end
end

-- A 16x16 icon in a corner of `parent` that takes the mouse; its picture starts hidden.
function F.CornerIcon(parent, kind, name, corner, image)
    local icon = CreateFrame(kind, name, parent)
    icon:SetWidth(16)
    icon:SetHeight(16)
    icon:SetPoint(corner, parent, corner, 0, 0)
    icon:EnableMouse(true)
    local iconTexture = icon:CreateTexture(nil, "OVERLAY")
    iconTexture:SetAllPoints(icon)
    if image then F.IconImage(iconTexture, image) end
    iconTexture:Hide()
    return icon, iconTexture
end

-- The top half of a cat's frame (the head): a click pets the cat (`OnPet`). It takes clicks
-- even when the frame is locked; the rest of a locked frame lets clicks through. Pressing and
-- dragging an unlocked frame moves it instead (the caller sets the drag scripts).
function F.PetArea(parent, name, OnPet)
    local area = CreateFrame("Frame", name, parent)
    area:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    area:SetPoint("BOTTOMRIGHT", parent, "RIGHT", 0, 0)
    area:EnableMouse(true)
    area:RegisterForDrag("LeftButton")
    local pressX, pressY
    area:SetScript("OnMouseDown", function()
        pressX, pressY = GetCursorPosition()
    end)
    area:SetScript("OnMouseUp", function()
        if not pressX then return end
        local x, y = GetCursorPosition()
        if math.abs(x - pressX) + math.abs(y - pressY) < 5 then OnPet() end
        pressX = nil
    end)
    return area
end

-- Your own cat is petted, by you (color nil: a white hand) or by a party member (Party.lua:
-- their class colour).
function F.PetOwnCat(color)
    F.cat.SetHand(color)
    F.Trigger("pet")
end

-- Resize grip in the bottom-right corner: it takes the mouse on any unlocked frame, but its
-- icon (Images/grip) shows only while the mouse is over the frame.
local grip, gripTexture = F.CornerIcon(frame, "Frame", nil, "BOTTOMRIGHT", "grip")

-- Settings gear in the bottom-left corner (Images/gear): it shows while the mouse is over
-- the frame, locked or not (on a locked frame: over the head or the gear), and a click opens the
-- menu (Options.lua).
local gear, gearTexture = F.CornerIcon(frame, "Button", "FurasGear", "BOTTOMLEFT", "gear")
gear:SetScript("OnClick", function() F.ToggleOptions() end)

-- Top half of the picture (the head): clicking it pets the character.
local petArea = F.PetArea(frame, "FurasPetArea", function() F.PetOwnCat(nil) end)

-- Emote button in the top-right corner (Images/emotes): it shows like the gear, and a click opens
-- the emotes (Emotes.lua). Above the head, which takes the mouse there too.
local emotes, emotesTexture = F.CornerIcon(frame, "Button", "FurasEmoteButton", "TOPRIGHT", "emotes")
emotes:SetFrameLevel(petArea:GetFrameLevel() + 1)
emotes:SetScript("OnClick", function() F.ToggleEmotes() end)

function F.ApplyLayout()
    frame:SetWidth(FurasConfig.size)
    frame:SetHeight(FurasConfig.size)
    frame:ClearAllPoints()
    if FurasConfig.x then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", FurasConfig.x, FurasConfig.y)
    else
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", HOME_X, HOME_Y)
    end

    frame:EnableMouse(not FurasConfig.locked)
    frame:SetAlpha(FurasConfig.opacity)
    background:Hide()
    gripTexture:Hide()
    gearTexture:Hide()
    emotesTexture:Hide()
    if FurasConfig.locked then
        grip:Hide()
    else
        grip:Show()
    end

    if FurasConfig.shown and not (FurasConfig.hideInCombat and F.inCombat) then
        frame:Show()
    else
        frame:Hide()
    end
    F.PartyLayout()
end

-- Your own cat's place: left and bottom edges, and size (Party.lua puts the party's cats next to it).
function F.OwnPlace()
    local size = FurasConfig.size
    if FurasConfig.x then return FurasConfig.x, FurasConfig.y - size, size end
    return HOME_X, HOME_Y, size
end

-- Settings missing from FurasConfig take their defaults (Config.lua); with `all`, every setting
-- but the position does (the menu's Defaults).
function F.ApplyDefaults(all)
    for k, v in pairs(FURAS_DEFAULTS) do
        if all or FurasConfig[k] == nil then FurasConfig[k] = v end
    end
    if all or not FurasConfig.animationsOff then FurasConfig.animationsOff = {} end
    if all or not FurasConfig.statesOff then FurasConfig.statesOff = {} end
    if all or not FurasConfig.partyOff then FurasConfig.partyOff = {} end
    if all or not FurasConfig.partyStatesOff then FurasConfig.partyStatesOff = {} end
    if not FurasConfig.partyCats then FurasConfig.partyCats = {} end -- places: kept by Defaults
end

-- /furas reset and the menu's Reset position: the party's cats go back next to yours, too.
function F.ResetPosition()
    FurasConfig.x, FurasConfig.y, FurasConfig.size = nil, nil, FURAS_DEFAULTS.size
    F.ResetPartyPosition()
end

-- Combat started or ended (States.lua): the picture hides or comes back with Hide in combat.
function F.CombatChanged()
    if FurasConfig.hideInCombat then F.ApplyLayout() end
end

F.On("ADDON_LOADED", function()
    if arg1 ~= "FURAS" then return end
    local firstRun = not FurasConfig
    if firstRun then FurasConfig = {} end
    F.ApplyDefaults()
    F.ApplyLayout()
    -- Tells a new player once where the settings are, and on every login and /reload that a
    -- hidden picture is still installed.
    if firstRun then
        F.Print("hover over the picture and click the gear in its corner, or type /furas config, for settings.")
    elseif not FurasConfig.shown then
        F.Print("installed but hidden - type /furas to show it.")
    end
end)

-- Stores the top-left corner, so resizing grows the frame to the bottom-right.
local function SaveLayout()
    FurasConfig.x = frame:GetLeft()
    FurasConfig.y = frame:GetTop()
    FurasConfig.size = frame:GetWidth()
    F.ApplyLayout()
end

local mouseOver = false   -- the mouse is over the frame
local emotesOpen = false

local function ShowBackground()
    mouseOver = true
    if emotesOpen then return end
    gearTexture:Show()
    emotesTexture:Show()
    if FurasConfig.locked then return end
    background:Show()
    gripTexture:Show()
end
local function HideIcons()
    background:Hide()
    gripTexture:Hide()
    gearTexture:Hide()
    emotesTexture:Hide()
end
local function HideBackground()
    mouseOver = false
    HideIcons()
end

-- The ring of emotes opened or closed (Emotes.lua): while it is open, the cat has no icons or
-- background. The emote button still takes the mouse: a second click closes the ring.
function F.EmotesOpen(open)
    emotesOpen = open
    if open then
        HideIcons()
        gear:Hide()
        grip:Hide()
        return
    end
    gear:Show()
    if not FurasConfig.locked then grip:Show() end
    if mouseOver then ShowBackground() end
end

frame:SetScript("OnEnter", ShowBackground)
frame:SetScript("OnLeave", HideBackground)
grip:SetScript("OnEnter", ShowBackground)
grip:SetScript("OnLeave", HideBackground)
petArea:SetScript("OnEnter", ShowBackground)
petArea:SetScript("OnLeave", HideBackground)
gear:SetScript("OnEnter", ShowBackground)
gear:SetScript("OnLeave", HideBackground)
emotes:SetScript("OnEnter", ShowBackground)
emotes:SetScript("OnLeave", HideBackground)

local function StartMoving()
    if not FurasConfig.locked then frame:StartMoving() end
end
local function StopMoving()
    if FurasConfig.locked then return end
    frame:StopMovingOrSizing()
    SaveLayout()
end
frame:SetScript("OnDragStart", StartMoving)
frame:SetScript("OnDragStop", StopMoving)
petArea:SetScript("OnDragStart", StartMoving)
petArea:SetScript("OnDragStop", StopMoving)

-- Cursor x and frame size when the resize drag started.
local resizeFrom

grip:SetScript("OnMouseDown", function()
    SaveLayout()
    resizeFrom = { x = GetCursorPosition() / frame:GetEffectiveScale(), size = frame:GetWidth() }
end)
grip:SetScript("OnMouseUp", function()
    resizeFrom = nil
    SaveLayout()
end)
grip:SetScript("OnUpdate", function()
    if not resizeFrom then return end
    local x = GetCursorPosition() / frame:GetEffectiveScale()
    local size = F.Clamp(resizeFrom.size + x - resizeFrom.x, MIN_SIZE, MAX_SIZE)
    frame:SetWidth(size)
    frame:SetHeight(size)
end)
