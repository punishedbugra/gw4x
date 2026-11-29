local IW4 = IW4

local IsValid = IsValid
local LocalPlayer = LocalPlayer
local RealTime = RealTime
local ipairs = ipairs
local next = next
local pairs = pairs
local bit_band = bit.band
local math_atan2 = math.atan2
local math_deg = math.deg
local math_floor = math.floor
local math_min = math.min
local math_random = math.random
local math_sin = math.sin
local math_sqrt = math.sqrt
local surface_DrawPoly = surface.DrawPoly
local surface_SetDrawColor = surface.SetDrawColor
local surface_SetMaterial = surface.SetMaterial

local Explosions = IW4.Explosions
local Shellshock = IW4.Shellshock

local enabled = IW4.ClientSetting("iw4_cl_explosion_effects")

local ViewEffects = {}
IW4.ViewEffects = ViewEffects

local SHAKE_SLOTS = 4
local SHAKE_PERIOD = 600
local SHAKE_PITCH, SHAKE_YAW, SHAKE_ROLL = 18, 16, 10
local SHAKE_PITCH_RATE, SHAKE_YAW_RATE, SHAKE_ROLL_RATE = 25.13274192810059, 47.1238899230957, 37.69911193847656
local PI = 3.141592741012573
local TRUNCATE_EPSILON = 9.313225746154785e-10
local NOISE_MASK = 127
local NOISE_SEED = 61
local NOISE_ROUND = 0.4999999990686774
local BLEND_FLOOR = 0.009999999776482582
local BLEND_CAP = 0.9900000095367432

local NOISE = IW4.SHOCK_NOISE
local NOISE_SIZE = #NOISE

local shakes = {}
for i = 1, SHAKE_SLOTS do shakes[i] = {start = 0, scale = 0, duration = 0, radius = 0, source = Vector(), strength = 0, faded = 0} end
local shakePhase = 0

local function UpdateShake(shake, now, viewOrigin)
    local elapsed = now - shake.start
    if elapsed < 0 or shake.duration <= elapsed then return false end
    local distance = 1
    if shake.radius > 0 then distance = 1 - viewOrigin:Distance(shake.source) / shake.radius end
    local faded = (1 - elapsed / shake.duration) * shake.scale
    if faded <= 0 then return false end
    shake.strength = distance < 0 and distance / faded or distance * faded
    shake.faded = faded
    return true
end

local function StartShake(scale, duration, source, radius, now, viewOrigin)
    local new = {start = now, scale = scale, duration = duration, radius = radius, source = source, strength = 0, faded = 0}
    UpdateShake(new, now, viewOrigin)
    local slot
    for i = 1, SHAKE_SLOTS do
        local shake = shakes[i]
        if not (shake.start <= now and now < shake.duration + shake.start) then
            slot = i
            break
        end
    end
    if slot == nil then
        local weakest = new.strength
        for i = 1, SHAKE_SLOTS do
            if shakes[i].strength < weakest then
                slot, weakest = i, shakes[i].strength
            end
        end
        if slot == nil then return end
    end
    shakes[slot] = new
end

local lastViewOrigin = Vector()

net.Receive("IW4_Earthquake", function()
    local source = net.ReadVector()
    local profile = Explosions.PROFILES[Explosions.PROFILE_IDS[net.ReadUInt(Explosions.PROFILE_BITS) + 1]]
    if profile == nil then return end
    StartShake(profile.scale, math_floor(profile.duration * 1000 + TRUNCATE_EPSILON), source, profile.radius, IW4.Now(),
        lastViewOrigin)
end)

