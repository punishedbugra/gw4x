local FM = GW4X.FactionModels

function FM.UpdatePlayer(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local desired = ply:GetNW2String("GW4X_FactionModel", "")
    if desired == "" then return end
    local preferred = ply:GetNW2String("GW4X_FallbackModel", "")
    local model = FM.CanUse(desired) and desired
        or FM.FallbackModel(preferred)
    if model and ply:GetModel() ~= model then
        -- This client's missing downloads must not make any replicated player
        -- invisible/an error model. Only the local rendered model is substituted.
        FM.SetModel(ply, model)
        if model ~= desired then
            local preferredFallback = model == preferred
            ply:SetSkin(preferredFallback and ply:GetNW2Int("GW4X_FallbackSkin", 0) or 0)
            ply:SetBodyGroups(preferredFallback and ply:GetNW2String("GW4X_FallbackBody", "00000000") or "00000000")
        elseif FM.CustomPaths[desired] then
            ply:SetSkin(ply:GetNW2Int("GW4X_FactionSkin", ply:GetSkin()))
            ply:SetBodyGroups(ply:GetNW2String("GW4X_FactionBody", "0000000000000000"))
        end
    end
end

function FM.UpdateRagdoll(ragdoll)
    if not IsValid(ragdoll) then return end
    local look = FM.ReadCorpseLook(ragdoll) or ragdoll.GW4XCorpseLook
    if not look then return end
    ragdoll.GW4XCorpseLook = look
    FM.ApplyLook(ragdoll, look)
end
hook.Add("CreateClientsideRagdoll", "GW4X.FactionModels.ClientCorpse", function(ply, ragdoll)
    if IsValid(ragdoll) and not ragdoll.GW4XReplayActor then
        ragdoll:SetCollisionGroup(COLLISION_GROUP_WORLD)
        if IsValid(ply) and (ply:IsPlayer() or ply:IsNPC() or ply:IsNextBot()) and ragdoll:GetClass() == "class C_ClientRagdoll" then
            timer.Simple(15, function() if IsValid(ragdoll) then ragdoll:Remove() end end)
        end
    end
    if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ragdoll) then return end
    -- A delayed old corpse must never borrow the owner's new life's appearance.
    local desired = ply:GetNW2String("GW4X_FactionModel", "")
    if not ply:Alive() and desired ~= "" then
        ragdoll.GW4XCorpseLook = {model = desired, skin = ply:GetNW2Int("GW4X_FactionSkin", 0),
            body = ply:GetNW2String("GW4X_FactionBody", "00000000"),
            fallbackModel = ply:GetNW2String("GW4X_FallbackModel", ""),
            fallbackSkin = ply:GetNW2Int("GW4X_FallbackSkin", 0),
            fallbackBody = ply:GetNW2String("GW4X_FallbackBody", "00000000")}
    end
    FM.UpdateRagdoll(ragdoll)
    timer.Simple(0, function() FM.UpdateRagdoll(ragdoll) end)
end)
local pendingCorpses = setmetatable({}, {__mode = "k"})
hook.Add("EntityNetworkedVarChanged", "GW4X.FactionModels.CorpseMetadata", function(entity, key)
    if not string.StartWith(key, "GW4X_Corpse") or pendingCorpses[entity] then return end
    pendingCorpses[entity] = true
    -- NW2 notifications arrive before the new value is visible to GetNW2.
    timer.Simple(0, function()
        pendingCorpses[entity] = nil
        FM.UpdateRagdoll(entity)
    end)
end)

hook.Add("PrePlayerDraw", "GW4X.FactionModels.ClientFallback", FM.UpdatePlayer)
hook.Add("NetworkEntityCreated", "GW4X.FactionModels.Created", function(entity)
    if not IsValid(entity) or not entity:IsPlayer() then return end
    timer.Simple(0, function() FM.UpdatePlayer(entity) end)
end)
hook.Add("PreDrawPlayerHands", "GW4X.FactionModels.ClientHandsFallback", function(hands, _, ply)
    if not IsValid(ply) then ply = LocalPlayer() end
    if not IsValid(ply) then return end
    local desired = ply:GetNW2String("GW4X_FactionArms", "")
    if desired == "" then return end
    local info = FM.CanUse(desired) and { model = desired, skin = 0, body = "00000000" }
        or FM.HandsForModel(FM.FallbackModel(ply:GetNW2String("GW4X_FallbackModel", "")))
    FM.SetHands(hands, info)
end)
