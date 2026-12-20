-- A cat's picture in any frame: the state's image, blinking, animation frames and variants. Each
-- cat (F.NewCat) has its own state, clocks and random choices; what it shows comes from
-- Animations.lua and the settings. See Core.lua for how the files work together.

local F = FURAS
local IMAGE_DIR, RandomBetween = F.IMAGE_DIR, F.RandomBetween

local function FrameDuration(f)
    if f[3] then return RandomBetween(f[2], f[3]) end
    return f[2]
end

-- The state's own picture: Animations.lua `image`, or the state's name; now and then its
-- `rare` picture instead, drawn once when the state comes on screen.
local function OwnImage(state)
    local animation = FURAS_ANIMATIONS[state.key]
    local rare = animation and animation.rare
    if rare and FURAS_IMAGES[rare[1]] and math.random() < rare[2] then return rare[1] end
    return animation and animation.image or state.key
end

-- The holiday on today (FURAS_HOLIDAYS, by the computer's date), or nil.
local function Holiday()
    local today = tonumber(date("%m%d"))
    for i = 1, table.getn(FURAS_HOLIDAYS) do
        local h = FURAS_HOLIDAYS[i]
        if h.from <= h.to and today >= h.from and today <= h.to
            or h.from > h.to and (today >= h.from or today <= h.to) then -- over the new year
            return h[1]
        end
    end
end

-- The picture as shown: its festive version (X_<holiday>) on a holiday, when it exists and
-- Seasonal look is on.
local function Seasonal(image)
    local holiday = FurasConfig.seasonal and Holiday()
    local festive = holiday and image .. "_" .. holiday
    if festive and FURAS_IMAGES[festive] then return festive end
    return image
end

-- A variant or scene the menu has not switched off.
local function Enabled(v)
    return not (v.name and FurasConfig.animationsOff[v.name])
end

-- One of these (variants or scenes) at random, but not `skip` unless it is the only one left;
-- nil when all are switched off.
local function PickEnabled(list, skip)
    local found = {}
    for i = 1, table.getn(list) do
        if list[i] ~= skip and Enabled(list[i]) then table.insert(found, list[i]) end
    end
    if table.getn(found) > 0 then return found[math.random(table.getn(found))] end
    if skip and Enabled(skip) then return skip end
end

-- A step's picture: its image, or one of its images at random; nil when missing.
local function StepImage(step)
    local images = step[1]
    if type(images) == "string" then return FURAS_IMAGES[images] and images end
    local found = {}
    for _, name in ipairs(images) do
        if FURAS_IMAGES[name] then table.insert(found, name) end
    end
    if table.getn(found) > 0 then return found[math.random(table.getn(found))] end
end

-- A new cat filling `parent`:
--   cat.ShowState(state)     puts a state (F.states) on screen; cat.state is the one shown
--   cat.StartEffects()       plays the state's effects again (a one-time event happened again)
--   cat.Step(elapsed)        moves everything on; call it every frame
--   cat.RefreshPicture()     the menu's Seasonal look was switched
--   cat.PlayAnimation(v)     plays a variant or scene now (the menu's Test; only your own cat)
--   cat.PlayScene(index)     plays scene `index` of the state on screen (a party member's cat)
--   cat.ShowMark(image)      shows a quest symbol above the head
--   cat.SetHand(color)       tints the hand of pictures that have one (Images/<picture>_tint,
--                            e.g. pet_tint): a party member's class colour { r, g, b }, or nil
-- and can be given:
--   cat.remote = true        its scenes come only from cat.PlayScene (its owner's cat picks them)
--   cat.OnScene(key, index)  called when it starts scene `index` of state `key` on its own
function F.NewCat(parent)
    local cat = { frame = parent }

    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints(parent)
    cat.texture = texture

    -- A picture's hand (Images/<picture>_tint: the hand's fill, white) in a colour, over the
    -- picture, whose outlines stay; it follows the picture when it is squashed. (_hand is taken:
    -- moving parts, e.g. wave_hand.)
    local hand = parent:CreateTexture(nil, "OVERLAY")
    hand:SetAllPoints(texture)
    hand:Hide()
    local handColor

    -- Shown instead of the picture when an image is missing.
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    label:SetPoint("CENTER", parent, "CENTER", 0, 0)
    cat.label = label

    F.AddEffects(cat) -- Effects.lua

    ---------------------------------------------------------------------------
    -- Picture and blinking
    ---------------------------------------------------------------------------

    local imageName, imageMirror -- picture of the current frame
    local eyesClosed = false
    local blinkStyle, blinkStep, blinkLeft
    cat.hasPicture = false -- the state's picture is shown (not its name); moving parts need it

    local function BlinkImage()
        local name = imageName and imageName .. "_blink"
        return name and FURAS_IMAGES[name] and name
    end

    local function DrawHand()
        local name = handColor and imageName and imageName .. "_tint"
        if name and FURAS_IMAGES[name] and cat.hasPicture then
            hand:SetTexture(IMAGE_DIR .. name)
            hand:SetVertexColor(handColor.r, handColor.g, handColor.b)
            hand:Show()
        else
            hand:Hide()
        end
    end

    function cat.SetHand(color)
        handColor = color
        DrawHand()
    end

    local function Draw()
        if not imageName then return end
        local name = eyesClosed and BlinkImage() or imageName
        if FURAS_IMAGES[name] then
            texture:SetTexture(IMAGE_DIR .. name)
            if imageMirror then
                texture:SetTexCoord(1, 0, 0, 1)
            else
                texture:SetTexCoord(0, 1, 0, 1)
            end
            texture:Show()
            cat.hasPicture = true -- moving parts show from the next step
            label:Hide()
        else
            texture:Hide()
            cat.hasPicture = false
            cat.HideParts()
            label:SetText(cat.state.label)
            label:Show()
        end
        DrawHand()
    end

    local function ShowImage(name, mirror)
        imageName, imageMirror = name, mirror
        Draw()
    end

    -- Blinking has its own clock, so it does not depend on states or animation frames.
    local function WaitForBlink()
        blinkStyle = FURAS_BLINK.styles[math.random(table.getn(FURAS_BLINK.styles))]
        blinkStep = 0
        blinkLeft = RandomBetween(FURAS_BLINK.gap[1], FURAS_BLINK.gap[2])
        if eyesClosed then
            eyesClosed = false
            Draw()
        end
    end

    local function StepBlink(elapsed)
        if not FurasConfig.blink then -- switched off in the menu
            if eyesClosed then WaitForBlink() end
            return
        end
        blinkLeft = blinkLeft - elapsed
        if blinkLeft > 0 then return end
        blinkStep = blinkStep + 1
        if blinkStep > table.getn(blinkStyle) then
            WaitForBlink()
            return
        end
        blinkLeft = blinkStyle[blinkStep]
        eyesClosed = not eyesClosed
        if BlinkImage() then Draw() end
    end

    WaitForBlink()

    -- Plays a blink style soon (e.g. after a yawn) instead of waiting for the next random blink.
    local function BlinkSeries(style)
        blinkStyle, blinkStep, blinkLeft = style, 0, 0.3
        eyesClosed = false
    end

    ---------------------------------------------------------------------------
    -- Animation frames and variants
    ---------------------------------------------------------------------------

    local animFrames         -- the state's frame list from Animations.lua, or nil for a single image
    local frameIndex, frameLeft

    local function ShowFrame(index)
        frameIndex = index
        frameLeft = FrameDuration(animFrames[index])
        ShowImage(animFrames[index][1], animFrames[index].mirror)
    end

    local function StepAnimation(elapsed)
        if not animFrames then return end
        frameLeft = frameLeft - elapsed
        if frameLeft > 0 then return end
        if frameIndex < table.getn(animFrames) then
            ShowFrame(frameIndex + 1)
        else
            ShowFrame(1)
        end
    end

    -- Variants (Animations.lua `variants`): now and then another picture instead of the state's own,
    -- or a few pictures one after another (`steps`).
    local variants          -- variant settings of the current state, or nil
    local variant           -- variant on screen, or nil
    local variantStep       -- its step on screen (a variant without `steps` is its own single step)
    local variantLeft       -- seconds until the next variant, or until the step on screen ends

    local ownImage, baseImage -- the state's own picture, and the one shown (festive on holidays)
    -- Seasonal look switched in the menu: the picture on screen follows at once.
    function cat.RefreshPicture()
        if not ownImage then return end
        local shown = baseImage
        baseImage = Seasonal(ownImage)
        if imageName == shown then ShowImage(baseImage) end
    end

    local function WaitForVariant()
        variant = nil
        if variants then variantLeft = RandomBetween(variants.gap[1], variants.gap[2]) end
    end

    -- Scenes (Animations.lua `scenes`): variants that come much more rarely, at uneven times.
    -- Each list of scenes has its own clock, which runs only while its state is on screen.
    local scenes            -- scenes of the current state, or nil
    local clock             -- their clock: left = seconds until the next scene, last = the last scene
    local clocks = {}       -- clock of each list of scenes, kept while other states show

    local function InScene()
        return scenes and variant and variant == clock.last
    end

    -- At least `pause`, then a random wait with a long tail (exponential) of `mean` on average.
    local function WaitForScene()
        clock.left = scenes.pause - scenes.mean * math.log(1 - math.random())
    end

    -- Shows step `index` of the variant on screen; false when there is no such step or its
    -- picture is missing.
    local function ShowStep(index)
        local step
        if variant.steps then
            step = variant.steps[index]
        elseif index == 1 then
            step = variant
        end
        local image = step and StepImage(step)
        if not image then return false end
        variantStep, variantLeft = index, FrameDuration(step)
        ShowImage(image, step.mirror)
        cat.StartStepEffects(step, variantLeft) -- a variant without steps is its own single step
        return true
    end

    -- Puts a variant or a scene on screen; false (and nothing on screen) when its picture is missing.
    local function StartVariant(picked)
        variant = picked
        if not ShowStep(1) then
            variant = nil
            return false
        end
        return true
    end

    -- Plays this variant or scene of the state on screen now, even when switched off (the menu's
    -- Test buttons); a scene counts as played.
    -- The menu's preview (F.PreviewState) lasts until it ends.
    local previewed

    -- The number of `picked` among the state's scenes, or nil.
    local function SceneIndex(picked)
        if not scenes then return end
        for i = 1, table.getn(scenes) do
            if scenes[i] == picked then return i end
        end
    end

    function cat.PlayAnimation(picked)
        if variant then cat.EndStepEffects() end
        if SceneIndex(picked) then clock.last = picked end
        if StartVariant(picked) then
            previewed = picked
        else
            WaitForVariant()
            F.EndPreview()
        end
    end

    -- Plays scene `index` of the state on screen now, unless the menu switched it off.
    function cat.PlayScene(index)
        local picked = scenes and scenes[index]
        if not (picked and Enabled(picked)) then return end
        if variant then cat.EndStepEffects() end
        clock.last = picked
        if not StartVariant(picked) then
            WaitForVariant()
            ShowImage(baseImage)
        end
    end

    local function StepVariant(elapsed)
        if scenes and not InScene() and not cat.remote then clock.left = clock.left - elapsed end
        if variant then
            variantLeft = variantLeft - elapsed
            if variantLeft > 0 or ShowStep(variantStep + 1) then return end
            if variant.blink then BlinkSeries(variant.blink) end
            cat.EndStepEffects()
            if InScene() then WaitForScene() end
            local ended = variant
            WaitForVariant() -- a full gap after a scene too
            ShowImage(baseImage)
            if ended == previewed then
                previewed = nil
                F.EndPreview()
                return
            end
            if not (scenes and clock.left <= 0) then return end
        end
        if scenes and clock.left <= 0 then -- waits for a variant on screen to end first (same frame)
            clock.last = PickEnabled(scenes, clock.last) -- any scene but the last one
            if clock.last and StartVariant(clock.last) then
                if cat.OnScene then cat.OnScene(cat.state.key, SceneIndex(clock.last)) end
                return
            end
            WaitForScene()
        end
        if not variants then return end
        variantLeft = variantLeft - elapsed
        if variantLeft > 0 then return end
        local picked = PickEnabled(variants)
        if not (picked and StartVariant(picked)) then WaitForVariant() end
    end

    -- `alpha = { from, to }`: opacity going from one to the other over the state's `duration`.
    local fade, fadeTime, fadeSeconds

    local function StepFade(elapsed)
        if not fade then return end
        fadeTime = math.min(fadeTime + elapsed, fadeSeconds)
        texture:SetAlpha(fade[1] + (fade[2] - fade[1]) * fadeTime / fadeSeconds)
        if fadeTime == fadeSeconds then fade = nil end
    end

    -- Shows the picture or frames of a state that has just come on screen, and its variants.
    local function ShowPicture(state)
        local animation = FURAS_ANIMATIONS[state.key]
        local alpha = animation and animation.alpha or 1
        fade = nil
        if type(alpha) == "table" then
            fade, fadeTime, fadeSeconds = alpha, 0, animation.duration
            alpha = alpha[1]
        end
        texture:SetAlpha(alpha)
        if InScene() then WaitForScene() end -- cut short: a new wait, as after a whole scene
        scenes = animation and animation.scenes
        clock = scenes and clocks[scenes]
        if scenes and not clock then
            clock = {}
            clocks[scenes] = clock
            WaitForScene()
        end
        variant, variants, previewed = nil, animation and animation.variants, nil
        if variants then WaitForVariant() end
        ownImage = OwnImage(state)
        baseImage = Seasonal(ownImage)
        if animation and animation[1] then
            animFrames = animation
            ShowFrame(1)
        else
            animFrames = nil
            ShowImage(baseImage)
        end
    end

    -- Puts a state on screen, with its effects.
    function cat.ShowState(state)
        cat.state = state
        cat.StopEffects(FURAS_ANIMATIONS[state.key])
        cat.StartEffects()
        ShowPicture(state)
    end

    function cat.Step(elapsed)
        StepAnimation(elapsed)
        StepVariant(elapsed)
        StepBlink(elapsed)
        StepFade(elapsed)
        cat.StepEffects(elapsed)
    end

    return cat
end
