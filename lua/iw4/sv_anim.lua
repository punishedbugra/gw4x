local IW4 = IW4

local CurTime = CurTime
local FindMetaTable = FindMetaTable
local IsValid = IsValid
local Matrix = Matrix
local angle_zero = angle_zero
local bit_band = bit.band
local math_max = math.max
local math_min = math.min
local pairs = pairs
local player_Iterator = player.Iterator
local setmetatable = setmetatable
local vector_origin = vector_origin

local Anim = IW4.Anim
local FLOAT = IW4.STATE_FLOAT
local FLAG = Anim.FLAG

local ENTITY = FindMetaTable("Entity")
local ManipulateBoneAngles = ENTITY.ManipulateBoneAngles
local ManipulateBonePosition = ENTITY.ManipulateBonePosition

local FRAME_MAX = 0.25
local GROUP_UP = 2

local records = IW4.AnimServerRecords or setmetatable({}, {__mode = "k"})
IW4.AnimServerRecords = records
local model = Matrix()

local function Current(ply, record, bone)
    local angles, position = ply:GetManipulateBoneAngles(bone), ply:GetManipulateBonePosition(bone)
    local written = record.written[bone]
    if written == nil or written[1] ~= angles or written[2] ~= position then
        record.external[bone] = {angles, position}
    end
    return angles, position
end

local function Scratch()
    local function Slot()
        return {animLocal = Matrix(), parentBase = Matrix(), base = Matrix(), undo = Matrix()}
    end
    return {rotation = Matrix(), inverse = Matrix(), external = Matrix(), target = Matrix(), final = Matrix(),
        finalParent = Matrix(), pelvisLocal = Matrix(), pelvisBase = Matrix(), undoPelvis = Matrix(),
        lowBase = Matrix(), up = Slot(), top = Slot()}
end

local scratch = Scratch()

local function AnimLocal(out, rotation, parentWorld, world, angles, position)
    out:Set(parentWorld)
    out:InvertTR()
    out:Mul(world)
    rotation:Identity()
    rotation:SetAngles(angles)
    rotation:InvertTR()
    out:Mul(rotation)
    local translation = out:GetTranslation()
    translation:Sub(position)
    out:SetTranslation(translation)
    return out
end

local function ExternalLocal(out, animLocal, external)
    out:Set(animLocal)
    if external == nil then return out end
    out:Rotate(external[1])
    local translation = out:GetTranslation()
    translation:Add(external[2])
    out:SetTranslation(translation)
    return out
end

local function Write(ply, record, bone, animLocal, finalParent, finalBone)
    local target = scratch.target
    target:Set(finalParent)
    target:InvertTR()
    target:Mul(finalBone)
    local rotation = scratch.rotation
    rotation:Set(animLocal)
    rotation:SetTranslation(vector_origin)
    rotation:InvertTR()
    rotation:Mul(target)
    ManipulateBoneAngles(ply, bone, rotation:GetAngles(), false)
    local translation = target:GetTranslation()
    translation:Sub(animLocal:GetTranslation())
    ManipulateBonePosition(ply, bone, translation, false)
    local written = record.written[bone]
    if written == nil then
        written = {}
        record.written[bone] = written
    end
    written[1], written[2] = ply:GetManipulateBoneAngles(bone), ply:GetManipulateBonePosition(bone)
end

local function Child(ply, record, rig, bone, undoPelvis, undoUp, isTop)
    if bone == nil then return nil end
    local parent = ply:GetBoneParent(bone)
    if parent == nil or parent < 0 then return nil end
    local undo = rig.groups[parent] == GROUP_UP and undoUp or undoPelvis
    if undo == nil then return nil end
    local world, parentWorld = ply:GetBoneMatrix(bone), ply:GetBoneMatrix(parent)
    if world == nil or parentWorld == nil then return nil end
    local slot = isTop and scratch.top or scratch.up
    local angles, position = Current(ply, record, bone)
    AnimLocal(slot.animLocal, scratch.rotation, parentWorld, world, angles, position)
    slot.parentBase:Set(undo)
    slot.parentBase:Mul(parentWorld)
    slot.base:Set(slot.parentBase)
    slot.base:Mul(ExternalLocal(scratch.external, slot.animLocal, record.external[bone]))
    local inverse = scratch.inverse
    inverse:Set(world)
    inverse:InvertTR()
    slot.undo:Set(slot.base)
    slot.undo:Mul(inverse)
    return slot
