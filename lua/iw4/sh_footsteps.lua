local IW4 = IW4

local IsValid = IsValid
local bit_band = bit.band
local bit_bor = bit.bor
local bit_bxor = bit.bxor
local math_abs = math.abs
local math_floor = math.floor
local math_min = math.min
local math_sqrt = math.sqrt
local util_GetSurfacePropName = util.GetSurfacePropName

local PMF = IW4.PMF
local DVAR = IW4.DVAR
local VIEW = IW4.VIEW_HEIGHT
local HasFlag = IW4.HasFlag
local Stance = IW4.Stance
local Walk = IW4.Walk
local Weapons = IW4.Weapons

local Footsteps = {}
IW4.Footsteps = Footsteps

local EVENT = {
    STEP_SPRINT = 107,
    STEP_RUN = 108,
    STEP_WALK = 109,
    STEP_PRONE = 110,
    JUMP = 111,
    LAND = 112,
    LAND_PAIN = 143,
    MANTLE = 174,
    ITEM_PICKUP = 10,
    PRONE_THUD = 250,
    DEATH = 251
}
Footsteps.EVENT = EVENT

local SURFACE_NAMES = {
    [0] = "default", "bark", "brick", "carpet", "cloth", "concrete", "dirt", "flesh", "foliage", "glass", "grass",
    "gravel", "ice", "metal", "mud", "paper", "plaster", "rock", "sand", "snow", "water", "wood", "asphalt", "ceramic",
    "plastic", "rubber", "cushion", "fruit", "paintedmetal", "riotshield", "slush"
}
Footsteps.SURFACE_NAMES = SURFACE_NAMES

local SURFACE_COUNT = 31
local SURFACE_NONE = 0
local SURFACE_CONCRETE = 5
local SURFACE_METAL = 13
local SURFACE_WATER = 20
local SURFACE_WOOD = 21
local LAND_PAIN_SILENT = 0x80
local PAIN_FRACTION = 0.009999999776482582
local STEP_PHASE = 64
local STEP_BIT = 0x80
local LADDER_STEP_DELAY = 300
local STEP_RATES = {0.335, 0.305, 0.25, 0.24, 0.34, 0.315, 0.25, 0.24}

local PROP_SURFACES = {
    default = SURFACE_CONCRETE,
    default_silent = SURFACE_NONE,
    concrete = SURFACE_CONCRETE,
    concrete_block = SURFACE_CONCRETE,
    rock = 17,
    boulder = 17,
    gravel = 11,
    brick = 2,
    dirt = 6,
    mud = 14,
    slime = 14,
    slipperyslime = 14,
    quicksand = 14,
    grass = 10,
    sand = 18,
    antlionsand = 18,
    snow = 19,
    ice = 12,
    tile = 23,
    porcelain = 23,
    ceramic = 23,
    carpet = 3,
    cloth = 4,
    plaster = 16,
    ceiling_tile = 16,
    paper = 15,
    papercup = 15,
    cardboard = 15,
    foliage = 8,
    watermelon = 27,
    water = SURFACE_WATER,
    wade = SURFACE_WATER,
    puddle = SURFACE_WATER,
    asphalt = 22,
    flesh = 7,
    bloodyflesh = 7,
    alienflesh = 7,
    armorflesh = 7,
    zombieflesh = 7,
    player = 7,
    ladder = SURFACE_METAL,
    chain = SURFACE_METAL,
    chainlink = SURFACE_METAL,
    computer = SURFACE_METAL,
    canister = SURFACE_METAL,
    popcan = SURFACE_METAL,
    paintcan = SURFACE_METAL,
    roller = SURFACE_METAL,
    weapon = SURFACE_METAL,
    grenade = SURFACE_METAL,
    combine_metal = SURFACE_METAL,
    gunship = SURFACE_METAL,
    strider = SURFACE_METAL,
    solidmetal = SURFACE_METAL,
    slipperymetal = SURFACE_METAL,
    floating_metal_barrel = SURFACE_METAL,
    glassbottle = 9,
    combine_glass = 9,
    glassfloor = 9,
    rubbertire = 25,
    jeeptire = 25
}

local PROP_PREFIXES = {
    {"wood", SURFACE_WOOD},
    {"metal", SURFACE_METAL},
    {"glass", 9},
    {"plastic", 24},
    {"rubber", 25},
    {"slidingrubber", 25},
    {"brakingrubber", 25}
}

