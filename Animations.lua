-- FURAS animation config.
--
-- Each state can list frames that play in order and loop while the state lasts:
--   { "image", seconds }                  -- show Images/image for this long
--   { "image", min, max }                 -- random duration between min and max
--   { "image", seconds, mirror = true }   -- the same image flipped left-right
-- `duration` = how long a one-time event (whisper, dance, ...) stays on screen, in seconds.
-- `alpha`    = opacity of the picture in this state, from 0 (invisible) to 1;
--   alpha = { from, to }: changes evenly from one to the other over `duration` (a one-time event
--   without parts), e.g. fading in.
-- `image`    = picture to show instead of Images/<state> (e.g. knockdown uses the stun picture).
-- `rare`     = { "image", chance }: each time the state comes on screen, this picture shows
--   instead of its own with this chance (0.05 = 5%), until the state ends.
-- `parts`    = pieces cut out of the picture, each its own image, that move on their own:
--   parts = { { "image", x = 0.5, y = 0.1, motion = "bob", amount = 0.01, period = 2 }, ... }
--   x, y   = the part's middle, or the point it turns around, as fractions of the picture
--            (0, 0 = top-left); it grows and shrinks around this point too
--   motion = "swing"  rocks back and forth: angle = degrees each way, period = seconds for a swing
--            "bob"    floats up and down: amount = how far (fraction of the picture), period
--            "sway"   drifts from side to side: amount, period
--            "hop"    hops up again and again (talking): amount, period = seconds for a hop
--            "pulse"  grows and shrinks around x, y: amount = how much bigger (0.1 = 10%), period
--            "shake"  trembles in place: amount = how far; phase = a number, so that two parts
--                     do not tremble alike
--            "flicker" shows and hides: on = { min, max } seconds shown, off = { min, max }
--                     seconds hidden, random each time; starts hidden (lightning)
--            "fly"    flies away from you along a curve: path = { start, pull, pull, end } (four
--                     { x, y } points of its middle: it starts at the first, ends at the last and is
--                     pulled towards the two between; for a straight line put them on it), slower
--                     and slower and shrinking from 1.5 to 0.3 of its size, fading in and out, again
--                     and again; period = seconds for one flight, phase = where it starts (0 to 1),
--                     turn = part of the flight after which it goes behind the picture (do it where
--                     it is away from the cat, so the switch is not seen);
--                     rest = { min, max }: instead of flying again at once, wait a random time
--                     (the first flight starts at a random moment, so parts go in a random order),
--                     each flight then takes 85-115% of `period` and its path points are shifted
--                     at random by up to `wobble`
--   delay  = seconds before it appears; pop = seconds it takes to grow in, with a small bounce
--   scale  = its size (1.2 = 20% bigger than in the picture)
--   move   = { x, y }: drawn this much away from its place in its image (fractions of the
--            picture, y down), e.g. above the picture's top edge, where the image cannot reach
--   behind = true: drawn behind the picture (clouds passing behind the ears)
--   attached = true: the part reaches the picture's edge (an arm cut off by the bottom edge) and
--            stays joined to it; it is cut off at the picture's edges. Other parts may fly out
--            of the picture.
-- `squash`   = the picture is pressed down from its bottom edge and springs back (petting):
--   depth = how much shorter it gets (0.18 = 18%), widen = how much of that it grows sideways,
--   time  = seconds for the whole press and bounce
-- `shake`    = the picture trembles while the state lasts; the number is how far, as a fraction
--   of the picture (0.02 = 2%). Fear, anger.
-- `particles` = copies of a small picture that move on their own (hearts, bubbles, stars, ...):
--   particles = { "image", motion = "rise", area = { x1, y1, x2, y2 }, count = 4, ... }
--   several images ({ "red", "blue", motion = ... }): each particle takes one at random
--   motion = "rise"  float up swaying and fade (hearts, bubbles); height = how far (default 0.55)
--            "orbit" circle around the middle of `area`, which sets the ellipse (stars)
--            "pop"   jump out, bob in place and fade (quest symbols)
--            "spray" fly out to the side and fall, turned along the path (sweat drops; the picture
--                    needs a transparent margin to turn in)
--            "fall"  fall straight down and fade (rain); angle = degrees aslant (+ to the right),
--                    the picture turned along its path (it needs a margin, as for "spray")
--            "grow"  float up to the right, growing, fade in and out (the "z" of sleep; needs `life`)
--            "drift" go straight to the right, fade in and out (grass; needs `life`: the speed);
--                    `area`'s y is where the picture's bottom edge stays; distance = how far
--                    (fraction of the picture, default 1)
--   area   = where they appear, as fractions of the picture from its BOTTOM-left corner
--   mirror = true: every second one appears on the other side (x -> 1 - x)
--   count  = how many in one burst, every = seconds between them (default 0.2),
--   delay  = seconds before the first, loop = repeat the burst every N seconds while the state lasts
--            ({ min, max }: a random time each time),
--   life   = seconds each one lasts (none: until the state ends), size = fraction of the picture
--   (default 0.16), spin = degrees per second the picture turns
--   At most 8 are on screen at once.
-- parts, squash and particles restart every time the state starts or its event is triggered
-- again (e.g. every click while petting).
-- `variants` = now and then one of these pictures shows instead of the state's own picture:
--   variants = { gap = { min, max }, { "image", seconds }, { "image", min, max, mirror = true }, ... }
--   gap   = seconds between variants (random between min and max); one is picked at random,
--           list it twice to make it more common; a variant whose image is missing is skipped
--   name  = what the menu calls it (variants with the same name are switched off together);
--           without a name it can't be switched off
--   blink = a blink style (see FURAS_BLINK in Config.lua) played right after the variant ends
--   particles = particles while the variant shows (as above; give them a `life`), for states
--           with no particles of their own
--   steps = pictures one after another instead of one: { steps = { { "image", seconds }, ... } };
--           a step may pick one of several pictures at random: { { "a", "b", "c" }, min, max };
--           the variant ends early at a step whose pictures are all missing;
--           a step may also tremble (shake = how far, as `shake` below), pop up a symbol
--           above the head (mark = "quest_accept", like FURAS_MARK), have its own
--           `particles` (with steps, particles go on a step: they start and stop with it) and
--           a growing picture: grow = { "image", x = , y = , from = size, to = size } - its middle
--           at x, y (fractions from the bottom-left), growing from `from` to `to` (fractions of
--           the picture) over the step and wobbling a little; gone when the step ends (it pops);
--           and a flier: fly = { "image", face = 90, size = , path = | at = } - face = where
--             the picture's head points (degrees anticlockwise from the right: 90 = up); size =
--             fraction of the picture; path = { start, pull, pull, end } (as in parts' "fly";
--             { x, y } from the bottom-left) flown over the step, turned so the head points
--             along it; land = true: slower and slower, fading in (put the last two points level
--             to land level); leave = true: faster and faster, fading out; at = { x, y }: sits
--             there upright instead; gone when the step ends.
--           Variants with `shake` or `particles` only in states without their own (they replace
--           the state's).
-- `scenes` = longer variants (`steps`, `particles`, ... as above) that come much more rarely:
--   scenes = { pause = seconds, mean = seconds, { steps = ... }, { "image", seconds, ... }, ... }
--   after each scene at least `pause`, then a random wait of `mean` on average, mostly shorter, now
--   and then much longer (so it never feels like a timer); never the same scene twice in a row. A
--   scene has a `name` for the menu, like a variant. The clock runs only while the state is on
--   screen and goes on where it stopped when the state comes back; a scene cut short by another
--   state counts as played. A scene waits for a variant on screen to end, and the next variant
--   waits a whole `gap` after a scene.
--
-- How often variants and scenes come is set in Config.lua (FURAS_TUNING).
--
-- A state not listed here shows Images/<state>. A missing image shows the state's name instead.
-- A state's blink picture is Images/<state>_blink.

FURAS_ANIMATIONS = {
    typing = {
        { "typing_1", 0.2 },
        { "typing_2", 0.2 },
    },

    ghost = { alpha = 0.7 },
    blink = { alpha = { 0.2, 1 }, duration = 4 }, -- mage's Blink: fades in after the jump

    -- Loss of control
    stun = {
        particles = { "star", motion = "orbit", area = { 0.1, 0.84, 0.9, 0.98 }, count = 3, every = 0,
                      size = 0.22, spin = 120 },
    },
    knockdown = {
        image = "stun",
        squash = { depth = 0.3, widen = 0.5, time = 0.8 }, -- knocked down, then bounces back
        particles = { "star", motion = "orbit", area = { 0.1, 0.84, 0.9, 0.98 }, count = 3, every = 0,
                      delay = 0.15, size = 0.22, spin = 120 },
    },
    -- Asleep: the AFK picture and its "z"s (FURAS_ANIMATIONS.sleep, below the table).
    fear = {
        shake = 0.012,
        particles = { "sweat", motion = "spray", area = { 0.1, 0.62, 0.18, 0.72 }, mirror = true,
                      count = 2, every = 0.35, loop = 0.9, life = 0.8, size = 0.14 },
    },

    -- Damage over time: flames on the singed ear tips, hearts (health) or bubbles (mana) leaving
    -- the cat, drops from the hurt arm.
    burning = {
        particles = { "flame", motion = "pop", area = { 0.06, 0.9, 0.14, 0.96 }, mirror = true, count = 2,
                      every = 0.15, loop = 0.6, life = 0.6, size = 0.1 },
    },
    drained = {
        particles = { "heart", motion = "rise", area = { 0.3, 0.3, 0.7, 0.45 }, loop = 0.9, life = 1.6, size = 0.09 },
    },
    drained_mana = {
        image = "drained",
        particles = { "bubble", motion = "rise", area = { 0.3, 0.3, 0.7, 0.45 }, loop = 0.9, life = 1.6, size = 0.08 },
    },
    bleeding = {
        particles = { "blood_drop", motion = "fall", area = { 0.58, 0.24, 0.64, 0.27 }, loop = 0.9, life = 0.3,
                      size = 0.05 },
    },

    -- Under water, by breath left: bubbles from the mouth, many while drowning
    underwater_1 = {
        particles = { "bubble", motion = "rise", area = { 0.5, 0.33, 0.56, 0.37 }, loop = 1.4, life = 1.6, size = 0.07 },
    },
    underwater_2 = {
        particles = { "bubble", motion = "rise", area = { 0.5, 0.33, 0.56, 0.37 }, loop = 2.2, life = 1.6, size = 0.07 },
    },
    underwater_3 = {
        particles = { "bubble", motion = "rise", area = { 0.42, 0.26, 0.56, 0.32 }, count = 3, every = 0.15,
                      loop = 0.55, life = 1.3, size = 0.09 },
    },

    mounted = { rare = { "mounted_hobby", FURAS_TUNING.hobbyHorse } }, -- the old hobby horse, now and then
    -- Rollercoaster: big clouds appear in front of the cat, round its face (not on it), fly off
    -- to the sides, then turn back and go behind its head, shrinking and fading - in a random
    -- order, at uneven times, each flight a little different.
    taxi = {
        parts = {
            { "taxi_cloud_left", x = 0.131, y = 0.1, motion = "fly", period = 1.6, turn = 0.45,
              rest = { 0.3, 1.5 }, wobble = 0.06,
              path = { { 0.15, 0.6 }, { -0.3, 0.5 }, { -0.25, 0.0 }, { 0.25, 0.2 } } },
            { "taxi_cloud_left", x = 0.131, y = 0.1, motion = "fly", period = 1.6, turn = 0.45,
              rest = { 0.3, 1.5 }, wobble = 0.06,
              path = { { 0.6, 0.28 }, { 0.75, -0.15 }, { 0.45, -0.25 }, { 0.5, 0.25 } } },
            { "taxi_cloud_right", x = 0.885, y = 0.082, motion = "fly", period = 1.6, turn = 0.45,
              rest = { 0.3, 1.5 }, wobble = 0.06,
              path = { { 0.85, 0.45 }, { 1.4, 0.4 }, { 1.3, -0.05 }, { 0.85, 0.25 } } },
            { "taxi_cloud_left", x = 0.131, y = 0.1, motion = "fly", period = 1.6, turn = 0.45,
              rest = { 0.3, 1.5 }, wobble = 0.06,
              path = { { 0.45, 0.88 }, { -0.05, 1.0 }, { -0.25, 0.65 }, { 0.25, 0.5 } } },
            { "taxi_cloud_right", x = 0.885, y = 0.082, motion = "fly", period = 1.6, turn = 0.45,
              rest = { 0.3, 1.5 }, wobble = 0.06,
              path = { { 0.7, 0.88 }, { 1.15, 1.0 }, { 1.3, 0.65 }, { 0.78, 0.55 } } },
        },
        -- Now and then the cat looks at its phone, then shows you the game it is playing.
        -- (taxi_phone_show with the green screen is only the base for pasting games in.)
        variants = {
            gap = FURAS_TUNING.phoneGap,
            { name = "Phone during flights", steps = {
                { "taxi_phone_look", 3, 5 },
                { { "taxi_phone_candy", "taxi_phone_clash", "taxi_phone_subway", "taxi_phone_pubg" }, 3, 4 },
            } },
        },
    },
    -- Thought of home: small dot, bigger dot, then the bubble, which then floats gently. The
    -- bubble is made bigger from its bottom, so it grows up past the picture's top edge.
    -- `move`: the cat here is as big as in idle, higher than the parts were cut, so they go up with its head.
    hearthstone = {
        parts = {
            { "hearthstone_dot_small", x = 0.602, y = 0.233, move = { 0.011, -0.091 }, delay = 0.1, pop = 0.25 },
            { "hearthstone_dot_big", x = 0.583, y = 0.199, move = { 0.008, -0.097 }, delay = 0.35, pop = 0.25 },
            { "hearthstone_bubble", x = 0.511, y = 0.19, move = { -0.006, -0.099 }, scale = 1.35, delay = 0.6,
              pop = 0.35, motion = "bob", amount = 0.006, period = 2.4 },
        },
    },
    -- Speech bubble pops out of its tail and hops while talking.
    npc_talk = {
        parts = { { "npc_talk_bubble", x = 0.775, y = 0.765, pop = 0.3, motion = "hop", amount = 0.01, period = 0.5 } },
    },
    whisper = {
        duration = 4,
        parts = { { "whisper_bubble", x = 0.866, y = 0.64, pop = 0.3, motion = "bob", amount = 0.01, period = 1.6 } },
    },
    -- Curse: the black cloud floats, its lightning flashes now and then, the
    -- jagged aura around the body crackles.
    curse = {
        parts = {
            { "curse_cloud", x = 0.5, y = 0.08, motion = "bob", amount = 0.008, period = 3 },
            { "curse_bolts", x = 0.505, y = 0.195, motion = "flicker", on = { 0.06, 0.15 }, off = { 0.2, 1.2 } },
            { "curse_aura_left", x = 0.2, y = 0.45, motion = "shake", amount = 0.006 },
            { "curse_aura_right", x = 0.8, y = 0.45, motion = "shake", amount = 0.006, phase = 0.37 },
        },
    },
    -- Poison: the skull floats over the head.
    poison = {
        parts = { { "poison_skull", x = 0.605, y = 0.084, motion = "bob", amount = 0.012, period = 2.2 } },
    },
    -- Rain cloud sways over the head and it rains. The cloud is moved up with the head (the cat
    -- here is as big as in idle), partly above the picture's top edge.
    roll_lost = {
        duration = 5,
        parts = { { "roll_lost_cloud", x = 0.497, y = 0.082, move = { -0.008, -0.096 }, motion = "sway",
                    amount = 0.03, period = 3 } },
        particles = { "sweat", motion = "fall", area = { 0.35, 0.91, 0.63, 0.93 }, count = 2, every = 0.1,
                      loop = 0.25, life = 0.6, size = 0.06 },
    },
    -- Sleepy "z"s float up from the head.
    afk = {
        particles = { "afk_z", motion = "grow", area = { 0.57, 0.86, 0.6, 0.88 }, loop = 0.9, life = 2.4,
                      size = 0.12 },
    },

    boss_target = {
        shake = 0.006,
        particles = { "sweat", motion = "spray", area = { 0.14, 0.66, 0.2, 0.72 }, mirror = true,
                      loop = 1.4, life = 0.8, size = 0.14 },
    },

    -- Professions: bits fly from the tool (chips, sparks), leaves from the picked flower, steam
    -- from the ladle.
    herbalism = {
        particles = { "leaf", motion = "spray", area = { 0.33, 0.36, 0.42, 0.42 }, loop = 1.1, life = 0.9, size = 0.08 },
    },
    mining = {
        particles = { "rock_chip", motion = "spray", area = { 0.74, 0.4, 0.84, 0.45 }, count = 2, every = 0.1,
                      loop = 0.8, life = 0.7, size = 0.06 },
    },
    woodcutting = {
        particles = { "wood_chip", motion = "spray", area = { 0.76, 0.38, 0.86, 0.45 }, count = 2, every = 0.1,
                      loop = 0.8, life = 0.7, size = 0.07 },
    },
    whittling = {
        particles = { "wood_chip", motion = "spray", area = { 0.44, 0.22, 0.5, 0.26 }, mirror = true,
                      loop = 0.6, life = 0.7, size = 0.05 },
    },
    blacksmithing = {
        particles = { "sparkle", motion = "spray", area = { 0.76, 0.66, 0.9, 0.74 }, count = 2, every = 0.08,
                      loop = 0.7, life = 0.6, size = 0.08 },
    },
    smelting = {
        particles = { "sparkle", motion = "rise", area = { 0.28, 0.33, 0.38, 0.38 }, loop = 0.6, life = 1, size = 0.06 },
    },
    enchanting = {
        particles = { "sparkle", motion = "rise", area = { 0.82, 0.5, 0.9, 0.55 }, loop = 0.5, life = 1, size = 0.07 },
    },
    jewelcrafting = {
        particles = { "sparkle", motion = "pop", area = { 0.27, 0.3, 0.4, 0.38 }, loop = 0.8, life = 0.7, size = 0.08 },
    },
    cooking = {
        particles = { "steam", motion = "rise", area = { 0.78, 0.72, 0.86, 0.78 }, loop = 0.9, life = 1.6, size = 0.1 },
    },
    -- Bubbles from the flask, just above it.
    alchemy = {
        particles = { "bubble", motion = "rise", area = { 0.45, 0.25, 0.53, 0.28 }, height = 0.15, loop = 0.7,
                      life = 1.1, size = 0.05 },
    },

    -- PvP
    berserk = { shake = 0.01 },

    -- Racials
    war_stomp = {
        duration = 2.5,
        shake = 0.015,
        squash = { depth = 0.1, widen = 0.5, time = 0.5 }, -- the stomp
        particles = { "dust_puff", motion = "spray", area = { 0.12, 0.04, 0.22, 0.1 }, mirror = true, count = 4,
                      every = 0.05, life = 0.45, size = 0.14 },
    },
    escape_artist = { duration = 3 },
    exit_strategy = { -- running off in a cloud of dust
        particles = { "dust_puff", motion = "spray", area = { 0.7, 0.04, 0.85, 0.1 }, loop = 0.35, life = 0.45,
                      size = 0.12 },
    },
    fury = { shake = 0.004 }, -- calmer than berserk
    meditation = {
        particles = { "sparkle", motion = "rise", area = { 0.15, 0.15, 0.85, 0.5 }, height = 0.35, loop = 0.4,
                      life = 1.6, size = 0.09 },
    },
    -- Plainsrunning by stage: the running cat alone, then grass rushing past, faster at stage 3.
    plainsrunning_1 = { image = "plainsrunning" },
    plainsrunning_2 = {
        image = "plainsrunning",
        particles = { "grass", motion = "drift", area = { -0.08, -0.03, -0.08, -0.03 }, loop = { 0.5, 1.4 },
                      life = 2.2, size = 0.2 },
    },
    plainsrunning_3 = {
        image = "plainsrunning",
        particles = { "grass", motion = "drift", area = { -0.08, -0.03, -0.08, -0.03 }, loop = { 0.25, 0.8 },
                      life = 1.3, size = 0.2 },
    },

    -- Classes
    adrenaline_rush = { shake = 0.004 }, -- jittery, like fury
    -- Hiding (Prowl, Stealth) looks like Shadowmeld; running (Travel Form, Dash, Sprint) like the
    -- fastest Plainsrunning.
    stealth = { image = "shadowmeld" },
    running = {
        image = "plainsrunning",
        particles = { "grass", motion = "drift", area = { -0.08, -0.03, -0.08, -0.03 }, loop = { 0.25, 0.8 },
                      life = 1.3, size = 0.2 },
    },
    -- Healing (priest, paladin, shaman, druid): pluses float up on both sides of the cat.
    healing = {
        particles = { "plus", motion = "rise", area = { 0.06, 0.2, 0.2, 0.4 }, mirror = true, height = 0.45,
                      loop = 0.4, life = 1.4, size = 0.11 },
    },
    aimed_shot = { duration = 2.5 }, -- the 2 s shot and a moment after it
    -- Rain of Fire: flames fall from above, aslant.
    rain_of_fire = {
        particles = { "flame", motion = "fall", angle = 20, area = { -0.1, 0.98, 0.8, 1.05 }, loop = 0.22,
                      life = 1.1, size = 0.18 },
    },
    -- Icicles: bursts of icicles shot from the ice minigun's barrel, out to the right.
    icicles = {
        particles = { "icicle", motion = "drift", area = { 0.88, 0.13, 0.9, 0.16 }, distance = 0.45, count = 3,
                      every = 0.12, loop = 0.75, life = 0.35, size = 0.2 },
    },

    -- Now and then a random variant plays, then the picture is back to idle.
    idle = {
        variants = {
            gap = FURAS_TUNING.idleVariants,
            { "idle_yawn", 2, name = "Yawning", blink = { 0.15, 0.45, 0.15, 0.45, 0.15 } }, -- three blinks after the yawn
            { "idle_ear", 0.6, name = "Ear twitch" },
            { "idle_look", 2, 3, name = "Looking around" },
            { "idle_look", 2, 3, name = "Looking around", mirror = true },
            { "idle_stretch", 2.5, name = "Stretching" },
            { "idle_groom", 2, 3, name = "Grooming" },
            { "idle_doze", 3, 4, name = "Dozing" },
            { "idle_hum", 3, name = "Humming", particles = { "note", motion = "grow", area = { 0.5, 0.3, 0.54, 0.33 }, loop = 0.8,
                                           life = 1.6, size = 0.2 } },
        },
        -- About every 4 minutes in idle, at uneven times.
        scenes = {
            pause = FURAS_TUNING.idleScenes.pause, mean = FURAS_TUNING.idleScenes.mean,
            -- Holds up an "LFM" sign, looks left and right for a group, gives up.
            { name = "LFM sign", steps = {
                { "idle_lfm", 1.5, 2.5 }, { "idle_lfm_look", 1.5, 2.5 },
                { "idle_lfm", 1.5, 2.5 }, { "idle_lfm_look", 1.5, 2.5 },
                { "idle_lfm", 1.5, 2.5 }, { "idle_lfm_look", 1.5, 2.5 },
                { "idle_lfm_giveup", 2.5 },
            } },
            -- Dozes off, then wakes with a start: trembles, "!" above the head.
            { name = "Waking up with a start", steps = {
                { "idle_doze", 4, 6 },
                { "idle_wake", 0.6, shake = 0.012, mark = "quest_accept" },
                { "idle_wake", 1.5, 2 },
            } },
            -- Movie night: eats popcorn, turns its back to watch "the game", kernels flying out
            -- to the sides, then sits with an empty box.
            { name = "Movie night", steps = {
                { "idle_popcorn", 2, 3 },
                { "idle_popcorn_back", 4, 6,
                  particles = { "popcorn", motion = "spray", area = { 0.1, 0.3, 0.16, 0.38 }, mirror = true,
                                count = 2, every = 0.2, loop = { 0.3, 0.8 }, life = 0.8, size = 0.13 } },
                { "idle_popcorn_empty", 2.5 },
            } },
            -- Bubble gum: the bubble grows from the little one in its mouth until it pops all
            -- over its face; the cat startles, then blinks twice in shock.
            { name = "Bubble gum", steps = {
                { "idle_gum", 1.5, 2 },
                { "idle_gum", 3, 4, grow = { "gum_bubble", x = 0.47, y = 0.318, from = 0.114, to = 0.64 } },
                { "idle_gum_popped", 0.4, shake = 0.015 },
                { "idle_gum_popped", 2, 2.5 },
            }, blink = { 0.15, 0.45, 0.15 } },
            -- A butterfly flies in (seen from above, turned along its path like the sweat drops,
            -- flying level at the end, when it lands), sits on the nose (seen from the side) and
            -- flies off; the cat squints at it cross-eyed all along.
            { name = "Butterfly", steps = {
                -- lands with its middle on the middle of the nose
                { "idle_crosseyed", 3, fly = { "butterfly_open", face = 90, size = 0.24, land = true,
                  path = { { -0.2, 0.85 }, { 0.05, 0.85 }, { 0.2, 0.401 }, { 0.456, 0.401 } } } },
                { "idle_crosseyed", 4, 6, fly = { "butterfly_closed", size = 0.24, at = { 0.456, 0.5 } } }, -- legs on the nose
                { "idle_crosseyed", 2, fly = { "butterfly_open", face = 90, size = 0.24, leave = true,
                  path = { { 0.456, 0.401 }, { 0.65, 0.42 }, { 0.85, 0.7 }, { 1.3, 1.0 } } } },
            } },
            -- Blows soap bubbles out of the ring by its mouth.
            { "idle_bubbles", 5, 6, name = "Soap bubbles", particles = { "bubble", motion = "rise", area = { 0.35, 0.3, 0.4, 0.34 },
                                                 count = 2, every = 0.3, loop = { 0.6, 1.2 }, life = 2,
                                                 height = 0.45, size = 0.08 } },
        },
    },

    -- One-time events
    -- Rays pulse around the head; confetti bursts out to the sides and falls.
    levelup = {
        duration = 6,
        parts = { { "levelup_rays", x = 0.5, y = 0.36, pop = 0.3, motion = "pulse", amount = 0.12, period = 0.8 } },
        particles = { "confetti_red", "confetti_green", "confetti_blue", "confetti_yellow", motion = "spray",
                      area = { 0.25, 0.75, 0.75, 0.9 }, count = 8, every = 0.03, loop = 0.3, life = 1.0, size = 0.1 },
    },
    roll_won     = { duration = 5 },
    bags_full    = { duration = 3, shake = 0.01 },
    auction_sold = { duration = 5 },
    -- Gardening: water drips from the can's spout, aslant to the left.
    gardening = {
        duration = 4,
        particles = { "sweat", motion = "fall", angle = -25, area = { 0.38, 0.12, 0.42, 0.15 }, count = 2,
                      every = 0.1, loop = 0.3, life = 0.5, size = 0.06 },
    },
    skill_up     = {
        particles = { "sparkle", motion = "pop", area = { 0.1, 0.6, 0.9, 0.95 }, count = 4, every = 0.25,
                      loop = 1.2, life = 0.8, size = 0.1 },
    },
    victory      = {
        duration = 6,
        particles = { "sparkle", motion = "pop", area = { 0.66, 0.66, 0.98, 0.9 }, count = 3, every = 0.2,
                      loop = 0.8, life = 0.7, size = 0.09 },
    },
    defeat       = { duration = 5 },
    wave         = {
        duration = 3,
        parts = { { "wave_hand", x = 0.24, y = 1, attached = true, motion = "swing", angle = 12, period = 0.7 } },
    },
    pet          = {
        duration = 3, -- counted from the last click
        squash = { depth = 0.18, widen = 0.55, time = 1 },
        particles = { "heart", motion = "rise", area = { 0.07, 0.2, 0.27, 0.45 }, mirror = true,
                      count = 4, delay = 0.8, life = 1.6 },
    },
    dance        = {
        duration = 8,
        { "dance_1", 0.5 },
        { "dance_1", 0.5, mirror = true },
        { "dance_1", 0.5 },
        { "dance_2", 0.2 },
        { "dance_2", 0.2, mirror = true },
    },
}

FURAS_ANIMATIONS.emote_sleep = { particles = FURAS_ANIMATIONS.afk.particles }
FURAS_ANIMATIONS.asleep = { image = "emote_sleep", particles = FURAS_ANIMATIONS.afk.particles }
FURAS_ANIMATIONS.sleep = { image = "afk", particles = FURAS_ANIMATIONS.afk.particles }

-- Quest symbol ("quest_accept" = "!", "quest_done" = "?") that pops up above the head over
-- any state: x, y = its middle (fractions of the picture from the bottom-left), size =
-- fraction of the picture, life = seconds it stays.
FURAS_MARK = { x = 0.5, y = 1.02, size = 0.3, life = 2.5 }