end

local function Apply(ply, record, pose)
    local pelvisWorld = ply:GetBoneMatrix(0)
    if pelvisWorld == nil then return end
    local rig = Anim.Rig(ply)
    if rig == nil or rig.pelvis == nil then return end
    local pelvis = rig.pelvis
    pelvisWorld = ply:GetBoneMatrix(pelvis)
    if pelvisWorld == nil then return end
    model:Identity()
    model:Translate(ply:GetPos())
    model:Rotate(ply:GetAngles())

    local angles, position = Current(ply, record, pelvis)
    local pelvisLocal = AnimLocal(scratch.pelvisLocal, scratch.rotation, model, pelvisWorld, angles, position)
    local pelvisBase = scratch.pelvisBase
    pelvisBase:Set(model)
    pelvisBase:Mul(ExternalLocal(scratch.external, pelvisLocal, record.external[pelvis]))
    local inverse = scratch.inverse
    inverse:Set(pelvisWorld)
    inverse:InvertTR()
    local undoPelvis = scratch.undoPelvis
    undoPelvis:Set(pelvisBase)
    undoPelvis:Mul(inverse)

    local lowWorld = rig.low ~= nil and ply:GetBoneMatrix(rig.low) or nil
    local lowBase = nil
    if lowWorld ~= nil then
        lowBase = scratch.lowBase
        lowBase:Set(undoPelvis)
        lowBase:Mul(lowWorld)
    end
    local up = Child(ply, record, rig, rig.up, undoPelvis, nil, false)
    local top = up ~= nil and Child(ply, record, rig, rig.top, undoPelvis, up.undo, true) or nil

    local composites = Anim.Composites(ply:GetPos(), ply:GetAngles().y, ply:EyeAngles().y, pose.control,
        pelvisBase:GetTranslation(), lowBase ~= nil and lowBase:GetTranslation() or nil,
        up ~= nil and up.base:GetTranslation() or nil)
    local final, finalParent = scratch.final, scratch.finalParent
    final:Set(composites[2])
    final:Mul(pelvisBase)
    Write(ply, record, pelvis, pelvisLocal, model, final)
    if up ~= nil then
        finalParent:Set(composites[2])
        finalParent:Mul(up.parentBase)
        final:Set(composites[3])
        final:Mul(up.base)
        Write(ply, record, rig.up, up.animLocal, finalParent, final)
    end
    if top ~= nil then
        finalParent:Set(composites[3])
        finalParent:Mul(top.parentBase)
        final:Set(composites[4])
        final:Mul(top.base)
        Write(ply, record, rig.top, top.animLocal, finalParent, final)
    end
end

local function Release(ply, record)
    records[ply] = nil
    Anim.ResetPose(ply)
    if not IsValid(ply) then return end
    for bone in pairs(record.written) do
        local external = record.external[bone]
        ManipulateBoneAngles(ply, bone, external ~= nil and external[1] or angle_zero, false)
        ManipulateBonePosition(ply, bone, external ~= nil and external[2] or vector_origin, false)
    end
end

hook.Add("Think", "IW4Anim_ServerPose", function()
    local now = CurTime()
    for _, ply in player_Iterator() do
        local record = records[ply]
        if Anim.Drives(ply) then
            if record == nil then
                record = {time = now, external = {}, written = {}}
                records[ply] = record
                Anim.ResetPose(ply)
            end
            local dt = math_min(math_max(now - record.time, 0), FRAME_MAX)
            record.time = now
            local torsoInfo = Anim.Info(ply:GetDTFloat(FLOAT.torsoAnim))
            local firing = torsoInfo ~= nil and bit_band(torsoInfo.flags, FLAG.FIRE) ~= 0
            local pose = Anim.Pose(ply)
            Anim.UpdatePose(ply, pose, dt * 1000, Anim.Info(ply:GetDTFloat(FLOAT.legsAnim)), firing)
            Apply(ply, record, pose)
        elseif record ~= nil then
            Release(ply, record)
        end
    end
end)
