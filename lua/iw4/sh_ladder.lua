local IW4 = IW4

local bit_band = bit.band
local math_abs = math.abs
local math_sqrt = math.sqrt

local PMF = IW4.PMF
local DVAR = IW4.DVAR
local HULL = IW4.HULL
local HasFlag = IW4.HasFlag
local SetFlag = IW4.SetFlag
local Stance = IW4.Stance
local Walk = IW4.Walk
local Slide = IW4.Slide
local Debug = IW4.Debug

local Ladder = {}
IW4.Ladder = Ladder

local GRAB_DELAY = 300
local REACH_AIR = 30
local REACH_GROUND = 8
local PUSH_OFF_SPEED = 128
local LADDER_MASK = bit.bor(MASK_PLAYERSOLID, CONTENTS_LADDER)

local traceData = {mask = LADDER_MASK}
local traceResult = {}
traceData.output = traceResult
local probeMins, probeMaxs = Vector(), Vector()
local probeStart, probeEnd = Vector(), Vector()

local function Probe(ply, origin, dx, dy, dz, distance, height)
    probeMins:SetUnpacked(-(HULL.WIDTH - 6), -(HULL.WIDTH - 6), 8)
    probeMaxs:SetUnpacked(HULL.WIDTH - 6, HULL.WIDTH - 6, height)
    probeStart:Set(origin)
    probeEnd:SetUnpacked(origin.x + dx * distance, origin.y + dy * distance, origin.z + dz * distance)
    traceData.start = probeStart
    traceData.endpos = probeEnd
    traceData.mins = probeMins
    traceData.maxs = probeMaxs
    traceData.filter = ply
    util.TraceHull(traceData)
    return traceResult
end

local function IsLadder(tr)
    return tr.Fraction < 1 and bit_band(tr.Contents, CONTENTS_LADDER) ~= 0
end

local function Drop(ps)
    if HasFlag(ps.flags, PMF.LADDER) then
        ps.flags = SetFlag(SetFlag(ps.flags, PMF.LADDER, false), PMF.LADDER_FALL, true)
    end
end

Ladder.Drop = Drop

local function DescribeProbe(tr)
    return string.format("probe %.3f contents %#x n %s", tr.Fraction, tr.Contents, Debug.Vec(tr.HitNormal))
end

local function CheckLadder(ply, ps, input, origin, onGround, now)
    if IW4.InLastStand(ply) then
        Drop(ps)
        return "last stand"
    end
    if onGround then
        ps.flags = SetFlag(ps.flags, PMF.LADDER_FALL, false)
    end
    local timed = bit_band(ps.flags, PMF.HARDLANDING + PMF.KNOCKBACK) ~= 0
    if ps.pmTime ~= 0 and not HasFlag(ps.flags, PMF.LADDER) and timed then return "timed" end

    local distance = onGround and REACH_GROUND or REACH_AIR
    local onLadderAirborne = HasFlag(ps.flags, PMF.LADDER) and not onGround
    local dx, dy, dz
    if onLadderAirborne then
        local n = ps.ladderNormal
        dx, dy, dz = -n.x, -n.y, -n.z
    else
        dx, dy, dz = input.flatForward.x, input.flatForward.y, 0
    end

    local stance = Stance.EffectiveStance(ps)
    if HasFlag(ps.flags, PMF.LADDER_FALL) or stance == 1 or stance == 3 then
        Drop(ps)
        return "fall or stance " .. stance
    end
    if now - ps.jumpTime < GRAB_DELAY then
        Drop(ps)
        return "jumped"
    end

    local height = Stance.HullHeight(ps)
    local tr = Probe(ply, origin, dx, dy, dz, distance, height)
    if IsLadder(tr) and (not onGround or input.forwardmove > 0) then
        if HasFlag(ps.flags, PMF.LADDER) then return "keep " .. DescribeProbe(tr) end
        local n = tr.HitNormal
        ps.ladderNormal = Vector(n.x, n.y, n.z)
        tr = Probe(ply, origin, -n.x, -n.y, -n.z, distance, height)
        if IsLadder(tr) then
            ps.flags = SetFlag(ps.flags, PMF.LADDER, true)
            return "grab " .. DescribeProbe(tr)
        end
    end
    Drop(ps)
    return "drop " .. DescribeProbe(tr)
