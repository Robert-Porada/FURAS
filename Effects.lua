-- Effects of the state on screen (Animations.lua): moving parts, squash and shake, particles;
-- and the quest symbol, which shows over any state. Each cat has its own (F.AddEffects). See
-- Core.lua for how the files work together.

local F = FURAS
local IMAGE_DIR, DEGREE, RandomBetween = F.IMAGE_DIR, F.DEGREE, F.RandomBetween

-- Draws a texture's picture scaled by `scale` and turned (cos, sin of the angle) around point
-- (px, py) of the picture, then moved by (dx, dy) - all in fractions of the picture, 0, 0 =
-- top-left, y down. It only changes texture coordinates: the texture stays where it is and
-- reaches `margin` pictures past each edge of the picture (default 0); what moves past the
-- texture's edges is cut off. Outside the image its edge pixels repeat, so a part cut off by
-- the picture's edge (an arm) still reaches that edge, and a part with transparent edges
-- simply disappears. Positive angles turn the picture clockwise on screen.
local function Transform(tex, px, py, dx, dy, scale, cos, sin, margin)
    -- Picture point (x, y) shows texture point pivot + turned ((x, y) - pivot - d) / scale,
    -- which is (bx + c * x + s * y, by - s * x + c * y).
    local c, s = cos / scale, sin / scale
    local ox, oy = px + dx, py + dy -- where the pivot ends up
    local bx, by = px - c * ox - s * oy, py + s * ox - c * oy
    -- The texture's corners are picture points (lo, lo), (lo, hi), (hi, lo) and (hi, hi).
    local lo, hi = -(margin or 0), 1 + (margin or 0)
    tex:SetTexCoord(bx + (c + s) * lo, by + (c - s) * lo, bx + c * lo + s * hi, by - s * lo + c * hi,
        bx + c * hi + s * lo, by - s * hi + c * lo, bx + (c + s) * hi, by + (c - s) * hi)
end

local function Rotate(tex, angle, px, py)
    Transform(tex, px, py, 0, 0, 1, math.cos(angle * DEGREE), math.sin(angle * DEGREE))
end

local PRESS = 0.18         -- part of squash.time spent pressing down
local WIDEN_LAG = 0.03     -- the sides follow the height a moment later, in seconds
local MAX_PARTICLES = 8    -- on one cat at a time
local PARTICLE_SIZE = 0.16 -- default size, as a fraction of the picture
local PACE_TIME = 0.5      -- grass that changes speed gets most of the way there in this many seconds
local PART_MARGIN = 1      -- a part that is not `attached` may go this many pictures past each edge

-- Seconds between bursts: `loop`, or a random time within it when it is { min, max }.
local function LoopTime(loop)
    if type(loop) == "table" then return RandomBetween(loop[1], loop[2]) end
    return loop
end

-- Grows from nothing to full size in `time` seconds, with a small overshoot.
local function PopScale(age, time)
    local x = math.min(1, age / time) - 1
    return 1 + 2.7 * x * x * x + 1.7 * x * x
end

