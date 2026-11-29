local IW4 = IW4

local IsValid = IsValid
local bit_band = bit.band
local ipairs = ipairs

local Weapons = IW4.Weapons

local NET_IMPACT = "IW4_FleshImpact"
local ALIASES = {"bullet_small_flesh", "bullet_large_flesh", "bullet_ap_flesh", "bulletspray_small_flesh"}
local ALIAS_BITS = 2

local Impacts = {}
IW4.Impacts = Impacts

function Impacts.Enabled()
    return IW4.Enabled() and IW4.Setting("iw4_flesh_impacts")
end

local decalRoot = "iw4/impacts/"
local decals = {
    asphalt = {"impact_asphalt01_col", "impact_asphalt02_col"},
    dirt = {"impact_dirt_col"},
    painted = {"impact_metal_painted01_col", "impact_metal_painted02_col", "impact_metal_painted03_col"},
    plaster = {"impact_plaster01_col", "impact_plaster02_col"},
    snow = {"impact_snow_col"},
    mud = {"impact_mud_splash01", "impact_mud_splash02"},
    sand = {"impact_sand_col"},
    blood = {"blood_spatter01_col", "blood_spatter02_col", "blood_spatter03_col"},
    crater_blacktop = {"crater_blacktop"}, crater_dirt = {"crater_dirt"}, crater_snow_grenade = {"crater_snow_grenade"}
}
for name, textures in pairs(decals) do
    local materials = {}
    for i, texture in ipairs(textures) do materials[i] = decalRoot .. texture end
    game.AddDecal("GW4X_" .. name, materials)
end

local function surfaceFamily(hit)
    local name = (util.GetSurfacePropName(hit.SurfaceProps or 0) or ""):lower()
    local texture = (hit.HitTexture or ""):lower()
    if hit.MatType == MAT_SNOW or name:find("snow", 1, true) or texture:find("snow", 1, true) then return "snow" end
    if name:find("mud", 1, true) or texture:find("mud", 1, true) then return "mud" end
    if hit.MatType == MAT_DIRT or name:find("dirt", 1, true) or name:find("grass", 1, true)
        or name:find("soil", 1, true) or texture:find("dirt", 1, true) then return "dirt" end
    if hit.MatType == MAT_SAND or name:find("sand", 1, true) then return "sand" end
    if name:find("asphalt", 1, true) or texture:find("asphalt", 1, true) or texture:find("blacktop", 1, true) then return "asphalt" end
    if name:find("plaster", 1, true) or name:find("drywall", 1, true) or texture:find("plaster", 1, true) then return "plaster" end
    if name:find("paintmetal", 1, true) or name:find("metalpaint", 1, true)
        or hit.MatType == MAT_METAL and (name:find("paint", 1, true) or texture:find("paint", 1, true)) then
        return "painted"
    end
    return "solid"
end

local function applyDecal(name, hit, filter)
    local normal = hit.HitNormal
    util.Decal("GW4X_" .. name, hit.HitPos + normal * 2, hit.HitPos - normal * 2, filter)
end

function Impacts.GrenadeCrater(grenade)
    if not SERVER then return end
    local origin = grenade:GetPos()
    local contact = grenade.GW4XCraterContact
    local hit
    if contact and origin:DistToSqr(contact[1]) < 26^2 then
        local point, normal = contact[1], contact[2]
        hit = util.TraceLine({start = point + normal * 6, endpos = point - normal * 6, filter = grenade, mask = MASK_SOLID})
        if hit.StartSolid or not hit.Hit then
            hit = util.TraceLine({start = point - normal * 6, endpos = point + normal * 6, filter = grenade, mask = MASK_SOLID})
        end
    end
    local surface = hit and hit.Entity
    local modelSurface = IsValid(surface) and not (surface:IsPlayer() or surface:IsNPC() or surface:IsNextBot())
    if not hit or not hit.Hit or hit.StartSolid or not (hit.HitWorld or modelSurface) then
        hit = util.TraceLine({start = origin + Vector(0, 0, 6), endpos = origin - Vector(0, 0, 140), filter = grenade, mask = MASK_SOLID_BRUSHONLY})
    end
    if not hit.Hit or hit.HitSky or hit.StartSolid then return end
    local kind = surfaceFamily(hit)
    local name = kind == "snow" and "crater_snow_grenade"
        or (kind == "dirt" or kind == "sand" or kind == "mud") and "crater_dirt" or "crater_blacktop"
    applyDecal(name, hit, grenade)
