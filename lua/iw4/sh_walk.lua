local IW4 = IW4

local bit_band = bit.band
local math_abs = math.abs
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt

local PMF = IW4.PMF
local BUTTON = IW4.BUTTON
local DVAR = IW4.DVAR
local HasFlag = IW4.HasFlag
local SetFlag = IW4.SetFlag
local Weapons = IW4.Weapons
local Stance = IW4.Stance
local Shellshock = IW4.Shellshock

local Walk = {}
IW4.Walk = Walk

local STOP_SPEED = 100
local FRICTION = 5.5
local ACCEL_STAND = 9
local ACCEL_CROUCH = 12
local ACCEL_PRONE = 19
local ACCEL_AIR = 1
local JUMP_COOLDOWN = 500
local LAND_WINDOW = 1800
local LEDGE_WINDOW = 1200
local LEDGE_HEIGHT = 18

local function Truncate(value)
    if value >= 0 then return math_floor(value) end
    return -math_floor(-value)
end

Walk.Truncate = Truncate

function Walk.LandFactor(ps)
    local pmTime = ps.pmTime
    if pmTime > LAND_WINDOW then
        ps.flags = SetFlag(ps.flags, PMF.JUMPING, false)
        ps.jumpOriginZ = 0
        return 1
    end
    if pmTime >= 1700 then return 2.5 end
    return pmTime * 1.5 * 0.0005882352706976235 + 1
end

function Walk.ReduceFactor(ps)
    local pmTime = ps.pmTime
    if pmTime >= 1700 then return 2.5 end
    return pmTime * 1.5 * 0.0005882352706976235 + 1
end

local function DropPmTime(ps, msec)
    local pmTime = ps.pmTime
    if pmTime == 0 then return end
    if msec < pmTime then
        ps.pmTime = pmTime - msec
        return
    end
    if HasFlag(ps.flags, PMF.JUMPING) then
        ps.jumpOriginZ = 0
    end
    ps.flags = SetFlag(ps.flags, PMF.JUMPING + PMF.HARDLANDING + PMF.KNOCKBACK, false)
    ps.pmTime = 0
end

function Walk.DropTimers(ps, msec)
    DropPmTime(ps, msec)
    if ps.legsTimer > 0 then
        ps.legsTimer = math_max(ps.legsTimer - msec, 0)
    end
    if ps.torsoTimer > 0 then
        ps.torsoTimer = math_max(ps.torsoTimer - msec, 0)
    end
end

function Walk.Friction(ps, vel, walking, frametime)
    local vx, vy, vz = vel.x, vel.y, vel.z
    local zPart = walking and 0 or vz
    local speed = math_sqrt(vx * vx + vy * vy + zPart * zPart)
    if speed < 1 then
        vel:SetUnpacked(0, 0, 0)
        return
    end
    local drop = 0
    if walking and not HasFlag(ps.flags, PMF.KNOCKBACK) then
        local control = speed >= STOP_SPEED and speed or STOP_SPEED
        if HasFlag(ps.flags, PMF.HARDLANDING) then
            control = control * 0.300000011920929
        elseif HasFlag(ps.flags, PMF.JUMPING) then
            control = Walk.LandFactor(ps) * control
        end
        drop = control * FRICTION * frametime
    end
    local newSpeed = speed - drop
    if newSpeed < 0 then newSpeed = 0 end
    local scale = newSpeed / speed
    vel:SetUnpacked(vx * scale, vy * scale, vz * scale)
end

function Walk.Accelerate(vel, dx, dy, dz, wishSpeed, accel, frametime)
    local current = vel.x * dx + vel.y * dy + vel.z * dz
    local add = wishSpeed - current
    if add <= 0 then return end
    local base = wishSpeed >= STOP_SPEED and wishSpeed or STOP_SPEED
    local step = frametime * accel * base
    if step > add then step = add end
    vel:SetUnpacked(dx * step + vel.x, dy * step + vel.y, step * dz + vel.z)
end