local MAT_SURFACES = {
    [MAT_CONCRETE] = SURFACE_CONCRETE,
    [MAT_DEFAULT] = SURFACE_CONCRETE,
    [MAT_CLIP] = SURFACE_CONCRETE,
    [MAT_DIRT] = 6,
    [MAT_GRASS] = 10,
    [MAT_METAL] = SURFACE_METAL,
    [MAT_VENT] = SURFACE_METAL,
    [MAT_GRATE] = SURFACE_METAL,
    [MAT_COMPUTER] = SURFACE_METAL,
    [MAT_WARPSHIELD] = SURFACE_METAL,
    [MAT_WOOD] = SURFACE_WOOD,
    [MAT_GLASS] = 9,
    [MAT_TILE] = 23,
    [MAT_SAND] = 18,
    [MAT_SNOW] = 19,
    [MAT_SLOSH] = 14,
    [MAT_FLESH] = 7,
    [MAT_BLOODYFLESH] = 7,
    [MAT_ALIENFLESH] = 7,
    [MAT_ANTLION] = 7,
    [MAT_PLASTIC] = 24,
    [MAT_FOLIAGE] = 8,
    [MAT_EGGSHELL] = 16
}

local propCache = {}

local function PropSurface(surfaceProps)
    local cached = propCache[surfaceProps]
    if cached ~= nil then return cached end
    local name = util_GetSurfacePropName(surfaceProps) or ""
    local surface = PROP_SURFACES[name]
    if surface == nil then
        for _, rule in ipairs(PROP_PREFIXES) do
            if name:find(rule[1], 1, true) == 1 then
                surface = rule[2]
                break
            end
        end
    end
    propCache[surfaceProps] = surface or false
    return surface or false
end

function Footsteps.Surface(ply, ground)
    if not ground.plane then return SURFACE_NONE end
    if ply:WaterLevel() >= 1 then return SURFACE_WATER end
    local surface = PropSurface(ground.surfaceProps)
    if surface then return surface end
    return MAT_SURFACES[ground.matType] or SURFACE_CONCRETE
end

function Footsteps.TraceSurface(tr, pos)
    if bit.band(util.PointContents(pos), CONTENTS_WATER) ~= 0 then return SURFACE_WATER end
    if not tr.Hit then return SURFACE_NONE end
    local surface = PropSurface(tr.SurfaceProps)
    if surface then return surface end
    return MAT_SURFACES[tr.MatType] or SURFACE_CONCRETE
end

function Footsteps.CollisionSurfaceName(surfaceProps, pos)
    if bit.band(util.PointContents(pos), CONTENTS_WATER) ~= 0 then return "water" end
    return SURFACE_NAMES[surfaceProps and PropSurface(surfaceProps)] or "default"
end

local function IsSprinting(ps)
    return ps.sprintStart ~= 0 and ps.sprintStart > ps.sprintEnd
end

local function IsWalking(ply, ps)
    return HasFlag(ps.flags, PMF.WALKING) or ply.m_MWCLeaning == true
end

local function Crossed(old, new)
    return bit_band(bit_bxor(new + STEP_PHASE, old + STEP_PHASE), STEP_BIT) ~= 0
end

local function Advance(cycle, amount)
    return bit_band(Walk.Truncate(amount + cycle), 0xFF)
end

local function ShouldMakeFootsteps(ps, xyspeed)
    local target = ps.vhTarget
    if target == VIEW.LAST_STAND or target == VIEW.CROUCH or target == VIEW.PRONE then return false end
    if HasFlag(ps.flags, PMF.WALKING) then return false end
    return DVAR.player_footstepsThreshhold <= xyspeed
end

local function FootstepType(ply, ps, xyspeed, surface)
    if surface == SURFACE_NONE then return 0 end
    if HasFlag(ps.flags, PMF.PRONE) then return EVENT.STEP_PRONE end
    if bit_band(ps.flags, PMF.WALKING + PMF.DUCKED) ~= 0 or ply.m_MWCLeaning == true or xyspeed < DVAR.player_runThreshhold then
        return EVENT.STEP_WALK
    end
    return IsSprinting(ps) and EVENT.STEP_SPRINT or EVENT.STEP_RUN
end

