local IW4 = IW4

local bit_band = bit.band
local math_abs = math.abs
local math_atan = math.atan
local math_atan2 = math.atan2
local math_cos = math.cos
local math_deg = math.deg
local math_floor = math.floor
local math_rad = math.rad
local math_sin = math.sin
local math_sqrt = math.sqrt
local util_TraceHull = util.TraceHull

local PMF = IW4.PMF
local BUTTON = IW4.BUTTON
local DVAR = IW4.DVAR
local VIEW = IW4.VIEW_HEIGHT
local HULL = IW4.HULL
local HasFlag = IW4.HasFlag
local SetFlag = IW4.SetFlag
local Weapons = IW4.Weapons

local Stance = {}
IW4.Stance = Stance

local STAND, CROUCH, PRONE = 0, 1, 2
Stance.STAND, Stance.CROUCH, Stance.PRONE = STAND, CROUCH, PRONE

local CURVE_STAND = {{0, 40}, {5, 40.5}, {10, 41.5}, {20, 44}, {70, 56}, {96, 58.5}, {99, 59.5}, {100, 60}}
local CURVE_CROUCH_DOWN = {{0, 60}, {1, 59.5}, {4, 58.5}, {30, 56}, {80, 44}, {90, 41.5}, {95, 40.5}, {100, 40}}
local CURVE_CROUCH_UP = {{0, 11}, {5, 10}, {30, 21}, {50, 25}, {67, 31}, {83, 34}, {100, 40}}
local CURVE_PRONE = {{0, 40}, {11, 38}, {22, 33}, {34, 25}, {45, 16}, {50, 15}, {55, 16}, {70, 18}, {90, 17}, {100, 11}}

function IW4.AngleNormalize360(degrees)
    local turns = degrees * (1 / 360)
    local value = (turns - math_floor(turns)) * 360
    if value - 360 >= 0 then return value - 360 end
    return value
end

function IW4.AngleDelta(a, b)
    local turns = (a - b) * (1 / 360)
    return (turns - math_floor(turns + 0.5)) * 360
end

function IW4.VecToYaw(x, y)
    if x == 0 and y == 0 then return 0 end
    local yaw = math_deg(math_atan2(y, x))
    if yaw < 0 then yaw = yaw + 360 end
    return yaw
end

function IW4.VecToPitch(x, y, z)
    if x == 0 and y == 0 then
        return -z < 0 and 270 or 90
    end
    local pitch = -math_deg(math_atan2(z, math_sqrt(x * x + y * y)))
    if pitch < 0 then pitch = pitch + 360 end
    return pitch
end

function IW4.PitchForYawOnNormal(yaw, normal)
    if normal.z == 0 then return 270 end
    local rad = math_rad(yaw)
    return math_deg(math_atan((normal.y * math_sin(rad) + normal.x * math_cos(rad)) / normal.z))
end

local AngleNormalize360 = IW4.AngleNormalize360
local AngleDelta = IW4.AngleDelta
local VecToPitch = IW4.VecToPitch
local PitchForYawOnNormal = IW4.PitchForYawOnNormal

local traceData = {mask = MASK_PLAYERSOLID}
local traceResult = {}
traceData.output = traceResult

local function IgnorePlayers(ent)
    return not ent:IsPlayer()
end

traceData.filter = IgnorePlayers

local boxMins, boxMaxs = Vector(), Vector()
local traceStart, traceEnd = Vector(), Vector()

local function Trace(sx, sy, sz, ex, ey, ez, halfWidth, minZ, maxZ)
    traceStart:SetUnpacked(sx, sy, sz)
    traceEnd:SetUnpacked(ex, ey, ez)
    boxMins:SetUnpacked(-halfWidth, -halfWidth, minZ)
    boxMaxs:SetUnpacked(halfWidth, halfWidth, maxZ)
    traceData.start = traceStart
    traceData.endpos = traceEnd
    traceData.mins = boxMins
    traceData.maxs = boxMaxs
    util_TraceHull(traceData)
    return traceResult
end

Stance.Trace = Trace

local function BoxFits(origin, height)
    local tr = Trace(origin.x, origin.y, origin.z, origin.x, origin.y, origin.z, HULL.WIDTH, 0, height)
    return not tr.StartSolid
end

Stance.BoxFits = BoxFits