local function ShakeAngles(angles, viewOrigin, now)
    local strongest, faded = 0, 0
    for i = 1, SHAKE_SLOTS do
        local shake = shakes[i]
        if UpdateShake(shake, now, viewOrigin) and strongest < shake.strength then
            strongest, faded = shake.strength, shake.faded
        end
    end
    if strongest <= 0 then
        shakePhase = math_random() * PI
        return
    end
    if strongest > 1 then strongest = 1 end
    local t = now / SHAKE_PERIOD
    local amount = faded * strongest
    angles.p = math_sin(t * SHAKE_PITCH_RATE + shakePhase) * amount * SHAKE_PITCH + angles.p
    angles.y = math_sin(t * SHAKE_YAW_RATE + shakePhase) * amount * SHAKE_YAW + angles.y
    angles.r = math_sin(t * SHAKE_ROLL_RATE + shakePhase) * amount * SHAKE_ROLL + angles.r
end

local function Cubic(t, p0, p1, p2, p3)
    local a = p3 - p2 + p1 - p0
    local b = p0 - p1 - a
    local c = p2 - p0
    return p1 + t * ((a * t + b) * t + c)
end

local function ShockKick(ply, now)
    local shock, start, duration = Shellshock.Get(ply)
    if shock == nil or start == 0 then return 0, 0 end
    local elapsed = now - start
    local remaining = duration - elapsed
    if elapsed < 0 or remaining <= 0 then return 0, 0 end
    local fraction = 1
    if remaining < shock.kickFadeTime then fraction = remaining / shock.kickFadeTime end
    local amplitude = fraction * ((3 - (fraction + fraction)) * fraction) * shock.kickRadius
    local u = shock.kickRate * elapsed
    local whole = math_floor(u - NOISE_ROUND + 0.5)
    local t = u - whole
    local index = bit_band(whole + NOISE_SEED * duration, NOISE_MASK)
    local p0, p1 = NOISE[index + 1], NOISE[(index + 1) % NOISE_SIZE + 1]
    local p2, p3 = NOISE[(index + 2) % NOISE_SIZE + 1], NOISE[(index + 3) % NOISE_SIZE + 1]
    return Cubic(t, p0[1], p1[1], p2[1], p3[1]) * amplitude, Cubic(t, p0[2], p1[2], p2[2], p3[2]) * amplitude
end

local function ApplyKick(angles, kickLeft, kickUp)
    if kickLeft == 0 and kickUp == 0 then return end
    angles.y = angles.y + math_deg(math_atan2(kickLeft, 1))
    angles.p = angles.p - math_deg(math_atan2(kickUp, math_sqrt(1 + kickLeft * kickLeft)))
end

local delta = Angle()
local deltaFrame = -1

function ViewEffects.Shake(ply, angles, viewOrigin)
    lastViewOrigin:Set(viewOrigin)
    if not enabled:GetBool() or not IW4.Enabled() then return end
    ShakeAngles(angles, viewOrigin, IW4.Now())
end

function ViewEffects.Kick(ply, angles)
    if not enabled:GetBool() or not IW4.Enabled() then return end
    ApplyKick(angles, ShockKick(ply, IW4.Now()))
end

function ViewEffects.Apply(ply, angles, viewOrigin)
    local p, y, r = angles.p, angles.y, angles.r
    ViewEffects.Shake(ply, angles, viewOrigin)
    ViewEffects.Kick(ply, angles)
    delta:SetUnpacked(angles.p - p, angles.y - y, angles.r - r)
    deltaFrame = FrameNumber()
end

function ViewEffects.ViewModelDelta()
    if deltaFrame ~= FrameNumber() then return nil end
    return delta
end

local FEEDBACK_SATURATION = 0.75

local feedback = {size = nil}
local saved, savedAt = false, 0