local function FootstepEvent(ply, ps, onGround, surface, xyspeed, old, new, allowed)
    if not allowed or not Crossed(old, new) then return end
    if not onGround then
        if HasFlag(ps.flags, PMF.LADDER) then Footsteps.Event(ply, EVENT.STEP_RUN, SURFACE_METAL) end
        return
    end
    local event = FootstepType(ply, ps, xyspeed, surface)
    if event ~= 0 then Footsteps.Event(ply, event, surface) end
end

local function BobSpeedReference(ps, input, wep, walking, sprinting, now)
    local fmove, rmove = input.forwardmove, input.rightmove
    local reference = input.speed
    if fmove ~= 0 then
        if rmove ~= 0 then
            reference = ((DVAR.player_strafeSpeedScale - 1) * 0.75 + 1 + 1) * 0.5 * reference
            if fmove < 0 then
                reference = (DVAR.player_backSpeedScale + 1) * 0.5 * reference
            end
        elseif fmove < 0 then
            reference = DVAR.player_backSpeedScale * reference
        end
    elseif rmove ~= 0 then
        reference = ((DVAR.player_strafeSpeedScale - 1) * 0.75 + 1) * reference
    end

    if walking then
        reference = reference * 0.4000000059604645
    elseif sprinting then
        reference = DVAR.player_sprintSpeedScale * reference
    end

    if IsValid(wep) then
        local move = Weapons.MoveSpeedScale(wep)
        local ads = Weapons.AdsMoveSpeedScale(wep)
        if move > 0 and not HasFlag(ps.flags, PMF.WALKING) then
            reference = move * reference
        elseif ads > 0 then
            reference = ads * reference
        end
    end
    return Stance.SpeedScale(ps, now) * reference
end

local function BobRate(stance, walking, sprinting, xyspeed, reference)
    if stance ~= 0 or not sprinting then
        return xyspeed / reference * STEP_RATES[stance * 2 + (walking and 1 or 0) + 1]
    end
    return xyspeed / reference * DVAR.player_sprintCameraBob
end

local function LadderSteps(ply, ps, vel, msec, now)
    if not HasFlag(ps.flags, PMF.LADDER) or now - ps.jumpTime < LADDER_STEP_DELAY then return end
    local rate
    if IsWalking(ply, ps) then
        rate = vel.z / 38.10000056773424 * 0.3499999940395355
    else
        rate = vel.z / 95.25 * 0.449999988079071
    end
    local old = ps.bobCycle
    ps.bobCycle = Advance(old, msec * rate)
    if Crossed(old, ps.bobCycle) then
        Footsteps.Event(ply, EVENT.STEP_RUN, SURFACE_METAL)
    end
end

function Footsteps.Update(ply, ps, input, wep, vel, onGround, surface, msec, now)
    if not onGround then
        LadderSteps(ply, ps, vel, msec, now)
        return
    end

    local xyspeed = math_sqrt(vel.x * vel.x + vel.y * vel.y)
    if xyspeed < DVAR.player_moveThreshhold then return end
    if input.forwardmove == 0 and input.rightmove == 0 then return end

    local walking = IsWalking(ply, ps)
    local sprinting = HasFlag(ps.flags, PMF.SPRINTING)
    local reference = BobSpeedReference(ps, input, wep, walking, sprinting, now)
    local old = ps.bobCycle
    ps.bobCycle = Advance(old, BobRate(Stance.EffectiveStance(ps), walking, sprinting, xyspeed, reference) * msec)
    FootstepEvent(ply, ps, true, surface, xyspeed, old, ps.bobCycle, ShouldMakeFootsteps(ps, xyspeed))
end

function Footsteps.StepUp(ply, ps, stepped, vel, surface)
    local amount = math_abs(math_floor(stepped + 0.5))
    if amount <= 3 then return end
    local xyspeed = math_sqrt(vel.x * vel.x + vel.y * vel.y)
    if not ShouldMakeFootsteps(ps, xyspeed) then return end
    local old = ps.bobCycle
    ps.bobCycle = Advance(old, math_min(math_floor(amount / 2), 4) * 1.25 + 7)
    FootstepEvent(ply, ps, true, surface, xyspeed, old, ps.bobCycle, true)
end