local function Walkable(tr)
    return tr.HitNormal.z >= 0.7
end

local function Cube(sx, sy, sz, ex, ey, ez, size)
    return Trace(sx, sy, sz, ex, ey, ez, size, -size, size)
end

function Stance.ProneFits(origin, halfWidth, height, yaw, skipUpCheck, onGround, groundOk, bodyLength, notLastStand)
    local ox, oy, oz = origin.x, origin.y, origin.z
    if not skipUpCheck then
        local tr = Trace(ox, oy, oz, ox, oy, oz + 10, halfWidth, 0, height)
        if tr.StartSolid then return false end
    end
    if onGround and not groundOk then return false end

    local bodyYaw = notLastStand and yaw - 180 or yaw
    local rad = math_rad(bodyYaw)
    local dx, dy = math_cos(rad), math_sin(rad)
    local probeHeight = height - 6
    local reach = bodyLength - 6

    local sx, sy, sz = ox, oy, oz + probeHeight
    local ex, ey, ez = reach * dx + sx, reach * dy + sy, sz
    local tr = Cube(sx, sy, sz, ex, ey, ez, 6)
    local frac = tr.Fraction
    local blocked = false
    local clear
    if frac >= 1 then
        clear = bodyLength
    else
        if not onGround then return false end
        blocked = true
        clear = frac * reach + 6
        if halfWidth + 2 > clear then return false end
        local needed = probeHeight * 0.7 + 18
        if needed > clear then
            blocked = false
            ez = ez + 22
            local lx, ly, lz = ex - sx, ey - sy, ez - sz
            local length = math_sqrt(lx * lx + ly * ly + lz * lz)
            tr = Cube(sx, sy, sz, ex, ey, ez, 6)
            frac = tr.Fraction
            if frac >= 1 then
                clear = bodyLength
            else
                blocked = true
                clear = length * frac + 6
                if clear < needed then return false end
            end
        end
    end

    local bx, by, bz = (ex - sx) * frac + sx, (ey - sy) * frac + sy, frac * (ez - sz) + sz
    local scale = onGround and 2.5 or 1

    local fx, fy = dx * 18 + ox, dy * 18 + oy
    local fz = oz + probeHeight
    local drop = probeHeight + scale * halfWidth - 6
    tr = Cube(fx, fy, fz, fx, fy, fz - drop, 6)
    if tr.Fraction ~= 1 then
        if not Walkable(tr) then return false end
        local groundFrac = tr.Fraction
        local dropDistance = drop * groundFrac + 6
        local gx, gy, gz = fx, fy, (fz - drop - fz) * groundFrac + fz
        gz = gz - 6

        local lowEnough = true
        if blocked then
            if dropDistance * -0.75 > clear - dropDistance then
                lowEnough = false
            else
                local vx, vy, vz = bx - gx + 6 * dx, by - gy + 6 * dy, bz - gz + 6
                local length = math_sqrt(vx * vx + vy * vy + vz * vz)
                if length > 0 then vx, vy, vz = vx / length, vy / length, vz / length end
                local along = reach - 18
                local tx, ty, tz = fx + vx * along, fy + vy * along, fz + vz * along
                tx = (dx * reach + ox + tx) * 0.5
                ty = (reach * dy + oy + ty) * 0.5
                local sx2, sy2, sz2 = fx, fy, fz
                tr = Cube(sx2, sy2, sz2, tx, ty, tz, 6)
                local f = tr.Fraction
                if f < 1 then
                    sx2, sy2, sz2 = (tx - sx2) * f + sx2, (ty - sy2) * f + sy2, f * (tz - sz2) + sz2
                    sz2 = sz2 + 18
                    tz = tz + 18
                    tr = Cube(sx2, sy2, sz2, tx, ty, tz, 6)
                    f = tr.Fraction
                    if f < 1 then lowEnough = false end
                end
                if lowEnough then
                    bx, by, bz = (tx - sx2) * f + sx2, (ty - sy2) * f + sy2, f * (tz - sz2) + sz2
                end
            end
        end

        if lowEnough then
            local downTo = bz - (bz - gz + bz - gz + halfWidth)
            tr = Cube(bx, by, bz, bx, by, downTo, 6)
            if tr.Fraction ~= 1 then
                if not Walkable(tr) then return false end
                local f = tr.Fraction
                bx, by, bz = bx, by, (downTo - bz) * f + bz
                bz = bz - 6

                local px, py, pz
                if notLastStand then
                    px, py, pz = ox - gx, oy - gy, oz - gz
                else
                    px, py, pz = gx - ox, gy - oy, gz - oz
                end
                local turns = VecToPitch(px, py, pz) * (1 / 360)
                local frontPitch = (turns - math_floor(turns + 0.5)) * 360
                if notLastStand then
                    px, py, pz = gx - bx, gy - by, gz - bz
                else
                    px, py, pz = bx - gx, by - gy, bz - gz
                end
                turns = VecToPitch(px, py, pz) * (1 / 360)
                local backPitch = (turns - math_floor(turns + 0.5)) * 360
                local bend = AngleDelta(frontPitch, backPitch)
                local ok = bend >= -50 and bend <= 70

                local point = Trace(ox, oy, oz + 5, gx, gy, gz + 5, 0, 0, 0)
                if point.Fraction < 1 then ok = false end
                point = Trace(gx, gy, gz + 5, bx, by, bz + 5, 0, 0, 0)
                if point.Fraction < 1 then ok = false end
                if ok then return true, frontPitch, backPitch end
            end
        end
    end

    if onGround then return false end
    return true, 0, 0
