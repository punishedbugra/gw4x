local IW4 = IW4

local bit_band = bit.band
local math_acos = math.acos
local math_cos = math.cos
local math_deg = math.deg
local math_floor = math.floor
local math_min = math.min
local math_rad = math.rad
local math_sin = math.sin
local math_sqrt = math.sqrt

local PMF = IW4.PMF
local BUTTON = IW4.BUTTON
local DVAR = IW4.DVAR
local HULL = IW4.HULL
local DATA = IW4.MANTLE_DATA
local HasFlag = IW4.HasFlag
local SetFlag = IW4.SetFlag
local Stance = IW4.Stance
local Weapons = IW4.Weapons

local Mantle = {}
IW4.Mantle = Mantle

local OVER = 1
local CROUCH_START = 2
local STAND_END = 4
local FAST = 8
local LEDGE_HEIGHTS = {60, 40, 20}
local LOW_OVER = "mp_mantle_over_low"

local function Unpack(ps)
    return ps.mantleTrans % 16, math_floor(ps.mantleTrans / 16)
end

local function Clips(ps)
    local index, flags = Unpack(ps)
    local set = bit_band(flags, FAST) ~= 0 and DATA.fast or DATA.normal
    return set[index + 1], flags
end

local function Sample(clip, fraction)
    local frame = fraction * clip.frames
    local keys = clip.keys
    if frame <= 0 then return 0, 0 end
    for i = 2, #keys do
        local key = keys[i]
        if key[1] >= frame then
            local prev = keys[i - 1]
            local t = (frame - prev[1]) / (key[1] - prev[1])
            return prev[2] + (key[2] - prev[2]) * t, prev[3] + (key[3] - prev[3]) * t
        end
    end
    local last = keys[#keys]
    return last[2], last[3]
end

local function TotalLength(ps)
    local clips, flags = Clips(ps)
    local total = clips.up.length
    if bit_band(flags, OVER) ~= 0 then total = total + clips.over.length end
    return total
end

local function Delta(ps, time)
    local clips, flags = Clips(ps)
    local upLength = clips.up.length
    local forward, up
    if time > upLength and bit_band(flags, OVER) ~= 0 then
        local fx, fz = Sample(clips.up, 1)
        local ox, oz = Sample(clips.over, (time - upLength) / clips.over.length)
        forward, up = fx + ox, fz + oz
    else
        forward, up = Sample(clips.up, time / upLength)
    end
    local yaw = math_rad(ps.mantleYaw)
    return forward * math_cos(yaw), forward * math_sin(yaw), up
end

local function FindTransition(startZ, ledgeZ)
    local height = ledgeZ - startZ
    local best, bestGap = 0, math.abs(DATA.heights[1] - height)
    for i = 2, #DATA.heights do
        local gap = math.abs(DATA.heights[i] - height)
        if bestGap > gap then
            best, bestGap = i - 1, gap
        end
    end
    return best
end

local traceData = {mask = MASK_PLAYERSOLID}
local traceResult = {}
traceData.output = traceResult
local mins, maxs = Vector(), Vector()
local startPos, endPos = Vector(), Vector()

local function IgnoreMovers(ent)
    if ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() then return false end
    local phys = ent:GetPhysicsObject()
    if IsValid(phys) and phys:IsMotionEnabled() and ent:GetMoveType() == MOVETYPE_VPHYSICS then return false end
    return true
end

traceData.filter = IgnoreMovers

local function Box(sx, sy, sz, ex, ey, ez, half, minZ, maxZ)
    startPos:SetUnpacked(sx, sy, sz)
    endPos:SetUnpacked(ex, ey, ez)
    mins:SetUnpacked(-half, -half, minZ)
    maxs:SetUnpacked(half, half, maxZ)
    traceData.start = startPos
    traceData.endpos = endPos
    traceData.mins = mins
    traceData.maxs = maxs
    util.TraceHull(traceData)
    return traceResult
end

local function FindSurface(origin, fx, fy)
    local radius = DVAR.mantle_check_radius
    local back = HULL.WIDTH - radius
    local reach = DVAR.mantle_check_range + back
    local tr = Box(fx * -back + origin.x, fy * -back + origin.y, origin.z,
        fx * reach + origin.x, fy * reach + origin.y, origin.z, radius, 0, HULL.STAND)
    if tr.AllSolid or tr.StartSolid then return nil, "wall trace starts solid" end
    if tr.Fraction == 1 then return nil, "no wall within reach" end
    local dx, dy = -tr.HitNormal.x, -tr.HitNormal.y
    local length = math_sqrt(dx * dx + dy * dy)
    if length < 0.00009999999747378752 then return nil, "wall normal vertical" end
    dx, dy = dx / length, dy / length
    local angle = math_deg(math_acos(math.Clamp(fx * dx + fy * dy, -1, 1)))
    if DVAR.mantle_check_angle < angle then
        return nil, string.format("wall angle %.1f > %d", angle, DVAR.mantle_check_angle)
    end
    return dx, dy, string.format("wall at %.1f normal %s angle %.1f ent %s", tr.Fraction,
        IW4.Debug.Vec(tr.HitNormal), angle, tostring(tr.Entity))
end

local function FindLedge(origin, dx, dy, height)
    local sx, sy, sz = origin.x, origin.y, origin.z + height
    local ex, ey, ez = dx * 16 + sx, dy * 16 + sy, sz
    local tr = Box(sx, sy, sz, ex, ey, ez, HULL.WIDTH, 0, HULL.PRONE)
    if tr.StartSolid then return nil, "probe starts solid" end
    if tr.Fraction < 1 then return nil, string.format("probe blocked at %.2f", tr.Fraction) end
    local floorZ = origin.z + 18
    tr = Box(ex, ey, ez, ex, ey, floorZ, HULL.WIDTH, 0, HULL.PRONE)
    if tr.StartSolid then return nil, "drop starts solid" end
    if tr.Fraction == 1 then return nil, "no top surface above +18" end
    if tr.HitNormal.z < 0.7 then return nil, string.format("top too steep (n.z %.2f)", tr.HitNormal.z) end
    local lz = tr.Fraction * (floorZ - ez) + ez
    if Box(ex, ey, lz, ex, ey, lz, HULL.WIDTH, 0, HULL.CROUCH).StartSolid then
        return nil, string.format("no crouch room on top (ledge +%.1f)", lz - origin.z)
    end
    return ex, ey, lz
end

local function FindOver(lx, ly, lz, dx, dy)
    local ex, ey = dx * 31 + lx, dy * 31 + ly
    local tr = Box(lx, ly, lz, ex, ey, lz, HULL.WIDTH, 0, HULL.CROUCH)
    if tr.StartSolid or tr.Fraction < 1 then return nil, "no room 31 past the ledge" end
    tr = Box(ex, ey, lz, ex, ey, lz - 18, HULL.WIDTH, 0, HULL.CROUCH)
    if tr.StartSolid or tr.Fraction < 1 then return nil, "floor within 18 past the ledge" end
    return ex, ey, lz - 18
end

local function StandFits(x, y, z)
    return not Box(x, y, z, x, y, z, HULL.WIDTH, 0, HULL.STAND).StartSolid
end

function Mantle.LowersWeapon(ps)
    if not HasFlag(ps.flags, PMF.MANTLE) then return false end
    local clips = Clips(ps)
    return clips.over.name:sub(1, #LOW_OVER) ~= LOW_OVER
end

local function Report(ply, ps, input, origin, lines)
    local hinted = HasFlag(ps.flags, PMF.MANTLE_HINT)
    local pressed = bit_band(input.buttons, BUTTON.UP) ~= 0
    if not pressed and hinted == (ply.IW4DebugMantleHint == true) then return end
    ply.IW4DebugMantleHint = hinted
    IW4.Debug.Log("mantle", string.format("check origin %s yaw %.1f vel %s ground %s jump %s | %s",
        IW4.Debug.Vec(origin), input.angles.y, IW4.Debug.Vec(ply:GetVelocity()), tostring(ply:OnGround()),
        tostring(pressed), table.concat(lines, " | ")))
end

function Mantle.Check(ply, ps, input, vel, origin, wep)
    ps.flags = SetFlag(ps.flags, PMF.MANTLE_HINT, false)
    if not IW4.Setting("iw4_mantle") or HasFlag(ps.flags, PMF.MANTLE) then return false end
    local debug = IW4.Debug.On("mantle")
    local lines = debug and {} or nil
    if bit_band(ps.flags, PMF.PRONE + PMF.DUCKED) ~= 0 then
        if debug then
            lines[1] = "not standing"
            Report(ply, ps, input, origin, lines)
        end
        return false
    end

    local fx, fy = input.flatForward.x, input.flatForward.y
    local dx, dy, surface = FindSurface(origin, fx, fy)
    if dx == nil then
        if debug then
            lines[#lines + 1] = "surface: " .. dy
            Report(ply, ps, input, origin, lines)
        end
        return false
    end
    if debug then lines[#lines + 1] = "surface: " .. surface end
    local lx, ly, lz
    for _, height in ipairs(LEDGE_HEIGHTS) do
        local why
        lx, ly, lz = FindLedge(origin, dx, dy, height)
        if lx == nil then why = ly end
        if debug then
            lines[#lines + 1] = string.format("ledge@%d: %s", height, lx ~= nil and string.format("ok %s (+%.1f)",
                IW4.Debug.Vec(Vector(lx, ly, lz)), lz - origin.z) or why)
        end
        if lx ~= nil then break end
    end
    if lx == nil then
        if debug then Report(ply, ps, input, origin, lines) end
        return false
    end
    ps.flags = SetFlag(ps.flags, PMF.MANTLE_HINT, true)

    local wants = bit_band(input.buttons, BUTTON.UP) ~= 0
    if not wants and IW4.HasPerk(ply, "specialty_automantle") then
        local into = vel.x * dx + vel.y * dy
        wants = into > 0 or (into == 0 and input.forwardmove > 0)
    end
    if not wants then
        if debug then Report(ply, ps, input, origin, lines) end
        return false
    end

    local flags = 0
    local ex, ey, ez = FindOver(lx, ly, lz, dx, dy)
    if ex ~= nil then
        flags = OVER
    else
        if debug then lines[#lines + 1] = "over: " .. tostring(ey) end
        ex, ey, ez = lx, ly, lz
    end
    if not StandFits(lx, ly, lz) then flags = flags + CROUCH_START end
    if StandFits(ex, ey, ez) then flags = flags + STAND_END end
    if IW4.HasPerk(ply, "specialty_fastmantle") then flags = flags + FAST end

    ps.mantleYaw = IW4.VecToYaw(dx, dy)
    ps.mantleTimer = 0
    ps.mantleTrans = FindTransition(origin.z, lz) + 16 * flags
    local tx, ty, tz = Delta(ps, TotalLength(ps))
    local before = Vector(origin.x, origin.y, origin.z)
    origin:SetUnpacked(ex - tx, ey - ty, ez - tz)
    ps.flags = SetFlag(ps.flags, PMF.MANTLE, true)
    IW4.Footsteps.Mantle(ply)
    if Mantle.LowersWeapon(ps) then Weapons.PutAway(wep) end
    if debug then
        local clips = Clips(ps)
        lines[#lines + 1] = string.format("START %s%s flags %d total %d ms end %s snap %s (%.1f units)",
            clips.up.name, bit_band(flags, OVER) ~= 0 and (" + " .. clips.over.name) or "", flags, TotalLength(ps),
            IW4.Debug.Vec(Vector(ex, ey, ez)), IW4.Debug.Vec(origin - before), (origin - before):Length())
        Report(ply, ps, input, before, lines)
    end
    return true
end

function Mantle.Move(ply, ps, origin, vel, msec, wep)
    local _, flags = Unpack(ps)
    if ps.mantleTimer == 0 and bit_band(flags, CROUCH_START) ~= 0 then
        Stance.PostEvent(ps, Stance.CROUCH, 0)
    end
    local total = TotalLength(ps)
    local previous = ps.mantleTimer
    local pro = GW4X.Loadouts and GW4X.Loadouts.HasPerk and GW4X.Loadouts.HasPerk(ply, "marathon", true)
    ps.mantleTimer = math_min(previous + (pro and math.floor(msec * 1.5) or msec), total)
    local ax, ay, az = Delta(ps, previous)
    local bx, by, bz = Delta(ps, ps.mantleTimer)
    local mx, my, mz = bx - ax, by - ay, bz - az
    origin:SetUnpacked(origin.x + mx, origin.y + my, origin.z + mz)
    if IW4.Debug.On("mantle") then
        IW4.Debug.Log("mantle", string.format("move timer %d/%d msec %d step (%.2f %.2f %.2f) origin %s",
            ps.mantleTimer, total, msec, mx, my, mz, IW4.Debug.Vec(origin)))
    end
    local seconds = (pro and msec or ps.mantleTimer - previous) * 0.001
    if seconds > 0 then
        local inverse = 1 / seconds
        vel:SetUnpacked(mx * inverse, my * inverse, inverse * mz)
    end

    if ps.mantleTimer == total then
        local lowered = Mantle.LowersWeapon(ps)
        ps.flags = SetFlag(ps.flags, PMF.MANTLE, false)
        if bit_band(flags, STAND_END) ~= 0 then
            Stance.PostEvent(ps, Stance.STAND, 0)
        end
        if DVAR.mantle_max_vertical_end_velocity < vel.z then
            vel.z = DVAR.mantle_max_vertical_end_velocity
        end
        if lowered then Weapons.TakeOut(wep) end
    end
end

local OVER_ANIMS = {8, 8, 9, 9, 9, 10, 10}

function Mantle.AnimIndex(ps)
    local clips, flags = Clips(ps)
    local index = Unpack(ps)
    local fast = bit_band(flags, FAST) ~= 0
    if bit_band(flags, OVER) ~= 0 and ps.mantleTimer > clips.up.length then
        return OVER_ANIMS[index + 1], fast
    end
    return index + 1, fast
end

local probe = {}

function Mantle.GetState(ply)
    local ps = IW4.LoadState(ply, probe)
    if not HasFlag(ps.flags, PMF.MANTLE) then return nil end
    local clips, flags = Clips(ps)
    local index = Unpack(ps)
    local over = bit_band(flags, OVER) ~= 0 and ps.mantleTimer > clips.up.length
    local clip = over and clips.over or clips.up
    return {
        active = true,
        bucketHeight = DATA.heights[index + 1],
        over = over,
        fast = bit_band(flags, FAST) ~= 0,
        traversal = over and ("over_" .. clip.name:match("over_(%a+)")) or "up",
        duration = clip.length * 0.001
    }
end

function Mantle.ClampView(ps, yaw)
    if not HasFlag(ps.flags, PMF.MANTLE) then return yaw end
    local delta = IW4.AngleDelta(yaw, ps.mantleYaw)
    local cap = DVAR.mantle_view_yawcap
    if delta > cap then return ps.mantleYaw + cap end
    if delta < -cap then return ps.mantleYaw - cap end
    return yaw
end