function Footsteps.Jump(ply, fromLadder, surface)
    if fromLadder then
        Footsteps.Event(ply, EVENT.JUMP, SURFACE_WOOD)
    elseif surface ~= SURFACE_NONE then
        Footsteps.Event(ply, EVENT.JUMP, surface)
    end
end

local function Dip(ps, dip, now)
    ps.landChange = -dip
    ps.landTime = now
end

function Footsteps.Land(ply, ps, height, damage, surface, now)
    if damage == 0 then
        if height <= 4 or surface == SURFACE_NONE then return end
        if height < 8 then
            Footsteps.Event(ply, EVENT.STEP_WALK, surface)
        elseif height < 12 then
            Footsteps.Event(ply, EVENT.STEP_RUN, surface)
        else
            local dip = Walk.LandDip(height)
            Footsteps.Event(ply, EVENT.LAND + surface, dip)
            Dip(ps, dip, now)
        end
        return
    end
    Footsteps.Event(ply, EVENT.LAND_PAIN + surface, damage)
    local minHeight = DVAR.bg_fallDamageMinHeight
    local fallRange = DVAR.bg_fallDamageMaxHeight - minHeight
    local dip = Walk.LandDip(bit_band(damage, LAND_PAIN_SILENT - 1) * PAIN_FRACTION * fallRange + minHeight)
    if dip > 0 then Dip(ps, dip, now) end
end

function Footsteps.Mantle(ply)
    Footsteps.Event(ply, EVENT.MANTLE, 0)
end

local THUD_STONE = 3
local THUD_SURFACES = {
    [MAT_DIRT] = 1,
    [MAT_GRASS] = 1,
    [MAT_SAND] = 1,
    [MAT_FOLIAGE] = 1,
    [MAT_SNOW] = 1,
    [MAT_METAL] = 2,
    [MAT_GRATE] = 2,
    [MAT_VENT] = 2,
    [MAT_COMPUTER] = 2,
    [MAT_SLOSH] = 4,
    [MAT_WOOD] = 5
}
local thudTrace = {mask = MASK_SOLID_BRUSHONLY, output = {}}
local thudStart, thudEnd = Vector(), Vector()

function Footsteps.ProneThud(ply, origin)
    thudStart:SetUnpacked(origin.x, origin.y, origin.z + 8)
    thudEnd:SetUnpacked(origin.x, origin.y, origin.z - 32)
    thudTrace.start = thudStart
    thudTrace.endpos = thudEnd
    thudTrace.filter = ply
    util.TraceLine(thudTrace)
    local tr = thudTrace.output
    Footsteps.Event(ply, EVENT.PRONE_THUD, tr.Hit and THUD_SURFACES[tr.MatType] or THUD_STONE)
end

hook.Add("PlayerFootstep", "IW4_Footsteps", function(ply)
    if not IW4.ShouldSimulate(ply) then return end
    if CLIENT and not IW4.ClientSetting("iw4_cl_footsteps"):GetBool() then return end
    return true
end)

hook.Add("OnPlayerHitGround", "IW4_Footsteps", function(ply)
    if IW4.ShouldSimulate(ply) then return true end
end)

if SERVER then
    util.AddNetworkString("IW4_Event")
    util.AddNetworkString("IW4_LocalSound")
    local recipients = RecipientFilter()

    function Footsteps.Event(ply, event, param, includeOwner)
        recipients:RemoveAllPlayers()
        recipients:AddPVS(ply:GetPos())
        if includeOwner then
            recipients:AddPlayer(ply)
        elseif not game.SinglePlayer() then
            recipients:RemovePlayer(ply)
        end
        if recipients:GetCount() == 0 then return end
        net.Start("IW4_Event")
        net.WritePlayer(ply)
        net.WriteUInt(event, 8)
        net.WriteUInt(param, 8)
        net.Send(recipients)
    end

    function IW4.PlayLocalSound(ply, name)
        net.Start("IW4_LocalSound")
        net.WriteString(name)
        net.Send(ply)
    end

    util.AddNetworkString("IW4_AliasAt")

    local CHUNK_REACH = 16383

    local function ClientPosition(pos, ply)
        local infmap = _G.InfMap
        if not infmap or not ply.CHUNK_OFFSET then return pos end
        local moved = infmap.unlocalize_vector(pos, -ply.CHUNK_OFFSET)
        if math.abs(moved.x) > CHUNK_REACH or math.abs(moved.y) > CHUNK_REACH or math.abs(moved.z) > CHUNK_REACH then
            return
        end
        return moved
    end

    function IW4.PlayAliasAt(name, pos, ent, omit)
        local index = IsValid(ent) and ent:EntIndex() or 0
        for _, ply in player.Iterator() do
            local at = ply ~= omit and ClientPosition(pos, ply)
            if at then
                net.Start("IW4_AliasAt")
                net.WriteString(name)
                net.WriteVector(at)
                net.WriteUInt(index, 13)
                net.Send(ply)
            end
        end
    end

    hook.Add("EntityEmitSound", "IW4_Footsteps", function(data)
        local ent = data.Entity
        if not IsValid(ent) or not ent:IsPlayer() then return end
        local name = data.OriginalSoundName or data.SoundName
        if name:find("pl_fallpain", 1, true) == nil and name ~= "Player.FallDamage" then return end
        if IW4.ShouldSimulate(ent) then return false end
    end)
    return