end

local function NotLastStand(ps)
    return ps.vhTarget ~= VIEW.LAST_STAND
end

function Stance.CheckProneStay(ply, ps, origin, onGround)
    return (Stance.ProneFits(origin, HULL.WIDTH, HULL.PRONE, ply:EyeAngles().y, false, onGround, true, 50, NotLastStand(ps)))
end

function Stance.HasStandRoom(ply, ps)
    if bit_band(ps.flags, PMF.PRONE + PMF.DUCKED) == 0 then return true end
    return BoxFits(ply:GetPos(), HULL.STAND)
end

local function LerpTime(leg, down)
    if leg == VIEW.PRONE then return 400 end
    if leg == VIEW.CROUCH then return down and 200 or 400 end
    return 200
end

local function Curve(points, pct)
    if pct ~= 0 then
        for i = 2, #points do
            local key = points[i][1]
            if key == pct then return points[i][2] end
            if key > pct then
                local prev = points[i - 1]
                local t = (pct - prev[1]) / (key - prev[1])
                return t * (points[i][2] - prev[2]) + prev[2]
            end
        end
    end
    return points[1][2]
end

local function LegCurve(leg, down)
    if leg == VIEW.PRONE then return CURVE_PRONE end
    if leg == VIEW.CROUCH then return down and CURVE_CROUCH_DOWN or CURVE_CROUCH_UP end
    return CURVE_STAND
end

local function Percent(now, start, duration)
    local elapsed = 100 * (now - start)
    local pct = elapsed >= 0 and math_floor(elapsed / duration) or -math_floor(-elapsed / duration)
    return pct
end

