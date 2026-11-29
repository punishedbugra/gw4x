local IW4 = IW4

local Angle = Angle
local CLIENT = CLIENT
local ClientsideModel = ClientsideModel
local IsValid = IsValid
local Matrix = Matrix
local Vector = Vector
local bit_band = bit.band
local math_abs = math.abs
local math_cos = math.cos
local math_max = math.max
local math_NormalizeAngle = math.NormalizeAngle
local math_rad = math.rad
local math_sin = math.sin
local math_sqrt = math.sqrt
local setmetatable = setmetatable
local vector_origin = vector_origin

local Anim = IW4.Anim
local Weapons = IW4.Weapons
local PMF = IW4.PMF
local DVAR = IW4.DVAR
local FLOAT = IW4.STATE_FLOAT
local INT = IW4.STATE_INT
local HasFlag = IW4.HasFlag
local FLAG = Anim.FLAG

local SWING_MIN = 0.5
local SWING_SCALE = 0.05
local TORSO_PITCH_SPEED = 0.15
local TORSO_PITCH_CLAMP = 45
local TORSO_YAW_CLAMP = 90
local TORSO_YAW_CLAMP_FIRING = 45
local LEGS_YAW_CLAMP = 150
local CONTROL_ANGLE_RATE = 0.36
local CONTROL_OFFSET_RATE = 0.1
local CONTROL_COUNT = 18
local CONTROL_EPSILON = 0.001
local LEAN_ROLL = 46.25
local LEAN_TAG_ROLL = 3.75
local PRONE_PITCH_UP = 0.5
local PRONE_PITCH_DOWN = 0.25
local PRONE_SHIFT_BACK = 24
local PRONE_SHIFT_SIDE = 12
local PRONE_SHIFT_LEAN = 16
local IDLE_MASK = 0x6
local LADDER_MASK = 0xC0000
local TURN_MASK = 0x3C000
local TURN_RIGHT = 14
local TURN_LEFT = 15
local INVALID_BONE = "__INVALIDBONE__"
local RIG_BONES = {
    pelvis = "ValveBiped.Bip01_Pelvis",
    low = "ValveBiped.Bip01_Spine1",
    up = "ValveBiped.Bip01_Spine2",
    top = "ValveBiped.Bip01_Spine4"
}

local poses = setmetatable({}, {__mode = "k"})
local rigs = {}

local function NewPose()
    local control, target = {}, {}
    for i = 1, CONTROL_COUNT do
        control[i] = 0
        target[i] = 0
    end
    return {
        legsYaw = 0,
        legsYawing = false,
        torsoYaw = 0,
        torsoYawing = false,
        torsoPitch = 0,
        torsoPitching = false,
        control = control,
        target = target,
        turnEnd = 0,
        started = false
    }
end

function Anim.Pose(ply)
    local pose = poses[ply]
    if pose == nil then
        pose = NewPose()
        poses[ply] = pose
    end
    return pose
end

function Anim.PeekPose(ply)
    return poses[ply]
end

function Anim.ResetPose(ply)
    poses[ply] = nil
end

local function AngleMod(angle)
    return angle % 360
end

local function AngleSubtract(a, b)
    return math_NormalizeAngle(a - b)
end

function Anim.IsTurn(info)
    return info ~= nil and bit_band(info.movetypes[1], TURN_MASK) ~= 0
end

local function SwingAngles(angle, swinging, destination, tolerance, clamp, speed, frametime)
    if not swinging then
        local swing = AngleSubtract(angle, destination)
        if swing <= tolerance and swing >= -tolerance then return angle, false end
        swinging = true
    end
    local swing = AngleSubtract(destination, angle)
    local scale = math_max(math_abs(swing) * SWING_SCALE, SWING_MIN)
    local move
    if swing < 0 then
        move = scale * frametime * -speed
        if move > swing then
            swinging = true
        else
            move = swing
            swinging = false
        end
    else
        move = scale * frametime * speed
        if move < swing then
            swinging = true
        else
            move = swing
            swinging = false
        end
    end
    angle = AngleMod(angle + move)
    swing = AngleSubtract(destination, angle)
    if swing > clamp then
        angle = AngleMod(destination - clamp)
    elseif swing < -clamp then
        angle = AngleMod(destination + clamp)
    end
    return angle, swinging
end

