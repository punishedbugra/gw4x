local VO = GW4X.Battlechatter
local enabled = CreateConVar("gw4x_battlechatter_server", "1", { FCVAR_ARCHIVE, FCVAR_REPLICATED }, "Allow GW4X faction soldier battlechatter.")
local message = "GW4X.Battlechatter.Play"
util.AddNetworkString(message)

-- The server owns every trigger and chooses from this finite asset manifest.
-- There is deliberately no client-to-server request to play arbitrary sounds.
local resources={}
for _, bank in pairs(VO.Sounds) do
    for _, clips in pairs(bank) do
        for _, path in ipairs(clips) do
            if not resources[path]then resource.AddFile("sound/" .. path)resources[path]=true end
        end
    end
end

local states = setmetatable({}, { __mode = "k" })
local durations = {}
local function duration(path)
    if not durations[path] then durations[path] = math.Clamp(SoundDuration(path), 0.5, 6) end
    return durations[path]
end

function VO.Play(speaker, eventKey, variant)
    if not enabled:GetBool() or not IsValid(speaker) or not speaker:IsPlayer() or not speaker:Alive() then return false end
    if speaker:GetObserverMode() ~= OBS_MODE_NONE then return false end
    local eventID = VO.EventIndex[eventKey]
    local event = eventID and VO.Events[eventID]
    local faction = speaker:GetNW2String("CoDHUD_Faction", "rangers")
    local factionID = VO.FactionIndex[faction]
    local clips = VO.Sounds[faction] and VO.Sounds[faction][eventKey]
    if not event or not factionID or not clips or #clips == 0 then return false end
    if hook.Run("GW4XShouldPlayBattlechatter", speaker, eventKey) == false then return false end

    local now = CurTime()
    local state = states[speaker]
    if not state then
        state = { events = {}, previous = {}, nextAt = 0, priority = 0, beganAt = -1 }
        states[speaker] = state
    end
    if now < (state.events[eventKey] or 0) then return false end
    if now < state.nextAt and (event.priority <= state.priority or now - state.beganAt < 0.35) then return false end

    local index = variant or math.random(#clips)
    if not clips[index] then return false end
    if not variant and #clips > 1 and index == state.previous[eventKey] then index = index % #clips + 1 end
    state.previous[eventKey] = index
    state.events[eventKey] = now + event.cooldown
    state.priority, state.beganAt = event.priority, now
    state.nextAt = now + duration(clips[index]) + 0.3

    local recipients = RecipientFilter()
    recipients:AddPAS(speaker:GetPos())
    recipients:AddPlayer(speaker)
    net.Start(message)
    net.WriteEntity(speaker)
    net.WriteUInt(factionID, 3)
    net.WriteUInt(eventID, 5)
    net.WriteUInt(index, 5)
    net.Send(recipients)
    return true, duration(clips[index])
end

local function friendly(a, b)
    local relation = CoDHUD and CoDHUD.Factions and CoDHUD.Factions.Relation
    return relation and relation(a, b) == "friendly"
end
-- The nearest living teammate within range (optionally in plain sight).
function VO.NearbyFriendly(ply, range, sight)
    local best, bestDistance = nil, range * range
    for _, other in player.Iterator() do
        if other == ply or not other:Alive() or other:GetObserverMode() ~= OBS_MODE_NONE or not friendly(ply, other) then continue end
        local distance = other:GetPos():DistToSqr(ply:GetPos())
        if distance < bestDistance and (not sight or other:Visible(ply)) then best, bestDistance = other, distance end
    end
    return best
end
function VO.InCombat(ply) return CurTime() - (ply.GW4XChatterCombatAt or -100) < 6 end
-- A teammate answers a callout once the caller has finished speaking.
function VO.Acknowledge(speaker, delay)
    local listener = VO.NearbyFriendly(speaker, 700)
    if not listener then return end
    timer.Simple((delay or 1) + 0.3, function()
        if IsValid(listener) and listener:Alive() then VO.Play(listener, "ack") end
    end)
end

hook.Remove("PostEntityTakeDamage", "GW4X.Battlechatter.Injury")

hook.Add("PlayerDeath", "GW4X.Battlechatter.Kill", function(victim, _, attacker)
    if not IsValid(attacker) or not attacker:IsPlayer() or attacker == victim then return end
    local relation = CoDHUD and CoDHUD.Factions and CoDHUD.Factions.Relation
    if relation and relation(attacker, victim) ~= "enemy" then return end
    if not relation and CoDHUD_ActiveGamemode ~= "dm" and attacker:GetNW2String("CoDHUD_Faction", "rangers") == victim:GetNW2String("CoDHUD_Faction", "rangers") then return end
    VO.Play(attacker, "kill")
end)

hook.Add("PlayerDeath", "GW4X.Battlechatter.ManDown", function(victim)
    local witness = VO.NearbyFriendly(victim, 1000, true)
    if witness then VO.Play(witness, "man_down") end
end)

hook.Add("EntityTakeDamage", "GW4X.Battlechatter.CheckFire", function(target, damage)
    local attacker = damage:GetAttacker()
    if not target:IsPlayer() or not IsValid(attacker) or not attacker:IsPlayer() or attacker == target then return end
    if friendly(target, attacker) then VO.Play(target, "check_fire")
    else target.GW4XChatterCombatAt = CurTime() end
end)

-- Sustained fire in a fight, with a teammate near: "Suppressing fire!"
hook.Add("EntityFireBullets", "GW4X.Battlechatter.Suppressing", function(shooter)
    if not shooter:IsPlayer() or not VO.InCombat(shooter) then return end
    local now = CurTime()
    if now - (shooter.GW4XChatterBurstAt or 0) > 1.2 then shooter.GW4XChatterBurstAt, shooter.GW4XChatterShots = now, 0 end
    shooter.GW4XChatterShots = (shooter.GW4XChatterShots or 0) + 1
    if shooter.GW4XChatterShots == 8 and VO.NearbyFriendly(shooter, 700) then VO.Play(shooter, "suppressing") end
end)

hook.Add("KeyPress", "GW4X.Battlechatter.Reload", function(speaker, key)
    if key ~= IN_RELOAD or not speaker:Alive() then return end
    local weapon = speaker:GetActiveWeapon()
    if not IsValid(weapon) then return end
    local capacity, ammo = weapon:GetMaxClip1(), weapon:GetPrimaryAmmoType()
    if capacity <= 0 or weapon:Clip1() >= capacity or ammo < 0 or speaker:GetAmmoCount(ammo) <= 0 then return end
    -- With a teammate close by, half the reloads ask for cover instead.
    if VO.NearbyFriendly(speaker, 700) and math.random() < .5 and VO.Play(speaker, "cover_me") then return end
    VO.Play(speaker, "reload")
end)

hook.Add("KeyPress", "GW4X.Battlechatter.Move", function(speaker, key)
    if key ~= IN_SPEED or not speaker:Alive() or not VO.InCombat(speaker) or speaker:GetVelocity():Length2DSqr() < 100^2 then return end
    if VO.NearbyFriendly(speaker, 500) then VO.Play(speaker, "move") end
end)

local equipmentEvents = {
    frag = "grenade", semtex = "semtex", throwing_knife = "knife",
    flash = "flash", smoke = "smoke", c4 = "c4",
    claymore = "claymore"
}
hook.Add("GW4XEquipmentUsed", "GW4X.Battlechatter.Equipment", function(speaker, kind)
    local eventKey = equipmentEvents[kind]
    if eventKey then VO.Play(speaker, eventKey) end
end)
hook.Add("GW4XKillstreakUsed","GW4X.Battlechatter.Killstreak",function(speaker,id)
 if id=="sentry_gun"then VO.Play(speaker,"sentry_deploy")end
end)

hook.Add("PlayerSpawn", "GW4X.Battlechatter.Reset", function(speaker) states[speaker] = nil end)
hook.Add("PlayerDisconnected", "GW4X.Battlechatter.Cleanup", function(speaker) states[speaker] = nil end)