local function FeedbackTargets()
    local w, h = ScrW(), ScrH()
    local size = w .. "x" .. h
    if feedback.size ~= size then
        feedback.size = size
        feedback.saved = GetRenderTarget("iw4_shellshock_saved_" .. size, w, h)
        feedback.grey = GetRenderTarget("iw4_shellshock_grey_" .. size, w, h)
        feedback.desaturate = CreateMaterial("iw4_shellshock_desaturate_" .. size, "g_colourmodify", {
            ["$fbtexture"] = feedback.saved:GetName(),
            ["$pp_colour_addr"] = "0",
            ["$pp_colour_addg"] = "0",
            ["$pp_colour_addb"] = "0",
            ["$pp_colour_brightness"] = "0",
            ["$pp_colour_contrast"] = "1",
            ["$pp_colour_colour"] = tostring(FEEDBACK_SATURATION),
            ["$pp_colour_mulr"] = "0",
            ["$pp_colour_mulg"] = "0",
            ["$pp_colour_mulb"] = "0"
        })
        feedback.desaturate:SetTexture("$fbtexture", feedback.saved)
        feedback.blend = CreateMaterial("iw4_shellshock_blend_" .. size, "UnlitGeneric", {
            ["$basetexture"] = feedback.grey:GetName(),
            ["$translucent"] = "1",
            ["$vertexalpha"] = "1",
            ["$vertexcolor"] = "1",
            ["$ignorez"] = "1"
        })
        feedback.blend:SetTexture("$basetexture", feedback.grey)
    end
    return feedback
end

local function DrawFeedback(targets, alpha)
    render.PushRenderTarget(targets.grey)
    render.SetMaterial(targets.desaturate)
    render.DrawScreenQuad()
    render.PopRenderTarget()
    cam.Start2D()
    surface_SetMaterial(targets.blend)
    surface_SetDrawColor(255, 255, 255, alpha * 255)
    surface.DrawTexturedRect(0, 0, ScrW(), ScrH())
    cam.End2D()
end

local flash = {size = nil}
local flashSaved = false

local function FlashTargets()
    local w, h = ScrW(), ScrH()
    local size = w .. "x" .. h
    if flash.size ~= size then
        flash.size = size
        flash.shot = GetRenderTarget("iw4_shellshock_flash_" .. size, w, h)
        flash.shotMaterial = CreateMaterial("iw4_shellshock_flash_" .. size, "UnlitGeneric", {
            ["$basetexture"] = flash.shot:GetName(),
            ["$additive"] = "1",
            ["$vertexcolor"] = "1",
            ["$ignorez"] = "1"
        })
        flash.shotMaterial:SetTexture("$basetexture", flash.shot)
        flash.whiteMaterial = CreateMaterial("iw4_shellshock_white", "UnlitGeneric", {
            ["$basetexture"] = "vgui/white",
            ["$additive"] = "1",
            ["$vertexcolor"] = "1",
            ["$ignorez"] = "1"
        })
    end
    return flash
end

local function FlashEase(fraction)
    return (math_sin((fraction - 0.5) * PI) + 1) * 0.5
end

local function FlashFraction(remaining, fadeTime)
    if fadeTime <= remaining then return 1 end
    return remaining / fadeTime
end

local function DrawFlashed(shock, start, duration, now)
    local targets = FlashTargets()
    if not flashSaved then
        render.CopyRenderTargetToTexture(targets.shot)
        flashSaved = true
        return
    end
    local remaining = start + duration - now
    local white = FlashEase(FlashFraction(remaining, shock.flashWhiteFadeTime)) * 255
    local shot = FlashEase(FlashFraction(remaining, shock.flashShotFadeTime)) * 255
    local w, h = ScrW(), ScrH()
    cam.Start2D()
    surface_SetMaterial(targets.shotMaterial)
    surface_SetDrawColor(shot, shot, shot, 255)
    surface.DrawTexturedRect(0, 0, w, h)
    surface_SetMaterial(targets.whiteMaterial)
    surface_SetDrawColor(white, white, white, 255)
    surface.DrawTexturedRect(0, 0, w, h)
    cam.End2D()
end

local function BlurTime(shock, start, duration, now)
    local remaining = start + duration - now
    if start == 0 or duration <= 0 or remaining <= 0 then return 0 end
    if remaining < shock.blurFadeTime then
        return math_floor(remaining / shock.blurFadeTime * shock.blurEffectTime + TRUNCATE_EPSILON)
    end
    return shock.blurEffectTime