end

function Ladder.Check(ply, ps, input, origin, onGround, now)
    local was = HasFlag(ps.flags, PMF.LADDER)
    local result = CheckLadder(ply, ps, input, origin, onGround, now)
    if not was and not HasFlag(ps.flags, PMF.LADDER) then return end
    if not Debug.On("ladder") then return end
    Debug.Log("ladder", string.format("check origin %s vel %s ground %s fwd %d side %d pitch %.1f flags %#x normal %s | %s",
        Debug.Vec(origin), Debug.Vec(ply:GetVelocity()), tostring(onGround), input.forwardmove, input.rightmove,
        input.angles.p, ps.flags, Debug.Vec(ps.ladderNormal), result or "?"))
end

function Ladder.PushOff(ps, vel, input)
    vel.z = vel.z * 0.75
    local fx, fy = input.flatForward.x, input.flatForward.y
    local length = math_sqrt(fx * fx + fy * fy)
    if length > 0 then fx, fy = fx / length, fy / length end
    local n = ps.ladderNormal
    local facing = n.y * fy + n.x * fx
    local dx, dy = fx, fy
    if facing < 0 then
        local back = (n.z * 0 + n.x * fx + n.y * fy) * -2
        dx, dy = fx + n.x * back, fy + n.y * back
        local dz = back * n.z
        length = math_sqrt(dx * dx + dy * dy + dz * dz)
        if length > 0 then dx, dy = dx / length, dy / length end
    end
    vel.x, vel.y = dx * PUSH_OFF_SPEED, dy * PUSH_OFF_SPEED
    ps.flags = SetFlag(ps.flags, PMF.LADDER, false)
end

local function LadderAccelerate(vel, dx, dy, dz, wishSpeed, frametime)
    local wx, wy, wz = dx * wishSpeed - vel.x, dy * wishSpeed - vel.y, wishSpeed * dz - vel.z
    local length = math_sqrt(wx * wx + wy * wy + wz * wz)
    if length > 0 then wx, wy, wz = wx / length, wy / length, wz / length end
    local step = frametime * 9 * wishSpeed
    if length < step then step = length end
    vel:SetUnpacked(wx * step + vel.x, wy * step + vel.y, step * wz + vel.z)
end