local function PlayerAngles(pose, frametime, viewAngles, movementDir, flags, legsInfo, firing)
    local viewYaw = AngleMod(viewAngles.y)
    if not pose.started then
        pose.started = true
        pose.legsYaw = viewYaw
        pose.torsoYaw = viewYaw
    end
    local movetypes = legsInfo ~= nil and legsInfo.movetypes[1] or 0
    local ladder = bit_band(movetypes, LADDER_MASK) ~= 0
    local prone = HasFlag(flags, PMF.PRONE)
    if ladder then
        pose.legsYawing = true
        pose.torsoYawing = true
        pose.torsoPitching = true
    elseif bit_band(movetypes, IDLE_MASK) ~= 0 then
        if firing then
            pose.torsoYawing = true
            pose.torsoPitching = true
        end
    else
        pose.legsYawing = true
        pose.torsoYawing = true
        pose.torsoPitching = true
    end

    local moveYaw = viewYaw + movementDir
    local legsTarget = moveYaw
    local torsoTarget, torsoClamp
    if ladder then
        torsoTarget, torsoClamp = moveYaw, 0
    elseif prone then
        torsoTarget, torsoClamp = viewYaw, TORSO_YAW_CLAMP
    elseif firing then
        torsoTarget, torsoClamp = viewYaw, TORSO_YAW_CLAMP_FIRING
    elseif HasFlag(flags, PMF.SIGHT_AIMING) then
        torsoTarget, torsoClamp = viewYaw, TORSO_YAW_CLAMP
    else
        torsoTarget, torsoClamp = viewYaw + movementDir * DVAR.player_move_factor_on_torso, TORSO_YAW_CLAMP
    end
    pose.torsoYaw, pose.torsoYawing = SwingAngles(pose.torsoYaw, pose.torsoYawing, torsoTarget, 0, torsoClamp,
        DVAR.bg_swingSpeed, frametime)

    if prone then
        pose.legsYaw = viewYaw
        pose.legsYawing = false
    else
        local tolerance, target = 0, legsTarget
        if legsInfo ~= nil and bit_band(legsInfo.flags, FLAG.STRAFE_LEFT + FLAG.STRAFE_RIGHT) ~= 0 then
            pose.legsYawing = false
            target = viewYaw
        elseif not pose.legsYawing then
            tolerance = DVAR.bg_legYawTolerance
        end
        pose.legsYaw, pose.legsYawing = SwingAngles(pose.legsYaw, pose.legsYawing, target, tolerance,
            LEGS_YAW_CLAMP, DVAR.bg_swingSpeed, frametime)
    end
    if ladder then
        pose.torsoYaw = moveYaw
        pose.legsYaw = moveYaw
    end

    local pitchTarget = 0
    if not ladder then pitchTarget = AngleSubtract(viewAngles.p, 0) * 2 end
    pose.torsoPitch, pose.torsoPitching = SwingAngles(pose.torsoPitch, pose.torsoPitching, pitchTarget, 0,
        TORSO_PITCH_CLAMP, TORSO_PITCH_SPEED, frametime)
    return viewYaw
end

local function LeanSide(lean, crouched, left, right, crouchLeft, crouchRight)
    if crouched then return lean <= 0 and DVAR[crouchLeft] or DVAR[crouchRight] end
    return lean <= 0 and DVAR[left] or DVAR[right]
end