function Walk.CmdScale(ply, ps, input, wep, now)
    local fmove, rmove = input.forwardmove, input.rightmove
    local proneAiming = HasFlag(ps.flags, PMF.PRONE) and Weapons.AimFraction(wep) > 0
    local total = math_sqrt(rmove * rmove + fmove * fmove)
    local forward
    if fmove >= 0 then
        forward = math_abs(fmove)
    else
        forward = math_abs(DVAR.player_backSpeedScale * fmove)
    end
    local side = math_abs(DVAR.player_strafeSpeedScale * rmove)
    local largest = side > forward and side or forward
    if largest == 0 then return 0 end

    local scale = largest * input.speed / (total * 127)
    if HasFlag(ps.flags, PMF.WALKING) or ply.m_MWCLeaning or proneAiming then
        scale = scale * 0.4000000059604645
    end
    if HasFlag(ps.flags, PMF.SPRINTING) then
        scale = DVAR.player_sprintSpeedScale * scale
    end
    scale = Stance.SpeedScale(ps, now) * scale

    if IsValid(wep) then
        local move = Weapons.MoveSpeedScale(wep)
        if move <= 0 or HasFlag(ps.flags, PMF.WALKING) or proneAiming then
            local ads = Weapons.AdsMoveSpeedScale(wep)
            if ads > 0 then scale = ads * scale end
        else
            scale = move * scale
        end
    end
    if Shellshock.SlowsMovement(ply, now) then scale = Shellshock.MOVEMENT_SCALE * scale end

    scale = scale * ply:GetNW2Float("IW4MoveSpeedScale", 1)
    if ply:GetNW2Float("GW4X_StunnedUntil", 0) > CurTime() then scale = math_min(scale, 80 / total) end
    return scale
end

function Walk.AirCmdScale(ply, ps, input)
    local fmove, rmove = input.forwardmove, input.rightmove
    local total = math_sqrt(rmove * rmove + fmove * fmove)
    local largest = math_max(math_abs(fmove), math_abs(rmove))
    if largest == 0 then return 0 end
    local scale = input.speed * largest / (total * 127)
    if HasFlag(ps.flags, PMF.WALKING) or ply.m_MWCLeaning then
        scale = scale * 0.4000000059604645
    end
    return scale * ply:GetNW2Float("IW4MoveSpeedScale", 1)
end

local function WishDirection(input, fmove, rmove)
    local forward, right = input.flatForward, input.flatRight
    local wx = forward.x * fmove + right.x * rmove
    local wy = fmove * forward.y + rmove * right.y
    local length = math_sqrt(wx * wx + wy * wy)
    if length == 0 then return 0, 0, 0 end
    return wx / length, wy / length, length
end

function Walk.CheckJump(ps, input, now)
    if HasFlag(ps.flags, PMF.NO_JUMP) or HasFlag(ps.flags, PMF.MANTLE) then return false end
    if now - ps.jumpTime < JUMP_COOLDOWN then return false end
    if Stance.EffectiveStance(ps) ~= 0 then return false end
    if bit_band(input.buttons, BUTTON.UP) == 0 then return false end
    if bit_band(input.oldButtons, BUTTON.UP) ~= 0 then
        input.buttons = bit_band(input.buttons, bit.bnot(BUTTON.UP))
        return false
    end
    return true
end

function Walk.JumpStart(ps, vel, origin, gravity, now)
    local launch = gravity * (DVAR.jump_height + DVAR.jump_height)
    if HasFlag(ps.flags, PMF.JUMPING) and ps.pmTime <= LAND_WINDOW then
        launch = launch / Walk.ReduceFactor(ps)
    end
    ps.jumpOriginZ = origin.z
    ps.jumpTime = now
    vel.z = math_sqrt(launch)
    ps.flags = SetFlag(ps.flags, PMF.HARDLANDING + PMF.KNOCKBACK, false)
    ps.flags = SetFlag(ps.flags, PMF.JUMPING, true)
    ps.pmTime = 0
    ps.flags = SetFlag(ps.flags, PMF.SPRINT_BUTTON_UP, false)
end

function Walk.ClearJumpState(ps, vel, origin)
    local pmTime = ps.pmTime
    local scale = 1
    if pmTime <= LAND_WINDOW then
        if pmTime ~= 0 then return end
        if ps.jumpOriginZ + LEDGE_HEIGHT <= origin.z then
            scale = 0.5
            ps.pmTime = LEDGE_WINDOW
        else
            scale = 0.64999998
            ps.pmTime = LAND_WINDOW
        end
    else
        ps.flags = SetFlag(ps.flags, PMF.JUMPING, false)
        ps.jumpOriginZ = 0
        scale = 0.64999998
    end
    vel:SetUnpacked(vel.x * scale, vel.y * scale, scale * vel.z)
end

local function GroundAccel(ps)
    local accel
    local stance = Stance.EffectiveStance(ps)
    if stance == 1 or stance == 3 then
        accel = ACCEL_PRONE
    elseif stance == 2 then
        accel = ACCEL_CROUCH
    else
        accel = ACCEL_STAND
    end
    if HasFlag(ps.flags, PMF.KNOCKBACK) then accel = 1 end
    if HasFlag(ps.flags, PMF.HARDLANDING) then accel = accel * 0.25 end
    return accel