end

hook.Add("RenderScreenspaceEffects", "IW4_Shellshock", function()
    if IW4.PresentationBlocked() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not enabled:GetBool() or not IW4.Enabled() then
        saved, flashSaved = false, false
        return
    end
    local shock, start, duration = Shellshock.Get(ply)
    local now = IW4.Now()
    local blurTime = shock ~= nil and BlurTime(shock, start, duration, now) or 0
    if blurTime <= 0 then
        saved, flashSaved = false, false
        return
    end
    if shock.flashed then
        saved = false
        DrawFlashed(shock, start, duration, now)
        return
    end
    flashSaved = false
    local targets = FeedbackTargets()
    local now = RealTime() * 1000
    if saved then
        local elapsed = now - savedAt
        if elapsed >= 0 and elapsed < blurTime then
            local alpha = BLEND_FLOOR ^ (elapsed / blurTime)
            if alpha > BLEND_CAP then alpha = BLEND_CAP end
            DrawFeedback(targets, alpha)
        end
    end
    render.CopyRenderTargetToTexture(targets.saved)
    saved, savedAt = true, now
end)

local VIRTUAL_WIDTH = 640
local VIRTUAL_HEIGHT = 480
local VIRTUAL_ASPECT = 1.333333373069763
local DIRT_HOLD = 2000
local DIRT_CLOSE = 1000
local DIRT_SPLASH = 200
local ITEM_X, ITEM_Y, ITEM_W, ITEM_H = -682.667, -341.333, 1365.33, 682.667
local MENU = Explosions.MENU

local DIRT_MENUS = {
    [MENU.CENTER] = {
        alpha = {0, 0.02}, scale = {0.3, 0.1}, x = {0, 0}, y = {100, 0.08},
        items = {
            {material = Material("iw4/hud/fullscreen_dirt_bottom.png", "smooth"), w = ITEM_W, h = ITEM_H, splash = true},
            {material = Material("iw4/hud/fullscreen_dirt_bottom_b.png", "smooth"), w = ITEM_W, h = ITEM_H, after = true}
        }
    },
    [MENU.LEFT] = {
        alpha = {0, 0.05}, scale = {0, 0.05}, x = {-1000, 0.05}, y = {0, 0},
        items = {{material = Material("iw4/hud/fullscreen_dirt_left.png", "smooth"), w = ITEM_W, h = ITEM_H}}
    },
    [MENU.RIGHT] = {
        alpha = {0, 0.15}, scale = {0, 0.1}, x = {300, 0.1}, y = {0, 0},
        items = {{material = Material("iw4/hud/fullscreen_dirt_left.png", "smooth"), w = -ITEM_W, h = -ITEM_H}}
    }
}

local openMenus = {}

local function Lerp01(from, to, over, t)
    if t <= 0 then return from end
    if over < t then return to end
    return t * (to - from) / over + from
end

