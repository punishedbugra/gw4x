local bucketModel = "models/props_junk/plasticbucket001a.mdl"
local bucketSize
local propClasses = {prop_physics = true, prop_physics_multiplayer = true, prop_physics_override = true}

local function measureBucket()
    local probe = ents.Create("prop_physics")
    if not IsValid(probe) then return end
    probe:SetModel(bucketModel)
    local mins, maxs = probe:GetModelBounds()
    probe:Remove()
    if mins and maxs and maxs.z > mins.z then bucketSize = maxs - mins end
end

local function configure(ent)
    if not IsValid(ent) then return end
    local class = ent:GetClass()
    if ent:IsRagdoll() or class == "prop_ragdoll" or class == "hl2mp_ragdoll" then
        ent:SetCollisionGroup(COLLISION_GROUP_WORLD)
        return
    end
    if not bucketSize or not propClasses[class] or ent:GetMoveType() ~= MOVETYPE_VPHYSICS then return end
    local group = ent:GetCollisionGroup()
    if group ~= COLLISION_GROUP_NONE and group ~= COLLISION_GROUP_INTERACTIVE and group ~= COLLISION_GROUP_INTERACTIVE_DEBRIS then return end
    if not IsValid(ent:GetPhysicsObject()) then return end
    local mins, maxs = ent:GetModelBounds()
    if not mins or not maxs then return end
    local size = (maxs - mins) * ent:GetModelScale()
    if size.x <= bucketSize.x and size.y <= bucketSize.y and size.z <= bucketSize.z then
        ent:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
    end
end

local function configureMap()
    if not bucketSize then measureBucket() end
    for class in pairs(propClasses) do
        for _, ent in ipairs(ents.FindByClass(class)) do configure(ent) end
    end
    for _, ent in ipairs(ents.FindByClass("prop_ragdoll")) do configure(ent) end
    for _, ent in ipairs(ents.FindByClass("hl2mp_ragdoll")) do configure(ent) end
end
hook.Add("InitPostEntity", "GW4X.WorldPhysics.Map", configureMap)
hook.Add("PostCleanupMap", "GW4X.WorldPhysics.Map", configureMap)
hook.Add("OnEntityCreated", "GW4X.WorldPhysics.Created", function(ent)
    local class = ent:GetClass()
    if propClasses[class] or class == "prop_ragdoll" or class == "hl2mp_ragdoll" then
        timer.Simple(0, function() configure(ent) end)
    end
end)
local lifetime, settleTime = 15, 4

local function configureCharacter(ent)
    if not IsValid(ent) then return end
    local nonPlayer = ent:IsNPC() or ent:IsNextBot()
    if not nonPlayer and not ent:IsPlayer() then return end
    if ent:GetBloodColor() ~= BLOOD_COLOR_MECH then ent:SetBloodColor(DONT_BLEED) end
    if nonPlayer then ent:SetShouldServerRagdoll(true) end
end
hook.Add("PlayerSpawn", "GW4X.WorldPhysics.Blood", function(ply)
    configureCharacter(ply)
    timer.Simple(0, function() configureCharacter(ply) end)
end)
hook.Add("OnEntityCreated", "GW4X.WorldPhysics.Blood", function(ent)
    if ent:IsNPC() or ent:IsNextBot() then timer.Simple(0, function() configureCharacter(ent) end) end
end)
for _, ent in ents.Iterator() do configureCharacter(ent) end

hook.Remove("DoPlayerDeath", "GW4X.WorldPhysics.ServerCorpse")

local function retainCorpse(victim, corpse)
    if not IsValid(corpse) or corpse.GW4XRetained then return end
    configure(corpse)
    if not IsValid(victim) or not (victim:IsPlayer() or victim:IsNPC() or victim:IsNextBot()) then return end
    corpse.GW4XRetained = true
    local isPlayer = victim:IsPlayer()
    if isPlayer then
        corpse:SetNW2Bool("GW4X_PersistentCorpse", true)
        local anim = IW4 and IW4.Anim
        if anim and anim.Enabled() then
            local index = bit.band(anim.GetLegs(victim), anim.INDEX)
            local info = anim.Info(index)
            local sequence = info and bit.band(info.flags, anim.FLAG.NO_RATE) ~= 0 and anim.Sequence(victim, index) or -1
            if sequence >= 0 then
                corpse:SetNW2Int("GW4X_DeathAnimIndex", index)
                corpse:SetNW2Int("GW4X_DeathAnimSequence", sequence)
                corpse:SetNW2Vector("GW4X_DeathAnimOrigin", victim:GetPos())
                local pose = anim.PeekPose(victim)
                corpse:SetNW2Float("GW4X_DeathAnimYaw", pose and pose.legsYaw or victim:GetAngles().y)
            end
        end

        -- Leave the handle available to death hooks, then let the corpse outlive its owner's next spawn.
        timer.Simple(0, function()
            if IsValid(victim) and IsValid(corpse) and victim:GetRagdollEntity() == corpse
                and victim:GetInternalVariable("m_hRagdoll") == corpse then
                victim:SetSaveValue("m_hRagdoll", NULL)
            end
        end)
    end

    timer.Simple(settleTime, function()
        if not IsValid(corpse) then return end
        for i = 0, corpse:GetPhysicsObjectCount() - 1 do
            local phys = corpse:GetPhysicsObjectNum(i)
            if IsValid(phys) then phys:EnableMotion(false) end
        end
    end)
    SafeRemoveEntityDelayed(corpse, lifetime)
end
hook.Add("CreateEntityRagdoll", "GW4X.WorldPhysics.Ragdoll", retainCorpse)
hook.Add("PlayerDeath", "GW4X.WorldPhysics.Corpse", function(ply)
    retainCorpse(ply, ply:GetRagdollEntity())
end)