end

local soundSurface = {concrete={"concrete",5}, metal={"metal",5}, wood={"wood",5}, glass={"glass",4},
    dirt={"dirt",5}, sand={"dirt",5}, snow={"snow",3}, plaster={"concrete",5}, tile={"concrete",5},
    paintmetal={"painted",5}, metalpainted={"painted",5}}
hook.Add("EntityEmitSound", "GW4X.Impacts.BulletAudio", function(data)
    if not IW4.Enabled() then return end
    local original = (data.OriginalSoundName or data.SoundName):lower()
    local surface = original:match("^(%w+)%.bulletimpact") or original:match("^physics/(%w+)/[^/]*impact_bullet")
    local audio = soundSurface[surface]
    if not audio then return end
    data.SoundName = ("iw4/impacts/%s_%d.wav"):format(audio[1], math.random(audio[2]))
    return true
end)

-- A custom hit owns its decal. Suppress the engine impact for that trace so it
-- cannot paint a second stock mark underneath the surface-specific one.
hook.Add("EntityFireBullets", "GW4X.Impacts.SurfaceDecal", function(_, bullet)
    if not IW4.Enabled() then return end
    local callback = bullet.Callback
    bullet.Callback = function(attacker, hit, damage)
        local result = callback and callback(attacker, hit, damage)
        if not istable(result) then result=nil end
        if not hit.Hit or hit.HitSky or hit.StartSolid or result and result.effects == false then return result end
        local ent = hit.Entity
        if IsValid(ent) and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()) then return result end
        local kind = surfaceFamily(hit)
        if not decals[kind] or kind == "sand" and hit.MatType == MAT_SAND then return result end
        -- Brush decals need a lightmapped surface. Let model impacts use their native material.
        if not hit.HitWorld and (not IsValid(ent) or string.sub(ent:GetModel() or "",1,1) ~= "*") then return result end
        if SERVER then applyDecal(kind, hit) end
        result = result or {}
        result.effects = false
        return result
    end
    return true
end)