-- Each motion gives a particle's position (fractions of the picture from its bottom-left),
-- scale and alpha, and optionally the cosine and sine of its turn (as in Transform).
-- p goes from 0 to 1 over the particle's life (stays 0 without `life`).
local MOTIONS = {
    -- Floats up swaying, slower and slower, and fades out (hearts, bubbles); `height` = how far.
    rise = function(dot, p, config)
        return dot.x + 0.04 * math.sin((dot.phase + 300 * dot.age) * DEGREE),
            dot.y + (config.height or 0.55) * (1 - (1 - p) * (1 - p)),
            PopScale(dot.age, 0.25), math.min(1, (1 - p) / 0.3)
    end,
    -- Goes straight to the right, `distance` (default: across the picture) over its `life`,
    -- fading in and out (grass while running, icicles shot). Its picture's bottom edge stays at
    -- its y, whatever its size, so all of them stand on the same line.
    drift = function(dot, p, config)
        return dot.x + (config.distance or 1) * p, dot.y + dot.size / 2, 1, math.min(1, p / 0.15, (1 - p) / 0.15)
    end,
    -- Circles around the middle of `area`; bigger at the front (bottom) of the circle (stars).
    orbit = function(dot, p, config)
        local a = config.area
        local angle = (dot.phase + 300 * dot.age) * DEGREE
        local front = math.sin(angle)
        return (a[1] + a[3]) / 2 + (a[3] - a[1]) / 2 * math.cos(angle),
            (a[2] + a[4]) / 2 + (a[4] - a[2]) / 2 * front,
            PopScale(dot.age, 0.3) * (1 - 0.25 * front), 1
    end,
    -- Jumps out, bobs gently in place and fades out (quest symbols).
    pop = function(dot, p)
        return dot.x, dot.y + 0.02 * math.sin(300 * dot.age * DEGREE),
            PopScale(dot.age, 0.3), math.min(1, (1 - p) / 0.2)
    end,
    -- Flies out to its side and falls (sweat drops), turned along its path: the picture's
    -- bottom (the round end of a drop) leads, its top trails.
    spray = function(dot, p)
        local vx, vy = dot.side * 0.4, 0.6 - 2.4 * dot.age -- speed: derivative of the position
        local speed = math.sqrt(vx * vx + vy * vy)
        return dot.x + dot.side * 0.4 * dot.age, dot.y + 0.6 * dot.age - 1.2 * dot.age * dot.age,
            PopScale(dot.age, 0.15), math.min(1, (1 - p) / 0.3), -vy / speed, -vx / speed
    end,
    -- Falls straight down and fades out (rain); with `angle` (degrees, + to the right) it falls
    -- aslant, turned along its path with the picture's bottom leading (flames of Rain of Fire).
    fall = function(dot, p, config)
        local alpha = math.min(1, (1 - p) / 0.3)
        if not config.angle then return dot.x, dot.y - 0.7 * dot.age, 1, alpha end
        local sin, cos = math.sin(config.angle * DEGREE), math.cos(config.angle * DEGREE)
        return dot.x + sin * 0.7 * dot.age, dot.y - cos * 0.7 * dot.age, 1, alpha, cos, -sin
    end,
    -- Floats up to the side, growing, and fades in and out (the "z" of sleep; needs `life`).
    grow = function(dot, p)
        return dot.x + 0.12 * p, dot.y + 0.16 * p, 0.6 + 0.7 * p, math.min(1, p / 0.15, (1 - p) / 0.3)
    end,
}

-- Point at e (0 to 1) on a curve from path[1] to path[4], pulled towards path[2] and path[3]
-- (Bezier); `shift` moves the points: x by shift[1..4], y by shift[5..8] (random flights).
local NO_SHIFT = {}
local function Bezier(path, e, shift)
    shift = shift or NO_SHIFT
    local u = 1 - e
    local w1, w2, w3, w4 = u * u * u, 3 * u * u * e, 3 * u * e * e, e * e * e
    local a, b, c, d = path[1], path[2], path[3], path[4]
    return w1 * (a[1] + (shift[1] or 0)) + w2 * (b[1] + (shift[2] or 0)) + w3 * (c[1] + (shift[3] or 0))
            + w4 * (d[1] + (shift[4] or 0)),
        w1 * (a[2] + (shift[5] or 0)) + w2 * (b[2] + (shift[6] or 0)) + w3 * (c[2] + (shift[7] or 0))
            + w4 * (d[2] + (shift[8] or 0))
end

local function Wave(t, period) -- from -1 to 1 and back, starting at 0
    return math.sin(360 * t / period * DEGREE)
end