end

local LocalPlayer = LocalPlayer
local Lerp = Lerp
local SysTime = SysTime
local math_Clamp = math.Clamp
local math_max = math.max
local math_random = math.random
local sound_PlayFile = sound.PlayFile

local ALIASES = IW4.SOUND_ALIASES
local CHANNELS = IW4.SOUND_CHANNELS
local CURVE = IW4.SOUND_CURVE_DEFAULT
local channelScale = {}
IW4.SoundChannelScale = channelScale

local FILE, VOL_MIN, VOL_MAX, PITCH_MIN, PITCH_MAX, DIST_MIN, DIST_MAX, PROBABILITY, EQ_GAIN = 1, 2, 3, 4, 5, 6, 7, 8, 9
local SLAVE_FADE_TIME = 0.5
local THUD_SETS = {{"dirt", 5}, {"metal", 3}, {"stone", 5}, {"water", 3}, {"wood", 4}}
local THUD_LEVEL = 70
local THUD_VOLUME = 0.45
local proneThud = IW4.ClientSetting("iw4_cl_prone_thud")
local footsteps = IW4.ClientSetting("iw4_cl_footsteps")
local NO_FADE = 1000000
local WORLD_SOUND = 2046
local FREE_TEAMS = {[TEAM_UNASSIGNED] = true, [TEAM_CONNECTING] = true, [TEAM_SPECTATOR] = true}
local STEP_PREFIX = {
    [EVENT.STEP_SPRINT] = "step_sprint",
    [EVENT.STEP_RUN] = "step_run",
    [EVENT.STEP_WALK] = "step_walk",
    [EVENT.STEP_PRONE] = "step_prone"
}
local RATTLE_KIND = {
    [EVENT.STEP_SPRINT] = 2,
    [EVENT.STEP_RUN] = 1,
    [EVENT.STEP_WALK] = 0,
    [EVENT.STEP_PRONE] = 0,
    [EVENT.JUMP] = 1
}
local RATTLES = {
    [false] = {[0] = "gear_rattle_walk", "gear_rattle_run", "gear_rattle_sprint", "qgear_rattle_walk", "qgear_rattle_run", "qgear_rattle_sprint"},
    [true] = {[0] = "gear_rattle_plr_walk", "gear_rattle_plr_run", "gear_rattle_plr_sprint", "qgear_rattle_plr_walk", "qgear_rattle_plr_run", "qgear_rattle_plr_sprint"}
}

local surfaceTables = {}

local function SurfaceTable(prefix)
    local resolved = surfaceTables[prefix]
    if resolved ~= nil then return resolved end
    resolved = {}
    local fallback = ALIASES[prefix .. "_default"] and (prefix .. "_default") or false
    for surface = 0, SURFACE_COUNT - 1 do
        local name = prefix .. "_" .. SURFACE_NAMES[surface]
        resolved[surface] = ALIASES[name] and name or fallback
    end
    surfaceTables[prefix] = resolved
    return resolved
end

local function SurfaceAlias(prefix, surface, firstPerson, quiet)
    local name = (quiet and "q" or "") .. prefix .. (firstPerson and "_plr" or "")
    return SurfaceTable(name)[surface]
end

local sequences = {}