function Stance.UpdateViewHeight(ps, now, frametime)
    local target = ps.vhTarget
    if target == 0 or ps.vhCurrent == 0 then
        ps.vhCurrent = target
        return
    end
    if target == ps.vhCurrent and ps.vhLerpTime == 0 then return end

    if target ~= VIEW.PRONE and target ~= VIEW.CROUCH and target ~= VIEW.STAND then
        ps.vhLerpTime = 0
        if ps.vhCurrent < target then
            ps.vhCurrent = math.min(frametime * 180 + ps.vhCurrent, target)
        else
            ps.vhCurrent = ps.vhCurrent - frametime * 180
            if ps.vhCurrent <= target then ps.vhCurrent = target end
        end
        return
    end

    local pct = 0
    if ps.vhLerpTime ~= 0 then
        local down = HasFlag(ps.flags, PMF.VIEW_LERP_DOWN)
        local leg = ps.vhLerpTarget
        pct = Percent(now, ps.vhLerpTime, LerpTime(leg, down))
        if pct >= 100 then
            pct = 100
            ps.vhCurrent = leg
            ps.vhLerpTime = 0
        else
            if pct < 0 then pct = 0 end
            ps.vhCurrent = Curve(LegCurve(leg, down), pct)
        end
    end

    if ps.vhLerpTime ~= 0 then
        local leg = ps.vhLerpTarget
        local down = HasFlag(ps.flags, PMF.VIEW_LERP_DOWN)
        if target ~= leg and ((target < leg and not down) or (target > leg and down)) then
            local remaining = 100 - pct
            ps.flags = SetFlag(ps.flags, PMF.VIEW_LERP_DOWN, not down)
            if not down then
                if leg == VIEW.STAND then
                    leg = VIEW.CROUCH
                elseif leg == VIEW.CROUCH then
                    leg = VIEW.PRONE
                end
            elseif leg == VIEW.PRONE then
                leg = VIEW.CROUCH
            elseif leg == VIEW.CROUCH then
                leg = VIEW.STAND
            end
            ps.vhLerpTarget = leg
            if remaining == 100 then
                ps.vhLerpTime = 0
                ps.vhCurrent = leg
            else
                ps.vhLerpTime = now - math_floor(LerpTime(leg, not down) * (remaining * 0.009999999776482582))
            end
        end
        return
    end

    if target == ps.vhCurrent then return end
    ps.vhLerpTime = now
    if target == VIEW.PRONE then
        ps.flags = SetFlag(ps.flags, PMF.VIEW_LERP_DOWN, true)
        ps.vhLerpTarget = ps.vhCurrent <= VIEW.CROUCH and VIEW.PRONE or VIEW.CROUCH
    elseif target == VIEW.CROUCH then
        ps.flags = SetFlag(ps.flags, PMF.VIEW_LERP_DOWN, ps.vhCurrent > VIEW.CROUCH)
        ps.vhLerpTarget = VIEW.CROUCH
    else
        ps.flags = SetFlag(ps.flags, PMF.VIEW_LERP_DOWN, false)
        ps.vhLerpTarget = ps.vhCurrent >= VIEW.CROUCH and VIEW.STAND or VIEW.CROUCH
    end
end

function Stance.SpeedScale(ps, now)
    local lerpTime = ps.vhLerpTime
    if lerpTime ~= 0 and ps.vhLerpTarget == VIEW.PRONE then
        local t = (now - lerpTime) / 400
        if t >= 0 then
            if t > 1 then return 0.15000001 end
            if t ~= 0 then return (1 - t) * 0.64999998 + t * 0.15000001 end
        end
    end
    if lerpTime ~= 0 and ps.vhLerpTarget == VIEW.CROUCH and not HasFlag(ps.flags, PMF.VIEW_LERP_DOWN) then
        local t = (now - lerpTime) / 400
        if t >= 0 then
            if t > 1 then return 0.64999998 end
            if t ~= 0 then return (1 - t) * 0.15000001 + t * 0.64999998 end
        end
    end
    local target = ps.vhTarget
    if target == VIEW.PRONE then return 0.15000001 end
    if target == VIEW.CROUCH then return 0.64999998 end
    if target == VIEW.LAST_STAND then return DVAR.player_lastStandCrawlSpeedScale end
    return 1
end

function Stance.EffectiveStance(ps)
    local target = ps.vhTarget
    if target == VIEW.LAST_STAND then return 3 end
    if target == VIEW.CROUCH then return 2 end
    if target == VIEW.PRONE then return 1 end
    return 0
end

function Stance.HullHeight(ps)
    local target = ps.vhTarget
    if target == VIEW.PRONE then return HULL.PRONE end
    if target == VIEW.CROUCH or target == VIEW.LAST_STAND then return HULL.CROUCH end
    return HULL.STAND
end

local function PostEvent(ps, stance, reason)
    local seq = (math_floor(ps.stanceEvent / 64) + 1) % 0x1000000
    ps.stanceEvent = seq * 64 + stance * 16 + reason
end

Stance.PostEvent = PostEvent

local function CanGoProne(ply, ps, wep, origin, onGround)
    if not IW4.Setting("iw4_prone") then return false end
    if Weapons.BlocksProne(wep) then return false end
    if HasFlag(ps.flags, PMF.PRONE) then return true end
    return onGround and Stance.CheckProneStay(ply, ps, origin, onGround)
end