local PART_MOTIONS = {
    swing = function(part, t) return 0, 0, part.angle * Wave(t, part.period), 1 end,
    bob = function(part, t) return 0, -part.amount * Wave(t, part.period), 0, 1 end,
    sway = function(part, t) return part.amount * Wave(t, part.period), 0, 0, 1 end,
    hop = function(part, t) return 0, -part.amount * math.abs(Wave(t, 2 * part.period)), 0, 1 end,
    -- Grows and shrinks around its point (rays of light).
    pulse = function(part, t) return 0, 0, 0, 1, 1 + part.amount * (1 - math.cos(360 * t / part.period * DEGREE)) / 2 end,
    -- Trembles in place, like the whole picture's shake; `phase` makes parts tremble differently.
    shake = function(part, t)
        local a = (t + (part.phase or 0)) * 360 * DEGREE
        return part.amount * (math.sin(a * 13) + math.sin(a * 7.3)) / 2,
            part.amount * (math.sin(a * 11) + math.sin(a * 5.7)) / 2, 0, 1
    end,
    -- Shows for a random time within `on` = { min, max } seconds, then hides for one within `off`,
    -- again and again; it starts hidden (lightning).
    flicker = function(part, t, s)
        if not s.switch then s.shown, s.switch = false, RandomBetween(part.off[1], part.off[2]) end
        while t >= s.switch do
            s.shown = not s.shown
            local range = s.shown and part.on or part.off
            s.switch = s.switch + RandomBetween(range[1], range[2])
        end
        return 0, 0, 0, s.shown and 1 or 0
    end,
    -- Along a curve (Bezier) from path[1] to path[4], pulled towards path[2] and path[3],
    -- slower and slower and shrinking, as if left behind; fades in quickly and out towards the
    -- end, again and again. After `turn` of the flight it goes behind the picture.
    -- With `rest`, each flight comes after a random pause, takes a random time around `period`
    -- and has its path points shifted by up to `wobble` (kept in `s` until the next flight).
    fly = function(part, t, s)
        local p
        if part.rest then
            if not s.start then s.start, s.time = t + RandomBetween(0, part.period), part.period end
            p = (t - s.start) / s.time
            if p >= 1 then
                s.start, s.time = t + RandomBetween(part.rest[1], part.rest[2]), part.period * RandomBetween(0.85, 1.15)
                for k = 1, 8 do s[k] = RandomBetween(-1, 1) * (part.wobble or 0) end
                p = (t - s.start) / s.time
            end
            if p < 0 then return 0, 0, 0, 0 end -- resting
        else
            p = math.mod(t / part.period + (part.phase or 0), 1)
        end
        local e = 1 - (1 - p) * (1 - p)
        local x, y = Bezier(part.path, e, s)
        return x - part.x, y - part.y, 0, math.min(1, p / 0.1, (1 - p) / 0.4), 1.5 - 1.2 * e,
            part.turn and p >= part.turn
    end,
}