local function OpenDirt(bits, now)
    for flag in pairs(DIRT_MENUS) do
        if bit_band(bits, flag) ~= 0 then
            local state = openMenus[flag]
            if state == nil then
                state = {closes = {}}
                openMenus[flag] = state
            end
            state.openedAt, state.closingAt = now, nil
            state.closes[#state.closes + 1] = now + DIRT_HOLD
        end
    end
end

net.Receive("IW4_Dirt", function()
    if not enabled:GetBool() or not IW4.Enabled() then return end
    OpenDirt(net.ReadUInt(Explosions.MENU_BITS), IW4.Now())
end)

local quad = {{x = 0, y = 0, u = 0, v = 0}, {x = 0, y = 0, u = 1, v = 0}, {x = 0, y = 0, u = 1, v = 1},
    {x = 0, y = 0, u = 0, v = 1}}

local function DrawHandlePic(x, y, w, h, scaleX, scaleY, centerX, centerY)
    local s0, s1, t0, t1 = 0, 1, 0, 1
    if w < 0 then w, s0, s1 = -w, 1, 0 end
    if h < 0 then h, t0, t1 = -h, 1, 0 end
    local left, top = centerX + x * scaleX, centerY + y * scaleY
    local right, bottom = left + w * scaleX, top + h * scaleY
    quad[1].x, quad[1].y, quad[1].u, quad[1].v = left, top, s0, t0
    quad[2].x, quad[2].y, quad[2].u, quad[2].v = right, top, s1, t0
    quad[3].x, quad[3].y, quad[3].u, quad[3].v = right, bottom, s1, t1
    quad[4].x, quad[4].y, quad[4].u, quad[4].v = left, bottom, s0, t1
    surface_DrawPoly(quad)
end

local function UpdateMenu(state, now, dead)
    if dead and state.closingAt == nil then state.closingAt = now end
    local closes = state.closes
    for i = #closes, 1, -1 do
        if closes[i] <= now then
            table.remove(closes, i)
            if state.closingAt == nil then state.closingAt = now end
        end
    end
    return state.closingAt == nil or now - state.closingAt < DIRT_CLOSE
end

local function DrawMenu(menu, state, now)
    local t = (now - state.openedAt) * 0.001
    local alpha
    if state.closingAt ~= nil then
        alpha = Lerp01(1, 0, DIRT_CLOSE * 0.001, (now - state.closingAt) * 0.001)
    else
        alpha = Lerp01(menu.alpha[1], 1, menu.alpha[2], t)
    end
    local scale = Lerp01(menu.scale[1], 1, menu.scale[2], t)
    local offsetX = Lerp01(menu.x[1], 0, menu.x[2], t)
    local offsetY = Lerp01(menu.y[1], 0, menu.y[2], t)
    local w, h = ScrW(), ScrH()
    local scaleX, scaleY = math_min(h * VIRTUAL_ASPECT, w) / VIRTUAL_WIDTH, h / VIRTUAL_HEIGHT
    for _, item in ipairs(menu.items) do
        local itemAlpha = 1
        if item.splash then itemAlpha = math_min((state.openedAt + DIRT_SPLASH - now) / DIRT_SPLASH, 1) end
        if item.after and now <= state.openedAt + DIRT_SPLASH then itemAlpha = 0 end
        local a = itemAlpha * alpha
        if a > 0 then
            local x, y = ITEM_X + offsetX, ITEM_Y + offsetY
            surface_SetMaterial(item.material)
            surface_SetDrawColor(255, 255, 255, math_min(a, 1) * 255)
            DrawHandlePic(x - item.w * (scale - 1) * 0.5, y - item.h * (scale - 1) * 0.5, item.w * scale, item.h * scale,
                scaleX, scaleY, w * 0.5, h * 0.5)
        end
    end
end

hook.Add("PostDrawHUD", "IW4_Dirt", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if IW4.PresentationBlocked() then return end
    if next(openMenus) == nil then return end
    local ply = LocalPlayer()
    local now = IW4.Now()
    local dead = not IsValid(ply) or not ply:Alive()
    cam.Start2D()
    for flag, state in pairs(openMenus) do
        if UpdateMenu(state, now, dead) then
            if enabled:GetBool() then DrawMenu(DIRT_MENUS[flag], state, now) end
        else
            openMenus[flag] = nil
        end
    end
    cam.End2D()
end)

hook.Add("CalcViewModelView", "IW4_ViewEffects", function(_, vm, _, _, _, ang)
    if IW4.PresentationBlocked() then return end
    if ang == nil or not IsValid(vm) then return end
    local cls = vm:GetClass()
    if cls == "mg_viewmodel" or cls == "mwc_viewmodel" then return end
    local offset = ViewEffects.ViewModelDelta()
    if offset ~= nil then ang:Add(offset) end
end)