local function EnterProne(ply, ps, origin, eyeAngles, onGround)
    local fx, fy, fz = origin.x, origin.y, origin.z
    local tr = Trace(fx, fy, fz, fx, fy, fz + 10, HULL.WIDTH, 0, HULL.PRONE)
    local ux, uy, uz = (fx - fx) * tr.Fraction + fx, (fy - fy) * tr.Fraction + fy, tr.Fraction * 10 + fz
    tr = Trace(ux, uy, uz, fx, fy, fz, HULL.WIDTH, 0, HULL.PRONE)
    origin:SetUnpacked(fx, fy, tr.Fraction * (fz - uz) + uz)

    ps.proneDirection = eyeAngles.y
    local ground = Trace(origin.x, origin.y, origin.z, origin.x, origin.y, origin.z - 0.25, HULL.WIDTH, 0, HULL.PRONE)
    if ground.StartSolid or ground.Fraction >= 1 then
        ps.proneDirectionPitch = 0
    else
        ps.proneDirectionPitch = PitchForYawOnNormal(ps.proneDirection, ground.HitNormal)
    end
    local viewPitch = eyeAngles.p
    local delta = AngleDelta(ps.proneDirectionPitch, viewPitch)
    if delta < -45 then
        ps.proneTorsoPitch = viewPitch - 45
    elseif delta > 45 then
        ps.proneTorsoPitch = viewPitch + 45
    else
        ps.proneTorsoPitch = ps.proneDirectionPitch
    end
end

local FORCED_STANCE_HOLD = 1000
local FORCED_BUTTONS = {[CROUCH] = BUTTON.CROUCH, [PRONE] = BUTTON.PRONE}

function IW4.ForceStance(ply, stance)
    ply.m_IW4ForcedStance = stance
end