if CLIENT then
    local puffs = {}
    for i = 1, 4 do
        local path = decalRoot .. "blood_burst_atlas_" .. i
        if not Material(path):IsError() then puffs[#puffs + 1] = path end
    end

    local function fleshParticles(position, direction)
        if #puffs == 0 then return end
        local emitter = ParticleEmitter(position)
        if not emitter then return end
        for i = 1, 3 do
            local puff = emitter:Add(puffs[math.random(#puffs)], position)
            if not puff then continue end
            puff:SetVelocity(direction * (50 + 13 * i) + VectorRand() * 26)
            puff:SetGravity(Vector(0, 0, -100))
            puff:SetDieTime(.22 + i * .07)
            puff:SetStartAlpha(225 - i * 22)
            puff:SetEndAlpha(0)
            puff:SetStartSize(4 + i)
            puff:SetEndSize(10 + i * 3)
            puff:SetColor(91, 30, 17)
            puff:SetRoll(math.Rand(0, 360))
        end
        emitter:Finish()
    end

    net.Receive(NET_IMPACT, function()
        local victim = net.ReadEntity()
        local position = net.ReadVector()
        local direction = net.ReadNormal()
        local alias = ALIASES[net.ReadUInt(ALIAS_BITS) + 1]
        IW4.PlayAliasAt(alias, position)
        if victim ~= LocalPlayer() then fleshParticles(position, direction) end
    end)
    return
end

util.AddNetworkString(NET_IMPACT)

local BULLET_DAMAGE = bit.bor(DMG_BULLET, DMG_BUCKSHOT)
local ALIAS_INDEX = {}
for index, name in ipairs(ALIASES) do
    ALIAS_INDEX[name] = index - 1
end

local recipients = RecipientFilter()
local pending = {}

local function Send(victim, event, alias, filter)
    net.Start(NET_IMPACT, true)
    net.WriteEntity(victim)
    net.WriteVector(event[1])
    net.WriteNormal(event[2])
    net.WriteUInt(ALIAS_INDEX[alias], ALIAS_BITS)
    net.Send(filter)
end

local function BloodDecal(victim, position, direction)
    local start = position + direction * 2
    local hit = util.TraceLine({start = start, endpos = start + direction * 140, filter = victim, mask = MASK_SOLID_BRUSHONLY})
    if not hit.Hit or hit.StartSolid or hit.HitSky then
        hit = util.TraceLine({start = position, endpos = position - Vector(0, 0, 108), filter = victim, mask = MASK_SOLID_BRUSHONLY})
    end
    if hit.Hit and not hit.StartSolid and not hit.HitSky then applyDecal("blood", hit, victim) end
end

local function DamageWeapon(dmg)
    local inflictor = dmg:GetInflictor()
    if IsValid(inflictor) and inflictor:IsWeapon() then return inflictor end
    local attacker = dmg:GetAttacker()
    if IsValid(attacker) and attacker.GetActiveWeapon ~= nil then return attacker:GetActiveWeapon() end
end

hook.Add("PostEntityTakeDamage", "IW4_FleshImpact", function(victim, dmg, took)
    if not took or not Impacts.Enabled() then return end
    local isPlayer = victim:IsPlayer()
    if not isPlayer and not victim:IsNPC() and not victim:IsNextBot() then return end
    if victim:GetBloodColor() == BLOOD_COLOR_MECH then return end
    if dmg:GetDamage() <= 0 or bit_band(dmg:GetDamageType(), BULLET_DAMAGE) == 0 or dmg:IsExplosionDamage() then return end

    local position = dmg:GetDamagePosition()
    if position:IsZero() then position = victim:WorldSpaceCenter() end
    local direction = dmg:GetDamageForce():GetNormalized()
    if direction:IsZero() then
        local attacker = dmg:GetAttacker()
        direction = IsValid(attacker) and (position - attacker:WorldSpaceCenter()):GetNormalized() or Vector(0, 0, -1)
    end
    local impact, rifleBullet = Weapons.BulletImpact(DamageWeapon(dmg))
    local events = pending[victim]
    if not events then
        events = {}
        pending[victim] = events
    end
    local worldAlias = impact .. "_flesh"
    local event = events[worldAlias]
    if not event then
        event = {}
        events[worldAlias] = event
    end
    event[1], event[2] = position, direction
    events.latest = event
    if isPlayer then
        events.victimAlias = (not rifleBullet or victim:LastHitGroup() == HITGROUP_HEAD)
            and "bullet_small_flesh" or "bullet_large_flesh"
    end
end)

-- One impact sound per victim/material per tick is enough for overlapping pellets.
hook.Add("Tick", "IW4_FleshImpact.Flush", function()
    for victim, events in pairs(pending) do
        pending[victim] = nil
        if not IsValid(victim) then continue end
        BloodDecal(victim, events.latest[1], events.latest[2])
        for _, alias in ipairs(ALIASES) do
            local event = events[alias]
            if not event then continue end
            recipients:RemoveAllPlayers()
            recipients:AddPVS(event[1])
            if events.victimAlias then recipients:RemovePlayer(victim) end
            if recipients:GetCount() > 0 then Send(victim, event, alias, recipients) end
        end
        if events.victimAlias and not victim:IsBot() then Send(victim, events.latest, events.victimAlias, victim) end
    end
end)