-- Gives a cat (Picture.lua) its effects: adds StartEffects, StopEffects, StepEffects, HideParts,
-- StartStepEffects, EndStepEffects and ShowMark to it.
function F.AddEffects(cat)
    local frame, texture = cat.frame, cat.texture

    -- The picture's size in pixels, read once per frame and when effects start (not by every
    -- particle and part).
    local picture
    local function ReadSize() picture = frame:GetWidth() end

    ---------------------------------------------------------------------------
    -- Body: squash and shake
    ---------------------------------------------------------------------------

    -- Body effects move the whole picture (Animations.lua `squash` and `shake`).
    -- Squash: each restart snaps the picture back to full size, presses it down from its
    -- bottom edge, then lets it spring back like jelly. Shake: trembles while the state lasts.
    local squash, squashTime
    local shake, shakeTime

    -- How much shorter the picture is t seconds after the start (0.1 = 10%).
    local function DepthAt(t)
        local press = PRESS * squash.time
        if t < 0 then return 0 end
        if t < press then
            return squash.depth * math.sin(90 * t / press * DEGREE)
        end
        -- Damped spring that starts at full depth without a jolt.
        local u = t - press
        local angle = 360 * u / (0.45 * squash.time) * DEGREE
        return squash.depth * math.exp(-4.67 * u / squash.time) * (math.cos(angle) + 0.334 * math.sin(angle))
    end

    local function StopBody()
        squash, shake = nil, nil
        texture:ClearAllPoints()
        texture:SetAllPoints(frame)
    end

    local function StepBody(elapsed)
        if not squash and not shake then return end
        local size = picture
        local width, height, dx, dy = size, size, 0, 0
        if squash then
            squashTime = squashTime + elapsed
            if squashTime > squash.time then
                squash = nil
                if not shake then
                    StopBody()
                    return
                end
            else
                width = size * (1 + squash.widen * DepthAt(squashTime - WIDEN_LAG))
                height = size * (1 - DepthAt(squashTime))
            end
        end
        if shake then
            shakeTime = shakeTime + elapsed
            -- Two fast, unrelated waves per axis look like nervous trembling.
            local t = shakeTime * 360 * DEGREE
            dx = size * shake * (math.sin(t * 13) + math.sin(t * 7.3)) / 2
            dy = size * shake * (math.sin(t * 11) + math.sin(t * 5.7)) / 2
        end
        texture:SetPoint("BOTTOM", frame, "BOTTOM", dx, dy) -- replaces its BOTTOM anchor
        texture:SetWidth(width)
        texture:SetHeight(height)
    end

    ---------------------------------------------------------------------------
    -- Particles
    ---------------------------------------------------------------------------

    -- Particles (Animations.lua `particles`): copies of a small picture that move on their own.
    local particles            -- particle settings of the current state, or nil
    local pool = {}            -- particle textures; `age` is nil while unused
    local queue = {}           -- seconds until each waiting particle appears
    local spawned = 0          -- particles spawned since the state started
    local burstLeft            -- seconds until the next burst (`loop`), or nil
    local pace = 1             -- their speed now, as a share of their own (see CarryOn)
    local images = {}          -- the particles' pictures that exist; each new one takes one at random

    -- Emptied in place, not made anew. table.remove, not `= nil`: Lua 5.0 remembers the size set by
    -- table.insert, so the next insert would leave a hole at the start.
    local function ClearQueue()
        while table.getn(queue) > 0 do table.remove(queue) end
    end

    -- Puts a particle-like texture (its middle at x, y: fractions of the picture from the
    -- bottom-left) on screen with the given size (fraction of the picture) and alpha.
    local function Place(tex, x, y, size, alpha)
        tex:SetPoint("CENTER", frame, "BOTTOMLEFT", x * picture, y * picture) -- replaces its CENTER anchor
        tex:SetWidth(picture * size)
        tex:SetHeight(picture * size)
        tex:SetAlpha(alpha)
    end

    -- The grass of running goes on when only its speed changes (the stages of Plainsrunning): what
    -- is on screen stays where it is and gets faster or slower little by little.
    local function CarriesOn(config)
        return particles and config and config ~= particles and config.motion == "drift" and config.loop
            and particles.motion == "drift" and particles.loop and config[1] == particles[1]
    end

    local function CarryOn(config)
        local change = config.life / particles.life
        for i = 1, table.getn(pool) do
            if pool[i].age then pool[i].age = pool[i].age * change end -- the same part of the way
        end
        pace = pace * change -- the same speed as a moment ago
        particles = config
    end

    local function QueueBurst(after)
        for i = 1, particles.count or 1 do
            table.insert(queue, after + (i - 1) * (particles.every or 0.2))
        end
    end

    local function Spawn()
        for i = 1, MAX_PARTICLES do
            if not pool[i] then pool[i] = frame:CreateTexture(nil, "OVERLAY") end
            local dot = pool[i]
            if not dot.age then
                local area = particles.area
                local image = images[math.random(table.getn(images))]
                if dot.image ~= image then -- pool textures are reused: set only a different picture
                    dot:SetTexture(IMAGE_DIR .. image)
                    dot.image = image
                end
                dot:SetTexCoord(0, 1, 0, 1)
                dot.age = 0
                dot.x = RandomBetween(area[1], area[3])
                dot.y = RandomBetween(area[2], area[4])
                -- left and right in turn
                if particles.mirror and math.mod(spawned, 2) == 0 then dot.x = 1 - dot.x end
                dot.side = dot.x < 0.5 and -1 or 1
                dot.size = (particles.size or PARTICLE_SIZE) * RandomBetween(0.8, 1.2)
                if particles.motion == "orbit" then
                    dot.phase = 360 * spawned / (particles.count or 1) -- evenly around the circle
                else
                    dot.phase = math.random() * 360
                end
                spawned = spawned + 1
                return dot
            end
        end
    end

    local function StepParticle(dot, elapsed)
        dot.age = dot.age + elapsed
        local life = particles.life
        if life and dot.age >= life then
            dot.age = nil
            dot:Hide()
            return
        end
        local x, y, scale, alpha, cos, sin = MOTIONS[particles.motion or "rise"](dot, life and dot.age / life or 0, particles)
        Place(dot, x, y, dot.size * scale, alpha)
        if cos then
            Transform(dot, 0.5, 0.5, 0, 0, 1, cos, sin)
        elseif particles.spin then
            Rotate(dot, particles.spin * dot.age, 0.5, 0.5)
        end
    end

    local function StepParticles(elapsed)
        if not particles then return end
        if pace ~= 1 then
            pace = pace + (1 - pace) * math.min(1, elapsed / PACE_TIME)
            elapsed = elapsed * pace
        end
        -- Old particles first, so the ones that fade out make room for new ones.
        for j = 1, table.getn(pool) do
            if pool[j].age then StepParticle(pool[j], elapsed) end
        end
        if burstLeft then
            burstLeft = burstLeft - elapsed
            if burstLeft <= 0 then
                burstLeft = burstLeft + LoopTime(particles.loop)
                QueueBurst(0)
            end
        end
        local i = 1
        while queue[i] do
            queue[i] = queue[i] - elapsed
            if queue[i] <= 0 then
                table.remove(queue, i)
                local dot = Spawn()
                if dot then
                    StepParticle(dot, 0)
                    dot:Show()
                end
            else
                i = i + 1
            end
        end
    end

    ---------------------------------------------------------------------------
    -- Moving parts
    ---------------------------------------------------------------------------

    -- Moving parts (Animations.lua `parts`): pieces cut out of the picture, each on its own
    -- texture over the whole picture, moved by its texture coordinates (Transform).
    -- Each motion gives the part's offset (dx, dy: fractions of the picture, y down), turn in
    -- degrees, alpha, and optionally its size and whether it is behind the picture, t seconds
    -- after the part appeared.
    local parts, partsTime   -- moving parts of the current state (Animations.lua), or nil
    local partTex = {}       -- texture of each of those parts, covering the whole picture
    local partBack = {}      -- for parts that `turn`: their texture behind the picture, otherwise false
    local partState = {}     -- what each part's motion remembers between steps (random flights)
    local partPools = { OVERLAY = {}, BORDER = {} } -- part textures in front of and behind the picture
    local partsAlpha = 1
    -- Hides the textures of the moving parts (they show again on the next step if they should).
    function cat.HideParts()
        for i = 1, table.getn(partTex) do partTex[i]:Hide() end
        for i = 1, table.getn(partBack) do if partBack[i] then partBack[i]:Hide() end end
    end

    local function StepParts(elapsed)
        if not parts then return end
        partsTime = partsTime + elapsed
        for i = 1, table.getn(parts) do
            local part, tex, back = parts[i], partTex[i], partBack[i]
            local t = partsTime - (part.delay or 0)
            if t < 0 or not cat.hasPicture or not FURAS_IMAGES[part[1]] then
                tex:Hide()
                if back then back:Hide() end
            else
                local dx, dy, angle, alpha, size, behind = 0, 0, 0, 1, 1, false
                local motion = PART_MOTIONS[part.motion]
                if motion then dx, dy, angle, alpha, size, behind = motion(part, t, partState[i]) end
                if part.move then dx, dy = dx + part.move[1], dy + part.move[2] end
                if back then -- draw on the texture of the side it is on now
                    if behind then
                        tex:Hide()
                        tex = back
                    else
                        back:Hide()
                    end
                end
                local scale = (part.scale or 1) * (size or 1) * (part.pop and PopScale(t, part.pop) or 1)
                local margin = 0
                if not part.attached then
                    margin = PART_MARGIN
                    tex:SetWidth(picture * (1 + 2 * margin)) -- follows the picture's size
                    tex:SetHeight(picture * (1 + 2 * margin))
                end
                Transform(tex, part.x, part.y, dx, dy, math.max(scale, 0.01),
                    math.cos(angle * DEGREE), math.sin(angle * DEGREE), margin)
                tex:SetAlpha(alpha * partsAlpha)
                tex:Show()
            end
        end
    end

    ---------------------------------------------------------------------------
    -- Quest symbol
    ---------------------------------------------------------------------------

    -- Quest symbol above the head (Animations.lua FURAS_MARK). Not a state: it shows over any
    -- state and is not stopped when the state changes.
    local mark = frame:CreateTexture(nil, "OVERLAY")
    mark.x, mark.y = FURAS_MARK.x, FURAS_MARK.y -- for MOTIONS.pop
    mark:Hide()

    local function StepMark(elapsed)
        if not mark.age then return end
        mark.age = mark.age + elapsed
        if mark.age >= FURAS_MARK.life then
            mark.age = nil
            mark:Hide()
            return
        end
        local x, y, scale, alpha = MOTIONS.pop(mark, mark.age / FURAS_MARK.life)
        Place(mark, x, y, FURAS_MARK.size * scale, alpha)
    end

    function cat.ShowMark(image)
        if not FURAS_IMAGES[image] then return end
        ReadSize()
        mark:SetTexture(IMAGE_DIR .. image)
        mark.age = 0
        StepMark(0)
        mark:Show()
    end

    ---------------------------------------------------------------------------
    -- Effects of a variant step: growing picture, flier, ... (Animations.lua `steps`)
    ---------------------------------------------------------------------------

    -- Growing picture (a gum bubble): grows from `from` to `to` (sizes as fractions of the picture)
    -- around x, y (from the bottom-left) over the step, wobbling a little; gone when the step ends
    -- (it pops).
    local growTex = frame:CreateTexture(nil, "OVERLAY")
    growTex:Hide()
    local growing, growAge, growTime

    local function StepGrowing(elapsed)
        if not growing then return end
        growAge = math.min(growAge + elapsed, growTime)
        local p = growAge / growTime
        local size = growing.from + (growing.to - growing.from) * (1 - (1 - p) * (1 - p))
        Place(growTex, growing.x, growing.y, size * (1 + 0.03 * math.sin(growAge * 900 * DEGREE)), 1)
    end

    -- Shows a growing picture for this many seconds; nil hides it.
    local function ShowGrowing(config, seconds)
        growing = config and FURAS_IMAGES[config[1]] and config
        if not growing then
            growTex:Hide()
            return
        end
        growTex:SetTexture(IMAGE_DIR .. growing[1])
        growAge, growTime = 0, seconds
        StepGrowing(0)
        growTex:Show()
    end

    -- Flier (a butterfly): flies along a curve over the step, turned so that its head (`face`)
    -- points along the path, like the sweat drops; or sits still and upright at `at`.
    local flyTex = frame:CreateTexture(nil, "OVERLAY")
    flyTex:Hide()
    local flier, flyAge, flyTime

    local function StepFlier(elapsed)
        if not flier then return end
        if not flier.path then
            Place(flyTex, flier.at[1], flier.at[2], flier.size, 1)
            return
        end
        flyAge = math.min(flyAge + elapsed, flyTime)
        local p, alpha = flyAge / flyTime, 1
        local e = p
        if flier.land then
            e, alpha = 1 - (1 - p) * (1 - p), math.min(1, p / 0.15) -- slower and slower, fades in
        elseif flier.leave then
            e, alpha = p * p, math.min(1, (1 - p) / 0.25)          -- faster and faster, fades out
        end
        local x, y = Bezier(flier.path, e)
        -- Direction of the path (its derivative); the head points this way.
        local a, b, c, d = flier.path[1], flier.path[2], flier.path[3], flier.path[4]
        local u = 1 - e
        local dx = u * u * (b[1] - a[1]) + 2 * u * e * (c[1] - b[1]) + e * e * (d[1] - c[1])
        local dy = u * u * (b[2] - a[2]) + 2 * u * e * (c[2] - b[2]) + e * e * (d[2] - c[2])
        Place(flyTex, x, y, flier.size, alpha)
        Rotate(flyTex, (flier.face or 0) - math.atan2(dy, dx) / DEGREE, 0.5, 0.5)
    end

    -- Shows a flier for this many seconds; nil hides it.
    local function ShowFlier(config, seconds)
        flier = config and FURAS_IMAGES[config[1]] and config
        if not flier then
            flyTex:Hide()
            return
        end
        flyTex:SetTexture(IMAGE_DIR .. flier[1])
        flyAge, flyTime = 0, seconds
        Rotate(flyTex, 0, 0.5, 0.5) -- upright while sitting; turned along the path in flight
        StepFlier(0)
        flyTex:Show()
    end

    -- The step whose effects are on screen (Picture.lua; a variant without steps is its own single
    -- step). Variants come only in states without a shake, squash or particles of their own, which
    -- a step's would replace (the tests check it).
    local stepOn

    -- Stops what the step started; its particles on screen live out their life.
    function cat.EndStepEffects()
        if not stepOn then return end
        if stepOn.shake then StopBody() end
        if stepOn.particles then cat.EndParticles() end
        ShowGrowing(nil)
        ShowFlier(nil)
        stepOn = nil
    end

    -- Starts a step's `shake`, `particles`, `grow`, `fly` and `mark`; `seconds` = how long it shows.
    function cat.StartStepEffects(step, seconds)
        cat.EndStepEffects()
        ReadSize()
        stepOn = step
        if step.shake then
            texture:ClearAllPoints()
            shake, shakeTime = step.shake, 0
            StepBody(0)
        end
        if step.particles then cat.StartParticles(step.particles) end
        if step.grow then ShowGrowing(step.grow, seconds) end
        if step.fly then ShowFlier(step.fly, seconds) end
        if step.mark then cat.ShowMark(step.mark) end
    end

    ---------------------------------------------------------------------------
    -- Starting and stopping
    ---------------------------------------------------------------------------

    -- `nextOne`: the settings (Animations.lua) of the state that comes, if any.
    function cat.StopEffects(nextOne)
        ShowGrowing(nil)
        ShowFlier(nil)
        stepOn = nil
        parts = nil
        cat.HideParts()
        if squash or shake then StopBody() end
        if CarriesOn(nextOne and nextOne.particles) then return end
        particles, burstLeft, spawned, pace = nil, nil, 0, 1
        ClearQueue()
        for i = 1, table.getn(pool) do
            pool[i].age = nil
            pool[i]:Hide()
        end
    end

    -- Starts (or restarts) the effects of the state being shown (cat.state): moving parts, squash
    -- and shake, particles.
    function cat.StartEffects()
        local animation = FURAS_ANIMATIONS[cat.state.key]
        if not animation then return end
        ReadSize()
        if animation.parts then
            parts, partsTime, partsAlpha = animation.parts, 0, animation.alpha or 1
            local used = { OVERLAY = 0, BORDER = 0 }
            -- A free texture from the pool of this layer, set up for the part.
            local function Take(part, layer)
                local layerPool, n = partPools[layer], used[layer] + 1
                if not layerPool[n] then layerPool[n] = frame:CreateTexture(nil, layer) end
                used[layer] = n
                local tex = layerPool[n]
                tex:ClearAllPoints()
                if part.attached then
                    tex:SetAllPoints(frame)
                else
                    tex:SetPoint("CENTER", frame, "CENTER", 0, 0)
                end
                if FURAS_IMAGES[part[1]] then tex:SetTexture(IMAGE_DIR .. part[1]) end
                return tex
            end
            for i = 1, table.getn(parts) do
                partTex[i] = Take(parts[i], parts[i].behind and "BORDER" or "OVERLAY")
                partBack[i] = parts[i].turn and Take(parts[i], "BORDER") or false
                partState[i] = {}
            end
            StepParts(0)
        end
        if animation.squash or animation.shake then
            texture:ClearAllPoints()
            if animation.squash then squash, squashTime = animation.squash, 0 end
            if animation.shake and not shake then shake, shakeTime = animation.shake, 0 end
            StepBody(0)
        end
        if animation.particles then cat.StartParticles(animation.particles) end
    end

    -- Starts particles (Animations.lua `particles`); also used by a variant that has its own.
    function cat.StartParticles(config)
        if CarriesOn(config) then
            CarryOn(config)
            return
        end
        images = {}
        for i = 1, table.getn(config) do
            if FURAS_IMAGES[config[i]] then table.insert(images, config[i]) end
        end
        if table.getn(images) == 0 then return end
        ReadSize()
        particles = config
        QueueBurst(config.delay or 0)
        if config.loop and not burstLeft then burstLeft = (config.delay or 0) + LoopTime(config.loop) end
        StepParticles(0) -- the ones without delay appear right away
    end

    -- Stops new particles; the ones on screen live out their `life` (a variant that ended).
    function cat.EndParticles()
        burstLeft = nil
        ClearQueue()
    end

    function cat.StepEffects(elapsed)
        ReadSize()
        StepParts(elapsed)
        StepBody(elapsed)
        StepParticles(elapsed)
        StepMark(elapsed)
        StepGrowing(elapsed)
        StepFlier(elapsed)
    end
end