function Stance.Check(ply, ps, input, wep, origin, onGround, now, frametime)
    ps.flags = SetFlag(ps.flags, PMF.PRONE_CHANGE, false)
    local wasProne = HasFlag(ps.flags, PMF.PRONE)
    local lastStand = IW4.InLastStand(ply)
    local forced = ply.m_IW4ForcedStance
    if forced ~= nil then
        ply.m_IW4ForcedStance = nil
        PostEvent(ps, forced, 0)
        if SERVER then
            ply:SetNW2Int("IW4StanceHoldButton", FORCED_BUTTONS[forced] or 0)
            ply:SetNW2Float("IW4StanceHoldExpires", now + FORCED_STANCE_HOLD)
        end
    end

    if HasFlag(ps.flags, PMF.SPRINTING) and bit_band(ps.flags, PMF.PRONE + PMF.DUCKED) ~= 0 then
        ps.vhTarget = VIEW.STAND
        ps.flags = SetFlag(ps.flags, PMF.PRONE + PMF.DUCKED, false)
        PostEvent(ps, STAND, 0)
        Stance.UpdateViewHeight(ps, now, frametime)
        return
    end

    if lastStand then
        ps.flags = SetFlag(SetFlag(ps.flags, PMF.DUCKED, false), PMF.PRONE, true)
    else
        local buttons = input.buttons
        local holdExpires = ply:GetNW2Float("IW4StanceHoldExpires", 0)
        if holdExpires ~= 0 then
            local holdButton = ply:GetNW2Int("IW4StanceHoldButton", 0)
            if (holdButton ~= 0 and bit_band(buttons, holdButton) ~= 0) or now > holdExpires then
                if SERVER then ply:SetNW2Float("IW4StanceHoldExpires", 0) end
            else
                buttons = bit.bor(bit_band(buttons, bit.bnot(BUTTON.PRONE + BUTTON.CROUCH)), holdButton)
                input.buttons = buttons
            end
        end
        if HasFlag(ps.flags, PMF.LADDER) and bit_band(buttons, BUTTON.PRONE + BUTTON.CROUCH) ~= 0 then
            buttons = bit_band(buttons, bit.bnot(BUTTON.PRONE + BUTTON.CROUCH))
            input.buttons = buttons
            PostEvent(ps, STAND, 0)
        end

        local held = bit_band(buttons, BUTTON.DOWN) ~= 0
        if bit_band(buttons, BUTTON.PRONE) == 0 then
            if bit_band(buttons, BUTTON.CROUCH) ~= 0 then
                if HasFlag(ps.flags, PMF.PRONE) then
                    if not BoxFits(origin, HULL.CROUCH) then
                        if not held then PostEvent(ps, PRONE, 2) end
                    else
                        ps.flags = SetFlag(SetFlag(ps.flags, PMF.PRONE, false), PMF.DUCKED, true)
                    end
                else
                    ps.flags = SetFlag(ps.flags, PMF.DUCKED, true)
                end
            elseif HasFlag(ps.flags, PMF.PRONE) then
                if not BoxFits(origin, HULL.STAND) then
                    if not BoxFits(origin, HULL.CROUCH) then
                        if not held then PostEvent(ps, PRONE, 1) end
                    else
                        ps.flags = SetFlag(SetFlag(ps.flags, PMF.PRONE, false), PMF.DUCKED, true)
                    end
                else
                    ps.flags = SetFlag(ps.flags, PMF.PRONE + PMF.DUCKED, false)
                end
            elseif HasFlag(ps.flags, PMF.DUCKED) then
                if BoxFits(origin, HULL.STAND) then
                    ps.flags = SetFlag(ps.flags, PMF.DUCKED, false)
                elseif not held then
                    PostEvent(ps, CROUCH, 1)
                end
            end
        elseif CanGoProne(ply, ps, wep, origin, onGround) then
            ps.flags = SetFlag(SetFlag(ps.flags, PMF.DUCKED, false), PMF.PRONE, true)
        elseif onGround and not held then
            if bit_band(ps.flags, PMF.PRONE + PMF.DUCKED) == 0 then
                PostEvent(ps, STAND, 3)
            else
                PostEvent(ps, CROUCH, 3)
            end
        end
    end

    if ps.vhLerpTime == 0 then
        local target = ps.vhTarget
        if lastStand then
            if target ~= VIEW.LAST_STAND then
                ps.vhTarget = VIEW.LAST_STAND
                ps.flags = SetFlag(ps.flags, PMF.PRONE_CHANGE, true)
            end
        elseif not HasFlag(ps.flags, PMF.PRONE) then
            if target == VIEW.PRONE then
                ps.vhTarget = VIEW.CROUCH
                ps.flags = SetFlag(ps.flags, PMF.PRONE_CHANGE, true)
            else
                ps.vhTarget = HasFlag(ps.flags, PMF.DUCKED) and VIEW.CROUCH or VIEW.STAND
                if target == VIEW.LAST_STAND then
                    ps.flags = SetFlag(ps.flags, PMF.PRONE_CHANGE, true)
                end
            end
        elseif target == VIEW.STAND then
            ps.vhTarget = VIEW.CROUCH
        elseif target ~= VIEW.PRONE then
            ps.vhTarget = VIEW.PRONE
            ps.flags = SetFlag(ps.flags, PMF.JUMPING, false)
            ps.jumpOriginZ = 0
            ps.flags = SetFlag(ps.flags, PMF.PRONE_CHANGE, true)
        end
    end

    Stance.UpdateViewHeight(ps, now, frametime)

    local target = ps.vhTarget
    if target == VIEW.PRONE or target == VIEW.LAST_STAND then
        ps.flags = SetFlag(SetFlag(ps.flags, PMF.DUCKED, false), PMF.PRONE, true)
    elseif target == VIEW.CROUCH then
        ps.flags = SetFlag(SetFlag(ps.flags, PMF.PRONE, false), PMF.DUCKED, true)
    else
        ps.flags = SetFlag(ps.flags, PMF.PRONE + PMF.DUCKED, false)
    end

    if HasFlag(ps.flags, PMF.PRONE) and not wasProne then
        EnterProne(ply, ps, origin, input.angles, onGround)
        IW4.Footsteps.ProneThud(ply, origin)
    end
end

function Stance.ClampView(ps, angles)
    local pitch = AngleDelta(angles.p, 0)
    if pitch > DVAR.player_view_pitch_down then
        pitch = DVAR.player_view_pitch_down
    elseif pitch < -DVAR.player_view_pitch_up then
        pitch = -DVAR.player_view_pitch_up
    end
    local yaw = angles.y
    if HasFlag(ps.flags, PMF.PRONE) then
        local delta = AngleDelta(yaw, ps.proneDirection)
        local cap = DVAR.bg_prone_yawcap
        if delta > cap then
            yaw = ps.proneDirection + cap
        elseif delta < -cap then
            yaw = ps.proneDirection - cap
        end
        local torso = AngleDelta(ps.proneTorsoPitch, pitch)
        if torso > 45 then
            pitch = ps.proneTorsoPitch - 45
        elseif torso < -45 then
            pitch = ps.proneTorsoPitch + 45
        end
    end
    return pitch, yaw