end

function Walk.AirMove(ply, ps, input, vel, frametime)
    Walk.Friction(ps, vel, false, frametime)
    local scale = Walk.AirCmdScale(ply, ps, input)
    local dx, dy, length = WishDirection(input, input.forwardmove, input.rightmove)
    input.wishX, input.wishY, input.wishSpeed = dx, dy, length * scale
    Walk.Accelerate(vel, dx, dy, 0, length * scale, ACCEL_AIR, frametime)
end

function Walk.WalkMove(ply, ps, input, wep, vel, origin, gravity, now, frametime)
    if HasFlag(ps.flags, PMF.JUMPING) then
        Walk.ClearJumpState(ps, vel, origin)
    end
    if HasFlag(ps.flags, PMF.SPRINTING) then
        input.rightmove = Truncate(DVAR.player_sprintStrafeSpeedScale * input.rightmove)
    end
    if Walk.CheckJump(ps, input, now) then
        Walk.JumpStart(ps, vel, origin, gravity, now)
        Walk.AirMove(ply, ps, input, vel, frametime)
        return true
    end

    Walk.Friction(ps, vel, true, frametime)
    local scale = Walk.CmdScale(ply, ps, input, wep, now)
    local dx, dy, length = WishDirection(input, input.forwardmove, input.rightmove)
    input.wishX, input.wishY, input.wishSpeed = dx, dy, length * scale
    Walk.Accelerate(vel, dx, dy, 0, length * scale, GroundAccel(ps), frametime)
    if HasFlag(ps.flags, PMF.KNOCKBACK) then
        vel.z = vel.z - gravity * frametime
    end
    return false
end

function Walk.FallHeight(prevZ, prevVelZ, z, gravity)
    local dist = prevZ - z
    local den = prevVelZ * prevVelZ + 2 * gravity * dist
    if den < 0 then return nil end
    return den / (2 * gravity)
end

function Walk.FallDamage(height)
    local minHeight, maxHeight = DVAR.bg_fallDamageMinHeight, DVAR.bg_fallDamageMaxHeight
    if height <= minHeight then return 0 end
    if height < maxHeight then return Truncate((height - minHeight) / (maxHeight - minHeight) * 100) end
    return 100
end

function Walk.LandDip(height)
    if height <= 12 then return 0 end
    return math_min(Truncate((height - 12) / 26 * 4 + 4), 24)
end

function Walk.CrashLand(ps, vel, height, damage)
    if damage == 0 then
        if height >= 12 then
            vel:SetUnpacked(vel.x * 0.67000002, vel.y * 0.67000002, vel.z * 0.67000002)
        end
        return
    end
    if damage >= 100 then
        vel:SetUnpacked(vel.x * 0.67000002, vel.y * 0.67000002, vel.z * 0.67000002)
    else
        local duration = 35 * damage + 500
        local scale
        if duration <= 2000 then
            if duration > 500 then
                scale = duration < 1500 and 0.5 - (duration - 500) / 1000 * 0.300000011920929 or 0.2
            else
                scale = 0.5
            end
        else
            scale = 0.2
            duration = 2000
        end
        ps.flags = SetFlag(ps.flags, PMF.HARDLANDING, true)
        ps.pmTime = duration
        vel:SetUnpacked(vel.x * scale, vel.y * scale, scale * vel.z)
    end
end

function Walk.StepSlowdown(ps, vel, stepped)
    local size = HasFlag(ps.flags, PMF.PRONE) and 10 or 18
    local amount = math_min(math_abs(stepped), size)
    local scale = (1 - amount / size) * 0.800000011920929 + 0.199999988079071
    vel:SetUnpacked(vel.x * scale, vel.y * scale, vel.z * scale)
end

function Walk.JumpStepHeight(ps, startZ)
    local apex = ps.jumpOriginZ + DVAR.jump_height
    if apex <= startZ then return nil end
    if apex < startZ + 18 then return apex - startZ end
    return 18
end

function Walk.ClampVelocityAfterJumpStep(ps, vel, z, startZ, gravity)
    if z - startZ <= 0 then return end
    local remaining = ps.jumpOriginZ + DVAR.jump_height - z
    if remaining < 0.1000000014901161 then
        vel.z = 0
        return
    end
    local cap = math_sqrt(gravity * (remaining + remaining))
    if cap < vel.z then vel.z = cap end
end