local function Controllers(pose, out, flags, viewYaw, lean, torsoPitch, waistPitch)
    local pitch = AngleSubtract(pose.torsoPitch, 0)
    local yaw = AngleSubtract(pose.torsoYaw, pose.legsYaw)
    local prone = HasFlag(flags, PMF.PRONE)
    local crouched = HasFlag(flags, PMF.DUCKED)
    if prone then pitch = pitch <= 0 and pitch * PRONE_PITCH_DOWN or pitch * PRONE_PITCH_UP end
    local roll = LEAN_ROLL * lean
    local shift = 0
    if lean ~= 0 then
        shift = -LeanSide(lean, crouched, "player_lean_shift_left", "player_lean_shift_right",
            "player_lean_shift_crouch_left", "player_lean_shift_crouch_right") * lean
    end
    local slope = 0
    if torsoPitch ~= 0 or waistPitch ~= 0 then slope = AngleSubtract(torsoPitch, waistPitch) end
    for i = 1, CONTROL_COUNT do out[i] = 0 end
    out[14] = AngleSubtract(pose.legsYaw, viewYaw)
    if prone then
        local radians = math_rad(yaw)
        local c, s = math_cos(radians), math_sin(radians)
        out[13] = torsoPitch
        out[16] = -PRONE_SHIFT_BACK * (1 - c)
        shift = shift - PRONE_SHIFT_SIDE * s
        if s * lean > 0 then shift = shift - (1 - c) * lean * PRONE_SHIFT_LEAN end
        out[1], out[2], out[3] = slope, -1.2 * roll, 0.3 * roll
        out[4], out[5], out[6] = 0, 0.1 * yaw - 0.2 * roll, 0.2 * roll
        out[7], out[8], out[9] = pitch, 0.8 * yaw + roll, -0.2 * roll
    else
        if lean ~= 0 then
            roll = LeanSide(lean, crouched, "player_lean_rotate_left", "player_lean_rotate_right",
                "player_lean_rotate_crouch_left", "player_lean_rotate_crouch_right") * roll
        end
        out[15] = LEAN_TAG_ROLL * lean
        out[1], out[2], out[3] = 0.2 * pitch + slope, 0.4 * yaw, 0.5 * roll
        out[4], out[5], out[6] = 0.3 * pitch, 0.4 * yaw, 0.5 * roll
        out[7], out[8], out[9] = 0.5 * pitch, 0.2 * yaw, -0.6 * roll
    end
    out[10] = -slope
    out[17] = shift
end

local function LimitControllers(pose, frametime)
    local control, target = pose.control, pose.target
    local maxAngle = frametime * CONTROL_ANGLE_RATE
    for i = 1, 15 do
        local delta = target[i] - control[i]
        if delta > maxAngle then
            control[i] = control[i] + maxAngle
        elseif delta < -maxAngle then
            control[i] = control[i] - maxAngle
        else
            control[i] = target[i]
        end
    end
    local dx, dy, dz = target[16] - control[16], target[17] - control[17], target[18] - control[18]
    local distance = math_sqrt(dx * dx + dy * dy + dz * dz)
    if distance == 0 then return end
    local fraction = frametime * CONTROL_OFFSET_RATE / distance
    if fraction >= 1 then
        control[16], control[17], control[18] = target[16], target[17], target[18]
        return
    end
    control[16] = control[16] + dx * fraction
    control[17] = control[17] + dy * fraction
    control[18] = control[18] + dz * fraction
end

function Anim.UpdatePose(ply, pose, frametime, legsInfo, firing)
    local flags = ply:GetDTInt(INT.flags)
    if Anim.IsTurn(legsInfo) then pose.legsYaw = pose.torsoYaw end
    local viewYaw = PlayerAngles(pose, frametime, ply:EyeAngles(), ply:GetDTFloat(FLOAT.movementDir), flags,
        legsInfo, firing)
    Controllers(pose, pose.target, flags, viewYaw, Weapons.LeanFraction(ply), ply:GetDTFloat(FLOAT.proneTorsoPitch),
        ply:GetDTFloat(FLOAT.proneDirectionPitch))
    LimitControllers(pose, frametime)
end

function Anim.PoseIdle(pose, entityYaw, viewYaw)
    local offset = AngleSubtract(viewYaw, entityYaw)
    if offset > CONTROL_EPSILON or offset < -CONTROL_EPSILON then return false end
    local c = pose.control
    for i = 1, CONTROL_COUNT do
        if c[i] > CONTROL_EPSILON or c[i] < -CONTROL_EPSILON then return false end
    end
    return true
end

function Anim.TurnCheck(pose, now)
    if pose.legsYawing then
        local turn = pose.torsoYaw >= pose.legsYaw and TURN_LEFT or TURN_RIGHT
        pose.legsYaw = pose.torsoYaw
        if pose.turnEnd < now then pose.turnEnd = 0 end
        return turn
    end
    local turnEnd = pose.turnEnd
    if turnEnd > now then
        pose.legsYaw = pose.torsoYaw
        return 0
    end
    if turnEnd ~= 0 then
        pose.turnEnd = 0
        pose.legsYaw = pose.torsoYaw
    end
    return 0
end

local function RigKey(ent)
    return ent:GetModel() .. "#" .. ent:GetBoneCount()
end