end

function Stance.UpdateProneDirection(ply, ps, input, origin, onGround, msec)
    if not HasFlag(ps.flags, PMF.PRONE) then return end
    local viewYaw = input.angles.y
    local delta = AngleDelta(ps.proneDirection, viewYaw)
    local cap = DVAR.bg_prone_yawcap - 5
    local outside = delta > cap or delta < -cap
    local moving = (input.forwardmove ~= 0 or input.rightmove ~= 0) and delta ~= 0
    local proneHeld = bit_band(input.buttons, BUTTON.PRONE) ~= 0
    local notLastStand = NotLastStand(ps)

    if outside or moving or proneHeld then
        local step = msec * 55 * 0.001
        local yaw
        if step <= math_abs(delta) then
            yaw = delta <= 0 and step + ps.proneDirection or ps.proneDirection - step
        else
            yaw = viewYaw
        end
        local fits = Stance.ProneYawFits(ps, origin, onGround, viewYaw, yaw, notLastStand)
        if not fits and notLastStand then
            local searching = true
            while searching do
                local back = AngleDelta(ps.proneDirection, yaw)
                if math_abs(back) <= 1 then
                    searching = false
                else
                    back = back > 0 and 1 or -1
                end
                yaw = AngleNormalize360(yaw + back)
                if Stance.ProneYawFits(ps, origin, onGround, viewYaw, yaw, notLastStand) then
                    fits = true
                    break
                end
            end
        end
        if fits and notLastStand then
            local here = Stance.ProneFits(origin, HULL.WIDTH, HULL.PRONE, viewYaw, true, onGround, true, 45, notLastStand)
            fits = here and Stance.ProneFits(origin, HULL.WIDTH, HULL.PRONE, yaw, true, onGround, true, 45, notLastStand)
        end
        if fits or not notLastStand then
            ps.proneDirection = yaw
        end
    end
end

function Stance.ProneYawFits(ps, origin, onGround, viewYaw, yaw, notLastStand)
    local delta = AngleDelta(yaw, viewYaw)
    local turn = math_abs(delta) / 240
    local keep = 1 - turn
    local bodyYaw = AngleNormalize360(yaw - keep * delta)
    local length = turn * 45 + keep * 50
    return (Stance.ProneFits(origin, HULL.WIDTH, HULL.PRONE, bodyYaw, true, onGround, true, length, notLastStand))
end

function Stance.UpdateProneOrientation(ps, origin, ground, viewAngles, frametime)
    if not HasFlag(ps.flags, PMF.PRONE) then return end
    local notLastStand = NotLastStand(ps)
    if not ground.onGround then
        local groundOk = true
        if ground.plane then groundOk = ground.walkable end
        if not Stance.ProneFits(origin, HULL.WIDTH, HULL.PRONE, ps.proneDirection, true, false, groundOk, 50, notLastStand) then
            PostEvent(ps, CROUCH, 3)
        end
    elseif ground.plane and not ground.walkable then
        PostEvent(ps, CROUCH, 0)
    end
    local groundNormal = ground.plane and ground.normal or nil
    local wantPitch = 0
    if groundNormal ~= nil then
        wantPitch = PitchForYawOnNormal(ps.proneDirection, groundNormal)
    end
    local step = frametime * 70
    local delta = AngleDelta(wantPitch, ps.proneDirectionPitch)
    if delta ~= 0 then
        if step < math_abs(delta) then delta = delta < 0 and -step or step end
        ps.proneDirectionPitch = AngleDelta(ps.proneDirectionPitch + delta, 0)
    end
    local torsoWant = 0
    if groundNormal ~= nil then
        torsoWant = PitchForYawOnNormal(viewAngles.y, groundNormal)
    end
    delta = AngleDelta(torsoWant, ps.proneTorsoPitch)
    if delta ~= 0 then
        if step < math_abs(delta) then delta = delta < 0 and -step or step end
        ps.proneTorsoPitch = AngleDelta(ps.proneTorsoPitch + delta, 0)
    end
end
