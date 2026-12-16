-- Party cats: party members who have FURAS see each other's cats, in a row of small cats of
-- their own. See Core.lua for how the files work together.
--
-- Each player tells the party what their cat shows in a hidden addon message
-- (SendAddonMessage, prefix FURAS, channel PARTY; never shown in the chat). A message is one of:
--   a state key (Main.lua ORDER)  my cat shows this state now
--   "watch"                       my cat is hidden from you, but I watch yours
--   "off"                         I neither show my cat nor watch yours
--   a state key, "/" and a number my cat has just started this scene of the state (Animations.lua
--                                 `scenes`, counted from 1): yours plays it too, so the longer
--                                 scenes are the same everywhere; short variants stay each
--                                 computer's own
--   "@", a name, ":" and a number  I petted this party member's cat so many times in the last
--                                 second: their own cat is petted as many times over the next
--                                 second, with a hand in my class colour (on everyone's screen)
-- with "?" at the end (not after "@") when the sender has just started (login, /reload) or come
-- back from "off": everyone then answers with their own. A message goes out only when the state
-- changes, at most once per FURAS_TUNING.partyGap seconds (the newest state wins, the ones between
-- are dropped), and only while someone else in the party has FURAS on; someone new in the party
-- gets the state after a moment. Pets have a once-a-second limit of their own: the first click goes
-- at once, the clicks after it are counted and go together. A message only ever picks a picture: it
-- is never run or printed.

local F = FURAS
local T = FURAS_TUNING
local PREFIX = "FURAS"
local UNITS = { "party1", "party2", "party3", "party4" }
local SLOTS = 4        -- cats in a full row
local GAP = 8          -- pixels between two cats
local NAME_HEIGHT = 14 -- room above the row for the names
local CHECK_EVERY = 0.5 -- seconds between looks at the party (who is in it, battlegrounds)
local PET_SHOWS = FURAS_ANIMATIONS.pet.duration -- seconds a pet shows after the last click

-- The menu's Test: example cats, so the row can be placed without a party.
local SAMPLES = { { "Mage", "MAGE", "idle" }, { "Priest", "PRIEST", "resting" },
                  { "Warrior", "WARRIOR", "fishing" }, { "Rogue", "ROGUE", "stealth" } }

---------------------------------------------------------------------------
-- The party
---------------------------------------------------------------------------

local me                -- your character's name
local members = {}      -- party members online, in party order: { name, class }
local memberCount = 0
local known = {}        -- name -> true for each of `members`
local wasKnown = {}     -- the same before the last look (two tables, swapped)
local peers = {}        -- name -> what they sent: { key = state, or nil while they "watch" }
local inBattle = false  -- in a battleground or arena: there the party is someone else

-- A party member's class colour, or nil; you: "player".
local function ClassColor(name)
    local class
    if name == "player" then
        local _, own = UnitClass("player")
        class = own
    else
        for i = 1, memberCount do
            if members[i].name == name then class = members[i].class end
        end
    end
    return F.ClassColor(class)
end

local function InBattleground()
    for i = 1, MAX_BATTLEFIELD_QUEUES or 3 do
        if GetBattlefieldStatus(i) == "active" then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------

local state = "idle"    -- the state your cat shows (Main.lua)
local mine              -- what the party was last told about: a state key, "watch" or "off"
local ask = true        -- the next message ends with "?" (just started, or back from "off"
                        -- while in a party)
local lastSent = -100   -- GetTime() of the last message
local sendAt            -- GetTime() when the next message goes out, or nil
local untold = false    -- a change was kept back while nobody else had FURAS on
local lastText          -- the last message sent (without "?")
local sceneKey, sceneIndex -- a scene your cat has just started, for the next message (while the
                        -- party is told that state)

-- Sends soon: not before `delay` seconds, and not sooner than partyGap after the last message.
local function Soon(delay)
    local at = GetTime() + delay
    if at < lastSent + T.partyGap then at = lastSent + T.partyGap end
    if not sendAt or at < sendAt then sendAt = at end
end

local function Status()
    if not FurasConfig.shown or inBattle or FurasConfig.hideParty and FurasConfig.hideFromParty then
        return "off"
    end
    if FurasConfig.hideFromParty then return "watch" end
    return state
end

local Redraw -- below

-- What the party should be told may have changed; `again`: a one-time event happened again.
local function Update(again)
    local now = Status()
    if now == mine and not (again and now == state) then return end
    if mine == nil then -- the first look after loading: tell the party (with "?") in a moment
        mine = now
        Soon(F.RandomBetween(1, 2))
        return
    end
    if now == "off" then
        -- Tells them, then forgets them ("?" asks again later); also anyone who may have heard
        -- our last message without answering yet.
        if next(peers) or lastText and lastText ~= "off" then Soon(0) end
        for name in pairs(peers) do peers[name] = nil end
        mine = now
        Redraw()
        return
    end
    if mine == "off" then
        ask = true
        Soon(0)
    end
    mine = now
    if next(peers) then Soon(0) else untold = true end -- silent while nobody else has FURAS on
end

local function Send()
    if not sendAt or GetTime() < sendAt then return end
    sendAt, untold = nil, false
    local scene = sceneKey == mine and sceneIndex -- not when the state has changed since
    sceneKey = nil
    if memberCount == 0 then -- nobody saw you start or come back: someone new hears it anyway
        ask = false
        return
    end
    local text = mine
    if scene then text = text .. "/" .. scene end
    if ask and mine ~= "off" then
        text = text .. "?"
        ask = false
    end
    lastSent, lastText = GetTime(), mine
    SendAddonMessage(PREFIX, text, "PARTY")
end

-- Main.lua: your cat shows a new state (again = the same one-time event again, e.g. petting).
function F.PartyState(key, again)
    state = key
    Update(again)
end

-- Your cat has started a scene on its own (Picture.lua): the party's cats play it too, when
-- they are told that state and someone listens.
F.cat.OnScene = function(key, index)
    if key ~= state or mine ~= state or not next(peers) then return end
    sceneKey, sceneIndex = key, index
    Soon(0)
end

-- After a loading screen (an instance, a portal; not the first one, at login or /reload):
-- messages from the party may have been lost meanwhile, so ask again, as after /reload. Into a
-- battleground the check that follows makes it "off" before anything goes out.
F.On("PLAYER_ENTERING_WORLD", function()
    if mine == nil or mine == "off" then return end
    ask = true
    Soon(F.RandomBetween(1, 2))
end)

---------------------------------------------------------------------------
-- Petting party members' cats
---------------------------------------------------------------------------

local petsFor = {}      -- name -> your clicks on their cat not told yet
local petSent = -100    -- GetTime() of your last pet message
local petEnds = {}      -- name -> GetTime() when your petting stops showing on their cat (here)
local pettedBy = {}     -- name -> { color, till }: who petted them last (others' pets, here)
local petsLeft = 0      -- pets of your own cat by a party member still to show
local petEvery, petNext, petColor -- ... one every petEvery seconds from petNext, in this colour

-- You clicked the head of a party member's cat: petted here at once, told to the party soon.
local function PetCat(name)
    petsFor[name] = (petsFor[name] or 0) + 1
    petEnds[name] = GetTime() + PET_SHOWS
    local peer = peers[name]
    if peer then peer.again = true end -- plays the petting again
    Redraw()
end

-- Every frame: your clicks not told yet go out, at most once per partyGap.
local function SendPets()
    if GetTime() < petSent + T.partyGap then return end
    local name, count = next(petsFor)
    if not name then return end
    petsFor[name] = nil
    if not known[name] then return end -- left the party meanwhile
    petSent = GetTime()
    SendAddonMessage(PREFIX, "@" .. name .. ":" .. math.min(count, T.partyPets), "PARTY")
end

-- Your petting stops showing on a cat (checked every half second): true when it did.
local function ExpirePets()
    local now, ended = GetTime(), false
    for name, till in pairs(petEnds) do
        if till <= now then petEnds[name], ended = nil, true end
    end
    return ended
end

-- Every frame: your own cat is petted by a party member, `count` times spread over a second.
local function PlayPets()
    if petsLeft == 0 or GetTime() < petNext then return end
    petsLeft = petsLeft - 1
    petNext = petNext + petEvery
    F.PetOwnCat(petColor)
end

-- Pet messages: `target` was petted `count` times by `sender`.
local function Petted(sender, target, count)
    count = math.min(tonumber(count), T.partyPets)
    if count < 1 then return end
    if target == me then
        petColor = ClassColor(sender)
        if petsLeft == 0 then petNext = GetTime() end
        petsLeft = petsLeft + count
        petEvery = 1 / petsLeft
        return
    end
    pettedBy[target] = { ClassColor(sender), GetTime() + PET_SHOWS + 1 }
    Redraw()
end

local petHand = {}      -- name -> the colour on their cat's hand while its petting shows (here)

-- The hand on a party member's cat showing `key`: your class colour while your petting shows,
-- the petter's shortly after someone else petted it. The colour stays while the cat is petted:
-- its owner's cat ends the petting later, as it got the clicks later. Otherwise nil (a white
-- hand: they petted it themselves).
local function HandOn(name, now, key)
    local by = pettedBy[name]
    if petEnds[name] then
        petHand[name] = ClassColor("player")
    elseif by and by[2] > now then
        petHand[name] = by[1]
    elseif key ~= "pet" then
        petHand[name] = nil
    end
    return petHand[name]
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------

local heard = {} -- name -> { from = GetTime(), count }: messages taken in the last second

F.On("CHAT_MSG_ADDON", function()
    if arg1 ~= PREFIX or arg3 ~= "PARTY" or mine == nil or mine == "off" then return end
    local sender = arg4
    me = me or UnitName("player")
    if not sender or sender == me then return end -- the server sends ours back to us too
    local now, h = GetTime(), heard[sender]
    if not h then
        h = {}
        heard[sender] = h
    end
    if not h.from or now - h.from >= 1 then h.from, h.count = now, 0 end
    h.count = h.count + 1
    if h.count > T.partyRate then return end
    local text = arg2 or ""
    local _, _, target, count = string.find(text, "^@([^:]+):(%d+)$")
    if target then
        Petted(sender, target, count)
        return
    end
    local _, _, key, scene, question = string.find(text, "^([%l][%l%d_]*)/(%d+)(%??)$")
    if not key then _, _, key, question = string.find(text, "^([%l][%l%d_]*)(%??)$") end
    if not key then return end
    if question == "?" then Soon(F.RandomBetween(T.partyReply[1], T.partyReply[2])) end
    if key == "off" then
        peers[sender] = nil
    else
        local peer = peers[sender]
        if not peer then
            peer = {}
            peers[sender] = peer
        end
        if key == "watch" then
            peer.key = nil
        else
            if not F.states[key] then key, scene = "idle", nil end -- a state from a newer FURAS
            -- (Your own petting of their cat already plays here: not again when they tell it.)
            if peer.key == key and F.moments[key] and not (key == "pet" and petEnds[sender]) then
                peer.again = true
            end
            peer.key = key
            if scene then peer.scene = tonumber(scene) end
        end
        -- Someone heard us before a change we kept back (e.g. answering our "?").
        if untold then Soon(0) end
    end
    Redraw()
end)

---------------------------------------------------------------------------
-- The row of cats
---------------------------------------------------------------------------

-- Holds the cats: hiding it hides them all, and its opacity is theirs. Each cat stands on its
-- own (anchored to the screen), so the holder itself has no size.
local row = CreateFrame("Frame", "FurasParty", UIParent)
row:SetWidth(1)
row:SetHeight(1)
row:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
row:Hide()

local slots = {}      -- each cat's frame: { frame, cat, name, lock, ... who, key }; reused when free
local byName = {}     -- name -> its slot while drawn
local Clamp = F.Clamp
local drawn = {}      -- what is drawn now, in order: { name, class, key, again, scene, name =, sample = }
local samples = false -- the menu's Test is on
local dragging        -- the slot being dragged, or nil
local wanted = {}     -- name -> true for each of `drawn` (Redraw)
local people = ""     -- names of the party's cats, to tell the menu when they change

-- Party cats' size in pixels, at `share` of your own cat's size (default: the setting): never
-- above the largest frame size, and a row of four always fits on the screen.
function F.PartyCatSize(share)
    local most = math.floor(math.min(T.maxSize, UIParent:GetWidth() / SLOTS - GAP))
    return math.min(most, math.floor(FurasConfig.size * (share or FurasConfig.partySize) + 0.5))
end

-- Party members whose cat you can see or have hidden (the menu's list): { name, class }.
function F.PartyPeople()
    local list = {}
    for i = 1, memberCount do
        local peer = peers[members[i].name]
        if peer and peer.key then table.insert(list, members[i]) end
    end
    return list
end

-- A party member's own settings for their cat (FurasConfig.partyCats): x, y = where it was dragged
-- (its bottom-left corner, from your own cat's with Move with my cat); locked = true or false when
-- the lock in its corner was clicked, nil when it follows Lock the frame. Made when first needed.
local function Own(name)
    local own = FurasConfig.partyCats[name]
    if not own then
        own = {}
        FurasConfig.partyCats[name] = own
    end
    return own
end

-- Locked: by its own lock if that was clicked, otherwise as your own frame (Lock the frame).
local function Locked(slot)
    local own = FurasConfig.partyCats[slot.who]
    if own and own.locked ~= nil then return own.locked end
    return FurasConfig.locked
end

-- Lock the frame switched (menu, /furas lock, Defaults): every cat follows it again, and the
-- locks in their corners change single cats from there.
local frameLocked
local function FollowFrameLock()
    if FurasConfig.locked == frameLocked then return end
    if frameLocked ~= nil then
        for _, own in pairs(FurasConfig.partyCats) do own.locked = nil end
    end
    frameLocked = FurasConfig.locked
end

-- Move with my cat switched (menu, Defaults): dragged places change from your own cat's corner
-- to the screen's or back, so no cat jumps.
local following
local function FollowOwnCat()
    if FurasConfig.partyFollow == following then return end
    if following ~= nil then
        local x, y = F.OwnPlace()
        if following then x, y = -x, -y end
        for _, own in pairs(FurasConfig.partyCats) do
            if own.x then own.x, own.y = own.x - x, own.y - y end
        end
    end
    following = FurasConfig.partyFollow
end

-- Puts each cat in its place, `size` pixels: where it was dragged (with Move with my cat, from
-- your own cat), or else in a row next to your own cat, on the side with more room (the first one
-- nearest to your cat). A full row of SLOTS cats fits on the screen; dragged cats are kept on it
-- by the game (SetClampedToScreen), right to its edges, as your own cat.
local function Place(size)
    local step = size + GAP
    local x, y, own = F.OwnPlace()
    local right = x + own / 2 > UIParent:GetWidth() / 2
    local first = right and x - step + GAP / 2 or x + own + GAP / 2 -- left edge of the first cat
    if right then
        first = Clamp(first, (SLOTS - 1) * step, UIParent:GetWidth() - size)
    else
        first = Clamp(first, 0, UIParent:GetWidth() - SLOTS * step + GAP)
    end
    local bottom = Clamp(y, 0, UIParent:GetHeight() - size - NAME_HEIGHT)
    local inRow = 0
    for i = 1, table.getn(drawn) do
        local cat = drawn[i]
        local slot = byName[cat.name]
        local placed = FurasConfig.partyCats[cat.name] -- never an example's (" Mage")
        local left, low
        if placed and placed.x then
            left, low = placed.x, placed.y
            if FurasConfig.partyFollow then left, low = left + x, low + y end
        else
            left = right and first - inRow * step or first + inRow * step
            low = bottom
            inRow = inRow + 1
        end
        slot.frame:SetWidth(size)
        slot.frame:SetHeight(size)
        if slot ~= dragging then
            slot.frame:ClearAllPoints()
            slot.frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, low)
        end
    end
end

-- The lock in the cat's bottom-left corner and a dark background: shown while the mouse is over
-- the cat (on a locked one: over its head or the lock), so it can be found and dragged. An
-- example cat takes no mouse (Redraw), so none of this happens to it.
local function ShowHover(slot)
    slot.lockTexture:Show()
    if not Locked(slot) then slot.background:Show() end
end

local function HideHover(slot)
    slot.lockTexture:Hide()
    slot.background:Hide()
end

local function NewSlot()
    local frame = CreateFrame("Frame", nil, row)
    local slot = { frame = frame, cat = F.NewCat(frame) }
    slot.cat.remote = true -- plays the scenes its owner's cat plays
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(frame)
    background:SetTexture(0, 0, 0, 0.4)
    background:Hide()
    slot.background = background
    local name = frame:CreateFontString(nil, "OVERLAY")
    name:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE") -- an outline: readable on any background
    name:SetPoint("BOTTOM", frame, "TOP", 0, 1)
    slot.name = name
    slot.lock, slot.lockTexture = F.CornerIcon(frame, "Button", nil, "BOTTOMLEFT")
    local lock = slot.lock

    local function Enter() ShowHover(slot) end
    local function Leave() HideHover(slot) end
    frame:SetScript("OnEnter", Enter)
    frame:SetScript("OnLeave", Leave)
    lock:SetScript("OnEnter", Enter)
    lock:SetScript("OnLeave", Leave)
    lock:SetScript("OnClick", function()
        local own = Own(slot.who)
        own.locked = not Locked(slot)
        Redraw()
        ShowHover(slot)
    end)
    local function StartDrag()
        if Locked(slot) then return end
        dragging = slot
        frame:StartMoving()
    end
    local function StopDrag()
        if dragging ~= slot then return end
        dragging = nil
        frame:StopMovingOrSizing()
        local own = Own(slot.who)
        own.x, own.y = frame:GetLeft(), frame:GetBottom()
        if FurasConfig.partyFollow then
            local x, y = F.OwnPlace()
            own.x, own.y = own.x - x, own.y - y
        end
        Redraw()
    end
    frame:SetScript("OnDragStart", StartDrag)
    frame:SetScript("OnDragStop", StopDrag)

    -- The head, as on your own cat (Display.lua).
    local petArea = F.PetArea(frame, nil, function() PetCat(slot.who) end)
    slot.petArea = petArea
    petArea:SetScript("OnEnter", Enter)
    petArea:SetScript("OnLeave", Leave)
    petArea:SetScript("OnDragStart", StartDrag)
    petArea:SetScript("OnDragStop", StopDrag)
    return slot
end

-- Fills `drawn` with the cats to show, in party order (then the menu's examples).
local function ListCats()
    for i = table.getn(drawn), 1, -1 do table.remove(drawn, i) end
    local hiddenStates, hiddenPeople = FurasConfig.partyStatesOff, FurasConfig.partyOff
    for i = 1, memberCount do
        local member = members[i]
        local peer = peers[member.name]
        if peer and peer.key and not hiddenPeople[member.name] then
            local told = petEnds[member.name] and "pet" or peer.key -- your petting shows at once
            local key = hiddenStates[told] and "idle" or told
            local scene = key == peer.key and peer.scene
            table.insert(drawn, { member.name, member.class, key, peer.again, scene, name = member.name })
        end
        if peer then peer.again, peer.scene = nil, nil end
    end
    if not samples then return end
    for i = table.getn(drawn) + 1, SLOTS do
        local sample = SAMPLES[i]
        table.insert(drawn, { sample[1], sample[2], sample[3], name = " " .. sample[1], sample = true })
    end
end

-- Draws the party's cats as they are now. Called when a message comes, the party changes or a
-- setting changes.
function Redraw()
    local now = GetTime()
    FollowFrameLock()
    FollowOwnCat()
    ListCats()
    local count = table.getn(drawn)
    for name in pairs(wanted) do wanted[name] = nil end
    for i = 1, count do wanted[drawn[i].name] = true end
    for name, slot in pairs(byName) do -- free the cats no longer drawn
        if not wanted[name] then
            if dragging == slot then
                dragging = nil
                slot.frame:StopMovingOrSizing()
            end
            slot.frame:Hide()
            HideHover(slot)
            slot.who, slot.key = nil, nil
            byName[name] = nil
        end
    end
    for i = 1, count do
        local cat = drawn[i]
        local slot = byName[cat.name]
        if not slot then
            for j = 1, table.getn(slots) do
                if not slot and not slots[j].who then slot = slots[j] end
            end
            if not slot then
                slot = NewSlot()
                table.insert(slots, slot)
            end
            slot.who = cat.name
            byName[cat.name] = slot
            slot.frame:Show()
            slot.name:SetText(cat[1]) -- a name keeps its class
            local color = F.ClassColor(cat[2])
            if color then slot.name:SetTextColor(color.r, color.g, color.b) else slot.name:SetTextColor(1, 1, 1) end
        end
        if slot.key ~= cat[3] then -- a new state; the same one again leaves its animation alone
            slot.key = cat[3]
            slot.cat.ShowState(F.states[cat[3]])
        elseif cat[4] then
            slot.cat.StartEffects() -- a one-time event again (e.g. petting)
        end
        if cat[5] then slot.cat.PlayScene(cat[5]) end -- its owner's cat has started a scene
        slot.cat.SetHand(HandOn(cat.name, now, cat[3])) -- nil for an example
        local locked = Locked(slot)
        slot.frame:EnableMouse(not locked and not cat.sample)
        slot.petArea:EnableMouse(not cat.sample)
        F.IconImage(slot.lockTexture, locked and "lock" or "lock_open")
        if cat.sample then slot.lock:Hide() else slot.lock:Show() end
    end

    local show = count > 0 and (samples or FurasConfig.shown and not FurasConfig.hideParty and not inBattle
        and not (FurasConfig.hideInCombat and F.inCombat))
    Place(F.PartyCatSize())
    row:SetAlpha(FurasConfig.partyOpacity)
    if show then row:Show() else row:Hide() end

    local names = ""
    local list = F.PartyPeople()
    for i = 1, table.getn(list) do names = names .. list[i].name .. " " end
    if names ~= people then
        people = names
        if F.RefreshOptions then F.RefreshOptions() end
    end
end
F.PartyLayout = Redraw

-- The menu's Test: example cats in the empty places of the row while on.
function F.PartySamples(on)
    samples = on
    Redraw()
end

-- The menu's Seasonal look was switched: every cat's picture follows at once.
function F.RefreshPictures()
    F.cat.RefreshPicture()
    for _, slot in pairs(byName) do slot.cat.RefreshPicture() end
end

-- /furas reset and Reset position: every party cat goes back to the row next to your own cat
-- (their locks stay).
function F.ResetPartyPosition()
    for _, own in pairs(FurasConfig.partyCats) do own.x, own.y = nil, nil end
end

row:SetScript("OnUpdate", function()
    for _, slot in pairs(byName) do slot.cat.Step(arg1) end
end)

---------------------------------------------------------------------------
-- Looking at the party
---------------------------------------------------------------------------

-- Who is in the party now; true when that changed. Someone new (or back online) gets your
-- state in a moment.
local function ReadParty()
    local count, changed, arrived = 0, false, false
    known, wasKnown = wasKnown, known
    for name in pairs(known) do known[name] = nil end
    for i = 1, GetNumPartyMembers() do
        local unit = UNITS[i]
        local name = UnitName(unit)
        if name and UnitIsConnected(unit) then
            count = count + 1
            local member = members[count]
            if not member then
                member = {}
                members[count] = member
            end
            if member.name ~= name then
                local _, class = UnitClass(unit)
                member.name, member.class, changed = name, class, true
            end
            known[name] = true
            if not wasKnown[name] then
                arrived = true
                -- What they sent before is old news (a message from before they left may come
                -- late); they send their state again, as we are new to them too.
                peers[name] = nil
            end
        end
    end
    if count ~= memberCount then changed = true end
    memberCount = count
    for name in pairs(wasKnown) do -- left the party or went offline: the cat goes at once
        if not known[name] then peers[name] = nil end
    end
    if arrived and mine and mine ~= "off" then Soon(F.RandomBetween(T.partyNew[1], T.partyNew[2])) end
    return changed
end

-- Its own frame, never hidden: your cat's frame gets no OnUpdate while hidden (Hide in combat,
-- /furas, Alt+Z), but the party must still be told.
local clock = CreateFrame("Frame", "FurasPartyClock")
local sinceCheck = CHECK_EVERY
clock:SetScript("OnUpdate", function()
    sinceCheck = sinceCheck + arg1
    if sinceCheck >= CHECK_EVERY then
        sinceCheck = 0
        inBattle = InBattleground()
        local changed = false
        if not inBattle then changed = ReadParty() end
        if ExpirePets() then changed = true end
        if not F.frame:IsVisible() then F.UpdateState() end -- a shown frame checks it itself
        Update()
        if changed then Redraw() end
    end
    Send()
    SendPets()
    PlayPets()
end)