local function BuildRig(ent)
    local rig = {groups = {}}
    for name, boneName in pairs(RIG_BONES) do
        local bone = ent:LookupBone(boneName)
        if bone == nil or ent:GetBoneName(bone) == INVALID_BONE then return nil end
        rig[name] = bone
    end
    for bone = 0, ent:GetBoneCount() - 1 do
        local group = 0
        if ent:GetBoneName(bone) ~= INVALID_BONE then
            local walk = bone
            while walk ~= nil and walk >= 0 do
                if walk == rig.top then
                    group = math_max(group, 3)
                elseif walk == rig.up then
                    group = math_max(group, 2)
                elseif walk == rig.pelvis then
                    group = math_max(group, 1)
                end
                walk = ent:GetBoneParent(walk)
            end
        end
        rig.groups[bone] = group
    end
    return rig
end

function Anim.CachedRig(ent)
    return rigs[RigKey(ent)] or nil
end

function Anim.Rig(ent)
    local key = RigKey(ent)
    local rig = rigs[key]
    if rig ~= nil then return rig or nil end
    rig = BuildRig(ent)
    if rig == nil and CLIENT then
        local model = ClientsideModel(ent:GetModel(), RENDERGROUP_OPAQUE)
        if IsValid(model) then
            model:SetNoDraw(true)
            model:SetupBones()
            rig = BuildRig(model)
            model:Remove()
        end
        rigs[key] = rig or false
        return rig
    end
    rigs[key] = rig
    return rig
end

local entityMatrix = Matrix()
local viewMatrix = Matrix()
local tagMatrix = Matrix()
local rootMatrix = Matrix()
local axesMatrix = Matrix()
local inverseAxes = Matrix()
local rotationMatrix = Matrix()
local pointMatrix = Matrix()
local composites = {Matrix(), Matrix(), Matrix(), Matrix()}
local entityAngles = Angle()
local viewAngles = Angle()
local controlAngle = Angle()
local tagOffset = Vector()
local negativePivot = Vector()

local function Pivoted(out, pivot, rotation)
    out:Identity()
    out:Translate(pivot)
    out:Mul(rotation)
    negativePivot:SetUnpacked(-pivot.x, -pivot.y, -pivot.z)
    out:Translate(negativePivot)
end

local function Stage(out, previous, pivot, pitch, yaw, roll)
    controlAngle.p, controlAngle.y, controlAngle.r = pitch, yaw, roll
    rotationMatrix:Set(axesMatrix)
    rotationMatrix:Rotate(controlAngle)
    rotationMatrix:Mul(inverseAxes)
    Pivoted(out, pivot, rotationMatrix)
    out:Mul(previous)
end

local function TransformPoint(composite, point)
    pointMatrix:Set(composite)
    pointMatrix:Translate(point)
    return pointMatrix:GetTranslation()
end

function Anim.Composites(origin, entityYaw, viewYaw, c, pelvisBase, lowBase, upBase)
    entityAngles.y = entityYaw
    entityMatrix:Identity()
    entityMatrix:Translate(origin)
    entityMatrix:Rotate(entityAngles)
    viewAngles.y = viewYaw
    viewMatrix:Identity()
    viewMatrix:Translate(origin)
    viewMatrix:Rotate(viewAngles)
    tagOffset:SetUnpacked(c[16], c[17], c[18])
    controlAngle.p, controlAngle.y, controlAngle.r = c[13], c[14], c[15]
    tagMatrix:Identity()
    tagMatrix:Translate(tagOffset)
    tagMatrix:Rotate(controlAngle)
    rootMatrix:Set(viewMatrix)
    rootMatrix:Mul(tagMatrix)
    axesMatrix:Set(rootMatrix)
    axesMatrix:SetTranslation(vector_origin)
    inverseAxes:Set(axesMatrix:GetInverseTR())
    local root = composites[1]
    root:Set(rootMatrix)
    root:Mul(entityMatrix:GetInverseTR())

    local pelvis = composites[2]
    Stage(pelvis, root, TransformPoint(root, pelvisBase), c[10], c[11], c[12])
    local low = composites[3]
    if lowBase ~= nil then
        Stage(low, pelvis, TransformPoint(pelvis, lowBase), c[1], c[2], c[3])
    else
        low:Set(pelvis)
    end
    local top = composites[4]
    if upBase ~= nil then
        Stage(top, low, TransformPoint(low, upBase), c[4], c[5], c[6])
    else
        top:Set(low)
    end
    return composites
end