function Ladder.Move(ply, ps, input, vel, origin, onGround, now, frametime)
    if Walk.CheckJump(ps, input, now) then
        Walk.JumpStart(ps, vel, origin, DVAR.g_gravity, now)
        Ladder.PushOff(ps, vel, input)
        Walk.AirMove(ply, ps, input, vel, frametime)
        return true
    end

    local pitch = math.rad(input.angles.p)
    local climb = (-math.sin(pitch) + 0.25) * 2.5
    if climb > 1 then climb = 1 elseif climb < -1 then climb = -1 end

    local n = ps.ladderNormal
    local rx, ry = input.flatRight.x, input.flatRight.y
    local into = rx * n.x + ry * n.y
    local px, py, pz = rx - n.x * into, ry - n.y * into, -n.z * into

    local base = Walk.AirCmdScale(ply, ps, input)
    local wx, wy, wz = 0, 0, 0
    if input.forwardmove ~= 0 then
        wz = climb * 0.5 * base * input.forwardmove
    end
    if input.rightmove ~= 0 then
        local lateral = base * 0.2000000029802322 * input.rightmove
        wx, wy, wz = px * lateral, py * lateral, lateral * pz + wz
    end
    local wishSpeed = math_sqrt(wx * wx + wy * wy + wz * wz)
    local dx, dy, dz = 0, 0, 0
    if wishSpeed > 0 then dx, dy, dz = wx / wishSpeed, wy / wishSpeed, wz / wishSpeed end
    LadderAccelerate(vel, dx, dy, dz, wishSpeed, frametime)

    local gravityStep = DVAR.g_gravity * frametime
    if input.forwardmove == 0 then
        if vel.z <= 0 then
            vel.z = math.min(vel.z + gravityStep, 0)
        else
            vel.z = math.max(vel.z - gravityStep, 0)
        end
    end

    if input.rightmove == 0 then
        local lx, ly = px, py
        local length = math_sqrt(lx * lx + ly * ly)
        if length > 0 then lx, ly = lx / length, ly / length end
        local lateral = vel.y * ly + lx * vel.x
        if lateral ~= 0 then
            vel.x, vel.y = lx * -lateral + vel.x, -lateral * ly + vel.y
            local damp = frametime * lateral * 16
            if math_abs(damp) < math_abs(lateral) then
                local keep = lateral - damp
                vel.x, vel.y = lx * keep + vel.x, keep * ly + vel.y
            end
        end
    end

    if not onGround then
        local d = n.y * vel.y + n.x * vel.x
        vel.x, vel.y = n.x * -d + vel.x, -d * n.y + vel.y
        if vel.x ~= 0 or vel.y ~= 0 or vel.z ~= 0 then
            if vel.z * vel.z >= vel.y * vel.y + vel.x * vel.x then
                vel.x, vel.y = vel.x - n.x * 50, vel.y - n.y * 50
            end
        end
    end
    return false
end

local slideState = {}
local hullMins, hullMaxs = Vector(), Vector()

function Ladder.Collide(ply, ps, mv, ground, onGround, frametime)
    local origin, vel = mv:GetOrigin(), mv:GetVelocity()
    slideState.x, slideState.y, slideState.z = origin.x, origin.y, origin.z
    slideState.vx, slideState.vy, slideState.vz = vel.x, vel.y, vel.z
    local height = Stance.HullHeight(ps)
    hullMins:SetUnpacked(-HULL.WIDTH, -HULL.WIDTH, 0)
    hullMaxs:SetUnpacked(HULL.WIDTH, HULL.WIDTH, height)
    Slide.StepSlideMove(ply, ps, slideState, frametime, onGround and ground or nil, hullMins, hullMaxs, nil, onGround)
    origin:SetUnpacked(slideState.x, slideState.y, slideState.z)
    vel:SetUnpacked(slideState.vx, slideState.vy, slideState.vz)
    mv:SetOrigin(origin)
    mv:SetVelocity(vel)

    local tr = Slide.Trace(ply, origin.x, origin.y, origin.z + 0.25, origin.x, origin.y, origin.z - 0.25, hullMins, hullMaxs)
    local grounded = tr.Fraction < 1 and not tr.StartSolid and tr.HitNormal.z >= 0.7 and not (vel.z > 0 and vel:Dot(tr.HitNormal) > 10)
    ply:SetGroundEntity(grounded and tr.Entity or NULL)

    if not Debug.On("ladder") then return end
    Debug.Log("ladder", string.format("collide origin %s vel %s ground %s (trace %.3f n %s)", Debug.Vec(origin), Debug.Vec(vel),
        tostring(grounded), tr.Fraction, Debug.Vec(tr.HitNormal)))
end

function Ladder.ClampView(ps, yaw, onGround)
    if not HasFlag(ps.flags, PMF.LADDER) or onGround or DVAR.bg_ladder_yawcap == 0 then return yaw end
    local n = ps.ladderNormal
    local facing = IW4.VecToYaw(n.x, n.y) + 180
    local delta = IW4.AngleDelta(facing, yaw)
    local cap = DVAR.bg_ladder_yawcap
    if cap < delta or -cap > delta then
        if cap >= delta then
            return facing + cap
        end
        return facing - cap
    end
    return yaw
end