local function PickEntry(alias)
    local count = #alias
    local seq = sequences[alias]
    if seq == nil then
        seq = {}
        for i = 1, count do seq[i] = 0 end
        sequences[alias] = seq
    end

    local pick = 1
    local highest = seq[1]
    local total = alias[1][PROBABILITY]
    for i = 2, count do
        local probability = alias[i][PROBABILITY]
        total = total + probability
        if probability * 32768 > math_random(0, 32767) * total then pick = i end
        if seq[i] > highest then highest = seq[i] end
    end

    if count > 2 and highest == seq[pick] then
        total = 0
        for i = 1, count do
            if seq[i] ~= highest then
                local probability = alias[i][PROBABILITY]
                total = total + probability
                if probability * 32768 > math_random(0, 32767) * total then pick = i end
            end
        end
    end
    seq[pick] = highest + 1
    return alias[pick]
end

local function Attenuate(distance, minDistance, maxDistance)
    local excess = distance - minDistance
    if excess <= 0 then return 1 end
    local fraction = excess / (maxDistance - minDistance)
    if fraction >= 1 then return 0 end
    for i = 2, #CURVE do
        local knot = CURVE[i]
        if knot[1] >= fraction then
            local prev = CURVE[i - 1]
            local t = (fraction - prev[1]) / (knot[1] - prev[1])
            return t * (knot[2] - prev[2]) + prev[2]
        end
    end
    return 0
end

local listener = Vector()
local voices = {}
local restricted = {}
local masterFraction = 0
local masterPercentage = 0
local lastMixTime = nil

hook.Add("RenderScene", "IW4_FootstepListener", function(origin)
    listener:Set(origin)
end)

local function UpdateMasters(playing, percentage, elapsed)
    local step = elapsed / SLAVE_FADE_TIME
    masterFraction = math_Clamp(masterFraction + (playing and step or -step), 0, 1)
    if percentage >= masterPercentage then
        masterPercentage = math_min(masterPercentage + step, percentage)
    else
        masterPercentage = math_max(masterPercentage - step, percentage)
    end
end

local function SlaveScale(percentage)
    return 1 - masterFraction + percentage * (1 - masterPercentage) * masterFraction
end

local function PainScale(voice)
    local pain = IW4.PainAudio
    if pain == nil then return 1 end
    local scale = voice.fullDry and 1 or pain.DryScale()
    if voice.eqGain ~= nil and pain.EqActive() then scale = scale * voice.eqGain end
    return scale
end

local function UpdateVoice(voice, channel)
    local volume = voice.volume * PainScale(voice) * (channelScale[voice.channelIndex] or 1)
    if voice.slave ~= nil then volume = volume * SlaveScale(voice.slave) end
    if voice.spatial then
        local ent = voice.ent
        if IsValid(ent) then voice.pos = ent:GetPos() end
        channel:SetPos(voice.pos)
        volume = volume * Attenuate(listener:Distance(voice.pos), voice.minDistance, voice.maxDistance)
    end
    channel:SetVolume(volume)
end

hook.Add("Think", "IW4_FootstepVoices", function()
    local now = SysTime()
    local elapsed = lastMixTime ~= nil and now - lastMixTime or 0
    lastMixTime = now

    local playing, percentage = false, 0
    for i = #voices, 1, -1 do
        local voice = voices[i]
        local channel = voice.channel
        if not IsValid(channel) or channel:GetState() == GMOD_CHANNEL_STOPPED then
            table.remove(voices, i)
        elseif voice.master ~= nil then
            playing = true
            percentage = math_max(percentage, voice.master)
        end
    end
    UpdateMasters(playing, percentage, elapsed)

    for i = 1, #voices do
        local voice = voices[i]
        UpdateVoice(voice, voice.channel)
    end
end)

local function Claim(ent, channelIndex, owner)
    local key = (owner or (ent ~= nil and ent:EntIndex() or WORLD_SOUND)) * 64 + channelIndex
    local previous = restricted[key]
    if previous ~= nil and IsValid(previous.channel) then previous.channel:Stop() end
    local claim = {}
    restricted[key] = claim
    return key, claim
end

