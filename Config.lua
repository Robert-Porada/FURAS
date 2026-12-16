-- FURAS settings and fixed numbers, in one place.

-- Settings the player changes in the menu (the gear in the frame's bottom-left corner, or
-- /furas config). They are saved for the whole account in FurasConfig
-- (WTF\Account\<account>\SavedVariables\FURAS.lua); a setting missing there takes its value
-- from here, and "Defaults" in the menu brings these back.
FURAS_DEFAULTS = {
    shown = true,         -- the picture is on screen (/furas)
    locked = false,       -- can't be moved or resized, clicks go through it except on the head
                          -- and the gear (/furas lock)
    size = 128,           -- width and height of the picture, in pixels
    -- x, y = its top-left corner on screen; none: just above the chat window
    opacity = 1,          -- of the whole frame, from 0 (invisible) to 1; states with their own
                          -- `alpha` (Animations.lua) get more see-through too
    hideInCombat = false, -- the picture is hidden while in combat
    lowHealth = 0.3,      -- below this share of health: lowhp, and combat_lowhp in combat
    minShow = 1,          -- seconds a state stays on screen before a lower-priority one may
                          -- replace it (no flicker from instant casts, short debuffs or stuns);
                          -- a higher-priority state replaces it at once
    blink = true,         -- blinking (FURAS_BLINK below, and the blinks after some variants)
    seasonal = true,      -- festive pictures on holidays (FURAS_HOLIDAYS below)
    -- Party cats (Party.lua): the cats of party members who have FURAS, in a row of their own.
    hideParty = false,    -- you don't see party members' cats (they still see yours)
    hideFromParty = false, -- party members don't see your cat (you still see theirs)
    partySize = 0.7,      -- their size, as a share of your own cat's size
    partyOpacity = 1,     -- of all of them
    partyFollow = true,   -- party cats you dragged move with your own cat
    -- partyCats = { [name] = { x, y, locked } }: a party member's cat dragged to x, y (its
    -- bottom-left corner, from your own cat's bottom-left corner with partyFollow, else from the
    -- screen's; none: in a row next to your own cat) or locked in place by the lock in its corner
    -- partyOff = { [name] = true }: party members whose cat is hidden (none by default)
    -- partyStatesOff = { [state key] = true }: states that show as idle on party members' cats
    -- animationsOff = { [name] = true }: variants and scenes switched off, by their `name` in
    -- Animations.lua (none by default)
    -- statesOff = { [state key] = true }: states switched off - the next matching state shows
    -- instead (none by default)
}

-- Fixed numbers, changed only here.
FURAS_TUNING = {
    minSize = 48, maxSize = 512, -- the frame's size limits, in pixels (resize grip and menu)
    eventDuration = 4,           -- seconds a one-time event shows when Animations.lua sets no
                                 -- `duration` (charge, totem, skill_up, fish_caught, ...)
    -- How often things happen (Animations.lua uses these):
    idleVariants = { 15, 40 },   -- seconds between idle variants (yawning, looking around, ...),
                                 -- random between the two
    idleScenes = { pause = 90, mean = 150 }, -- idle scenes (LFM sign, popcorn, butterfly, ...):
                                 -- after each at least `pause` seconds, then a random wait of
                                 -- `mean` on average, now and then much longer (~4 min in all)
    phoneGap = { 45, 120 },      -- seconds between looks at the phone during flights
    hobbyHorse = 0.05,           -- chance of the old hobby horse instead of the horse when mounting
    -- Party cats (Party.lua):
    partyGap = 1,                -- seconds between two messages to the party, at least
    partyNew = { 1, 3 },         -- seconds before sending your state to someone new in the party
    partyReply = { 0, 2 },       -- seconds before answering a "?"
    partyRate = 5,               -- messages per second taken from one player; more are dropped
    partyMinSize = 0.25,         -- party cats' size, as a share of your own cat's: smallest
    partyMaxSize = 2,            -- ... and largest (the menu's slider)
    partyPets = 10,              -- pets of a party member's cat in one message, at most
}

-- Holidays, by the computer's date (the dates of OctoWoW's calendar). While one is on, a state's
-- picture X shows as X_<holiday> where that image exists (idle and resting wear something
-- festive); its variants and scenes stay as they are. Dates are month * 100 + day; a holiday
-- may go over the new year. Switched off with Seasonal look in the menu.
FURAS_HOLIDAYS = {
    { "winter_veil",    from = 1203, to = 102 },  -- Feast of Winter Veil: a Santa hat
    { "lunar_festival", from = 120,  to = 210 },  -- Lunar Festival: a red scarf
    { "love",           from = 211,  to = 218 },  -- Love is in the Air: a pink bow
    { "noblegarden",    from = 401,  to = 407 },  -- Noblegarden: a chick and an egg shell
    { "midsummer",      from = 621,  to = 705 },  -- Midsummer Fire Festival: a flower wreath
    { "hallows_end",    from = 1018, to = 1101 }, -- Hallow's End: a witch hat
}

-- Blinking runs on its own clock, on top of any state and animation: whenever the picture
-- on screen is "X" and Images/X_blink exists, X_blink is shown while the eyes are closed.
FURAS_BLINK = {
    gap = { 2, 8 }, -- random pause between blinks, in seconds
    -- One style is picked at random for each blink. Numbers are seconds with the eyes
    -- closed, open, closed, ... List a style twice to make it more common.
    styles = {
        { 0.15 },                          -- normal
        { 0.4 },                           -- slow
        { 0.07, 0.1, 0.07 },               -- two quick
        { 0.07, 0.1, 0.07, 0.1, 0.07 },    -- three quick
    },
}