local function StartEntry(ent, alias, entry, scale, listenerOnly, at, owner)
    local info = CHANNELS[alias.channel]
    local key, claim
    if info.restricted then key, claim = Claim(ent, alias.channel, owner) end

    local file = entry[FILE]
    if not file then return false end
    local volume = math_Clamp(Lerp(math_random(), entry[VOL_MIN], entry[VOL_MAX]) * scale, 0, 1)
    local pitch = Lerp(math_random(), entry[PITCH_MIN], entry[PITCH_MAX])
    local spatial = info.spatial and not listenerOnly
    local pos = at or ent:GetPos()
    if spatial and listener:Distance(pos) >= entry[DIST_MAX] then return true end

    sound_PlayFile("sound/" .. file, spatial and "3d noplay" or "noplay", function(channel)
        if not IsValid(channel) then return end
        if claim ~= nil then
            if restricted[key] ~= claim then
                channel:Stop()
                return
            end
            claim.channel = channel
        end
        channel:SetPlaybackRate(pitch)
        local voice = {channel = channel, volume = volume, spatial = spatial, master = alias.master,
            slave = alias.slave, fullDry = alias.fulldry, eqGain = entry[EQ_GAIN], channelIndex = alias.channel}
        if spatial then
            channel:Set3DFadeDistance(NO_FADE, NO_FADE * 2)
            voice.ent = at == nil and ent or nil
            voice.pos = pos
            voice.minDistance = entry[DIST_MIN]
            voice.maxDistance = entry[DIST_MAX]
        end
        UpdateVoice(voice, channel)
        voices[#voices + 1] = voice
        channel:Play()
    end)
    return true
end

local function PlayAlias(ent, name, scale, listenerOnly, at, owner)
    local alias = name and ALIASES[name]
    if not alias then return end
    if alias.delay ~= nil and alias.delay > 0 then
        timer.Simple(alias.delay, function()
            if ent ~= nil and not IsValid(ent) then return end
            StartEntry(ent, alias, PickEntry(alias), scale, listenerOnly, at, owner)
        end)
    elseif not StartEntry(ent, alias, PickEntry(alias), scale, listenerOnly, at, owner) then
        return
    end
    if alias.secondary ~= nil then PlayAlias(ent, alias.secondary, scale, listenerOnly, at, owner) end
end

function IW4.PlayAliasAt(name, pos, owner)
    PlayAlias(nil, name, 1, false, pos, owner)
end

net.Receive("IW4_AliasAt", function()
    local name = net.ReadString()
    local pos = net.ReadVector()
    local owner = net.ReadUInt(13)
    IW4.PlayAliasAt(name, pos, owner ~= 0 and owner or nil)
end)

function IW4.PlayLocalAlias(name)
    local ply = LocalPlayer()
    if IsValid(ply) then PlayAlias(ply, name, 1, true) end
end

function IW4.PlayAliasOn(ent, name)
    if IsValid(ent) then PlayAlias(ent, name, 1) end
end

local loops = {}

local function StartLoop(loop, alias, entry)
    local file = entry[FILE]
    if not file then return end
    local info = CHANNELS[alias.channel]
    loop.starting = true
    sound_PlayFile("sound/" .. file, info.spatial and "3d noplay" or "noplay", function(channel)
        loop.starting = nil
        if not IsValid(channel) then return end
        if loop.stopped or not IsValid(loop.ent) then
            channel:Stop()
            return
        end
        channel:EnableLooping(true)
        channel:SetPlaybackRate(Lerp(math_random(), entry[PITCH_MIN], entry[PITCH_MAX]))
        local voice = {channel = channel, volume = math_Clamp(Lerp(math_random(), entry[VOL_MIN], entry[VOL_MAX]), 0, 1),
            spatial = info.spatial, master = alias.master, slave = alias.slave, fullDry = alias.fulldry,
            eqGain = entry[EQ_GAIN], channelIndex = alias.channel}
        if info.spatial then
            channel:Set3DFadeDistance(NO_FADE, NO_FADE * 2)
            voice.ent = loop.ent
            voice.pos = loop.ent:GetPos()
            voice.minDistance = entry[DIST_MIN]
            voice.maxDistance = entry[DIST_MAX]
        end
        loop.channel = channel
        UpdateVoice(voice, channel)
        voices[#voices + 1] = voice
        channel:Play()
    end)
end

function IW4.PlayAliasLoopOn(ent, name)
    local loop = {ent = ent, name = name}
    function loop:Stop()
        self.stopped = true
        if IsValid(self.channel) then self.channel:Stop() end
    end
    loops[#loops + 1] = loop
    return loop
end

hook.Add("Think", "IW4_AliasLoops", function()
    for i = #loops, 1, -1 do
        local loop = loops[i]
        local alias = ALIASES[loop.name]
        if loop.stopped or not IsValid(loop.ent) or alias == nil then
            if IsValid(loop.channel) then loop.channel:Stop() end
            table.remove(loops, i)
        elseif not loop.starting then
            local entry = PickEntry(alias)
            local inRange = listener:Distance(loop.ent:GetPos()) < entry[DIST_MAX]
            if inRange and not IsValid(loop.channel) then
                StartLoop(loop, alias, entry)
            elseif not inRange and IsValid(loop.channel) then
                loop.channel:Stop()
                loop.channel = nil
            end
        end
    end
end)

local function IsAlly(ply, viewer)
    if CoDHUD and CoDHUD.Factions and CoDHUD.Factions.Relation then return CoDHUD.Factions.Relation(ply, viewer) == "friendly" end
    local team = ply:Team()
    return not FREE_TEAMS[team] and team == viewer:Team()
end

local function StepScale(ply, firstPerson)
    local viewer = LocalPlayer()
    if not IW4.HasPerk(viewer, "specialty_selectivehearing") then return 1 end
    if firstPerson then return DVAR.perk_footstepVolumePlayer end
    if IsAlly(ply, viewer) then return DVAR.perk_footstepVolumeAlly end
    return DVAR.perk_footstepVolumeEnemy
end

local function PlayRattle(ply, firstPerson, quiet, kind)
    PlayAlias(ply, RATTLES[firstPerson][(quiet and 3 or 0) + kind], 1)
end

function Footsteps.Play(ply, event, param)
    local firstPerson = ply == LocalPlayer() and not ply:ShouldDrawLocalPlayer()
    local quiet = IW4.HasPerk(ply, "specialty_quieter")

    if event >= EVENT.LAND and event < EVENT.LAND + SURFACE_COUNT then
        PlayAlias(ply, SurfaceAlias("land", event - EVENT.LAND, firstPerson, quiet), 1)
        return
    end
    if event >= EVENT.LAND_PAIN and event < EVENT.LAND_PAIN + SURFACE_COUNT then
        PlayAlias(ply, SurfaceAlias("land", event - EVENT.LAND_PAIN, firstPerson, quiet), 1)
        if bit_band(param, LAND_PAIN_SILENT) == 0 then PlayAlias(ply, "land_damage", 1) end
        return
    end

    local prefix = STEP_PREFIX[event]
    if prefix ~= nil then
        if footsteps:GetBool() then
            PlayAlias(ply, SurfaceAlias(prefix, param, firstPerson, quiet), StepScale(ply, firstPerson))
        end
        PlayRattle(ply, firstPerson, quiet, RATTLE_KIND[event])
    elseif event == EVENT.JUMP then
        PlayAlias(ply, SurfaceAlias("step_run", param, firstPerson, quiet), 1)
        PlayRattle(ply, firstPerson, quiet, RATTLE_KIND[event])
    elseif event == EVENT.ITEM_PICKUP then
        PlayAlias(ply, "weap_pickup", 1)
    elseif event == EVENT.MANTLE then
        PlayAlias(ply, firstPerson and "gear_rattle_plr_mantle" or "gear_rattle_mantle", 1)
    elseif event == EVENT.DEATH then
        PlayAlias(ply, IW4.Voice.DeathAlias(param), 1, false, ply:GetPos())
    elseif event == EVENT.PRONE_THUD and proneThud:GetBool() then
        local set = THUD_SETS[param] or THUD_SETS[THUD_STONE]
        ply:EmitSound(string.format("cod/prone/bodyfall_%s%02d.wav", set[1], math_random(1, set[2])), THUD_LEVEL,
            math_random(96, 104), THUD_VOLUME, CHAN_BODY)
    end
end

function Footsteps.Event(ply, event, param)
    if ply ~= LocalPlayer() or not IsFirstTimePredicted() then return end
    Footsteps.Play(ply, event, param)
end

net.Receive("IW4_LocalSound", function()
    IW4.PlayLocalAlias(net.ReadString())
end)

net.Receive("IW4_Event", function()
    local ply = net.ReadPlayer()
    local event = net.ReadUInt(8)
    local param = net.ReadUInt(8)
    if not IsValid(ply) or ply:IsDormant() then return end
    Footsteps.Play(ply, event, param)
end)
