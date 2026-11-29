-- The supplied MW2 equipment models use different sequences and axes from the frag.
local M = {}
GW4X.Loadouts.Mines = M
M.Models = {
 c4 = {view = "models/hoff/weapons/c4/c_c4.mdl", world = "models/hoff/weapons/c4/w_c4.mdl", fov = 75,
  hand = Vector(3.5,7,0), rotation = Angle(90,0,190)},
 claymore = {view = "models/hoff/weapons/claymore/c_claymore.mdl", world = "models/hoff/weapons/claymore/w_claymore.mdl", fov = 70,
  hand = Vector(3.5,8,7), rotation = Angle(180,90,0)}
}
M.C4Sounds = {
 draw = "gw4x/audio/weap_detpack_safety.wav",
 click = "gw4x/audio/weap_detpack_trigger.wav",
 stick = "gw4x/audio/c4_drop_dirt1.wav",
 toss = "gw4x/audio/grenade_toss.wav"
}
M.ClaymorePlantSound = "gw4x/audio/wpfoly_claymore_plant.wav"
M.ClaymorePickupSound = "gw4x/audio/mp_scavenger_pack_pickup.wav"

local markerHeight = 24
local markerClass = "gw4x_equipment_faction_marker"
local function canSeeMarker(viewer, placerID, faction, mode, hideOwner)
 if not IsValid(viewer) then return false end
 if hideOwner and viewer:UserID()==placerID then return false end
 if not mode or mode == "dm" then return viewer:UserID() == placerID end
 return faction ~= "" and viewer:GetNW2String("CoDHUD_Faction", "") == faction
end

local MARKER = {Type = "anim", Base = "base_anim", Spawnable = false, RenderGroup = RENDERGROUP_TRANSLUCENT}
function MARKER:SetupDataTables()
 self:NetworkVar("Int", 0, "PlacerID")
 self:NetworkVar("String", 0, "FactionID")
 self:NetworkVar("Bool", 0, "HideOwner")
end

if CLIENT then
 local markerMaterials = {}
 local markerColor = Color(255,255,255,145)
 local markerOffset = Vector(0,0,markerHeight)
 local insertionOffset = Vector(0,0,17)
 local beamMaterial = Material("cable/redlaser")
 local beamColor, beamFade = Color(255,65,50,180), Color(0,0,0,0)
 local handBone = "ValveBiped.Bip01_R_Hand"

 function MARKER:Initialize()
  self:SetRenderBounds(Vector(-40,-40,-40), Vector(40,40,40))
 end

 function MARKER:DrawTranslucent()
  local viewer, faction = LocalPlayer(), self:GetFactionID()
  if not canSeeMarker(viewer, self:GetPlacerID(), faction, CoDHUD_ActiveGamemodeCL,self:GetHideOwner()) or not viewer:Alive() then return end
  if GW4X.Killcam and GW4X.Killcam.IsActive() then return end
  local parent = self:GetParent()
  if not IsValid(parent) then return end
  local factions = CoDHUD and CoDHUD.Factions and CoDHUD.Factions.mw2
  local data = factions and factions[faction]
  if not data then return end
  local mat = markerMaterials[faction]
  if not mat then
   mat = Material(data.spawnIcon, "smooth")
   markerMaterials[faction] = mat
  end
  if mat:IsError() then return end
  render.SetMaterial(mat)
  local insertion = parent.GetEquipmentKind and parent:GetEquipmentKind() == "tactical_insertion"
  local size = insertion and 18 or 15
  local offset = insertion and insertionOffset or markerOffset
  render.DrawSprite(self:GetPos() + offset, size, size, markerColor)
 end

 -- Laser beam that fades out toward its end (Claymore and sentry gun).
 function M.DrawLaser(start, finish, width)
  render.SetMaterial(beamMaterial)
  render.StartBeam(2)
  render.AddBeam(start, width, 0, beamColor)
  render.AddBeam(finish, width, 1, beamFade)
  render.EndBeam()
 end

 function M.DrawClaymoreBeams(ent)
  local forward, side = -ent:GetRight(), ent:GetForward()
  local center = ent:GetPos() + ent:GetUp() * 10 + forward
  for sign = -1, 1, 2 do
   local start = center + side * (2.4 * sign)
   M.DrawLaser(start, start + forward * 50 + side * (20 * sign), 1.5)
  end
 end

 function M.DrawWorldModel(weapon)
  local model = M.Models[weapon.EquipmentID]
  local owner = weapon:GetOwner()
  local bone = IsValid(owner) and owner:LookupBone(handBone)
  local matrix = bone and owner:GetBoneMatrix(bone)
  if not matrix then weapon:DrawModel() return end
  local angle = matrix:GetAngles()
  local offset = model.hand
  local pos = matrix:GetTranslation() + angle:Forward()*offset.x + angle:Right()*offset.y + angle:Up()*offset.z
  local rotation = model.rotation
  angle:RotateAroundAxis(angle:Right(), rotation.p)
  angle:RotateAroundAxis(angle:Forward(), rotation.r)
  angle:RotateAroundAxis(angle:Up(), rotation.y)
  weapon:SetRenderOrigin(pos)
  weapon:SetRenderAngles(angle)
  weapon:DrawModel()
  weapon:SetRenderOrigin()
  weapon:SetRenderAngles()
 end
end
scripted_ents.Register(MARKER, markerClass)
if CLIENT then return end

for _, model in pairs(M.Models) do
 for _, path in ipairs({model.view, model.world}) do
  local stem = string.StripExtension(path)
  for _, extension in ipairs({".mdl", ".vvd", ".dx90.vtx"}) do resource.AddSingleFile(stem .. extension) end
 end
 resource.AddSingleFile(string.StripExtension(model.world) .. ".phy")
end
for kind, textures in pairs({
 c4 = {"~-gweapon_c4_col", "~-gweapon_claymore_detonator_col"},
 claymore = {"~-gweapon_claymore_col", "weapon_claymore_col"}
}) do
 for _, name in ipairs(textures) do resource.AddFile("materials/models/hoff/weapons/" .. kind .. "/" .. name .. ".vmt") end
end
resource.AddSingleFile("materials/models/hoff/weapons/claymore/weapon_claymore_nml.vtf")
for _, faction in ipairs({"rangers", "taskforce141", "seals", "ussr", "arab", "militia"}) do
 resource.AddSingleFile("materials/mw2/factions/faction_128_" .. faction .. ".png")
end

local markers = {}
local function updateMarker(marker, viewer)
 marker:SetPreventTransmit(viewer, not canSeeMarker(viewer, marker:GetPlacerID(), marker:GetFactionID(), CoDHUD_ActiveGamemode,marker:GetHideOwner()))
end
local function refreshViewer(viewer)
 if not IsValid(viewer) then return end
 for marker in pairs(markers) do updateMarker(marker, viewer) end
end
local function refreshMode()
 timer.Simple(0, function()
  for _, viewer in ipairs(player.GetAll()) do refreshViewer(viewer) end
 end)
end
hook.Add("GW4XFactionChanged", "GW4X.Equipment.Markers", refreshViewer)
hook.Add("PlayerInitialSpawn", "GW4X.Equipment.Markers", refreshViewer)
hook.Add("PlayerSpawn", "GW4X.Equipment.Markers", refreshViewer)
hook.Add("GW4XRoundStarted", "GW4X.Equipment.Markers", refreshMode)
hook.Add("GW4XRoundEnded", "GW4X.Equipment.Markers", refreshMode)

function M.Mark(ent, owner, faction, height)
 owner=owner or ent.GW4XThrower
 faction=faction or ent.GW4XMineFaction
 if not IsValid(owner) or not faction or faction == "" then return end
 local marker = ents.Create(markerClass)
 if not IsValid(marker) then return end
 marker:SetModel(ent:GetModel())
 marker:SetPos(ent:GetPos())
 marker:SetPlacerID(owner:UserID())
 marker:SetFactionID(faction)
 marker:SetHideOwner(isfunction(ent.GetEquipmentKind) and ent:GetEquipmentKind()=="c4")
 marker:Spawn()
 marker:SetMoveType(MOVETYPE_NONE)
 marker:SetParent(ent)
 marker:SetLocalPos(height and Vector(0,0,height-markerHeight) or vector_origin)
 for _, viewer in ipairs(player.GetAll()) do updateMarker(marker, viewer) end
 markers[marker] = true
 marker:CallOnRemove("GW4X.Equipment.Markers", function(removed) markers[removed] = nil end)
 return marker
end

function M.IsOwnedC4(ent, ply)
 return IsValid(ent) and ent.GW4XThrower == ply and not ent.GW4XExploded and ent:GetEquipmentKind() == "c4"
end

function M.HasPlacedC4(ply)
 for _, ent in ipairs(ply.GW4XPlacedEquipment or {}) do
  if M.IsOwnedC4(ent, ply) and ent.GW4XStuck then return true end
 end
 return false
end

local function isCharacter(ent)
 return IsValid(ent) and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot())
end
local function canAttachTo(ent, projectileClass)
 return IsValid(ent) and not ent:IsWorld() and not isCharacter(ent) and ent:GetClass() ~= projectileClass
end

local function claymorePosition(ply, yaw, projectileClass)
 local start = ply:GetPos() + Vector(0,0,26)
 local ahead = util.TraceHull({start = start, endpos = start + yaw:Forward()*30,
  mins = Vector(-7,-7,0), maxs = Vector(7,7,12), filter = ply, mask = MASK_SOLID})
 if ahead.StartSolid or start:DistToSqr(ahead.HitPos) < 12^2 then return end
 local floor = util.TraceLine({start = ahead.HitPos, endpos = ahead.HitPos - Vector(0,0,80), filter = ply, mask = MASK_SOLID})
 if not floor.Hit or floor.HitSky or floor.StartSolid or floor.HitNormal.z < .85 then return end
 if not floor.HitWorld and not canAttachTo(floor.Entity, projectileClass) then return end
 local base = floor.HitPos + Vector(0,0,1)
 local space = util.TraceHull({start = base, endpos = base, mins = Vector(-7,-7,0), maxs = Vector(7,7,15),
  filter = ply, mask = MASK_SOLID})
 if space.StartSolid or space.Hit then return end
 return base + Vector(0,0,2.2), floor.Entity
end

function M.Place(ply, kind, projectileClass)
 local aim, yaw = ply:GetAimVector(), Angle(0, ply:EyeAngles().y, 0)
 local origin, support
 if kind == "claymore" then
  origin, support = claymorePosition(ply, yaw, projectileClass)
  yaw.y = yaw.y - 90 -- The supplied model and its beams face negative local right.
 else
  local start = ply:GetShootPos()
  local trace = util.TraceHull({start = start, endpos = start + aim*15 - ply:GetRight()*8 - Vector(0,0,2),
   mins = Vector(-5,-5,-3), maxs = Vector(5,5,3), filter = ply, mask = MASK_SOLID})
  if not trace.StartSolid and not trace.HitSky then origin = trace.HitPos end
 end
 if not origin then return end
 local ent = ents.Create(projectileClass)
 if not IsValid(ent) then return end
 ent:SetEquipmentKind(kind)
 ent.GW4XThrower = ply
 ent.GW4XMineFaction = ply:GetNW2String("CoDHUD_Faction", "")
 ent:SetOwner(ply)
 ent:SetPos(origin)
 ent:SetAngles(yaw)
 ent:Spawn()
 local phys = ent:GetPhysicsObject()
 if not IsValid(phys) then ent:Remove() return end
 if kind == "claymore" then
  phys:EnableMotion(false)
  ent:SetMoveType(MOVETYPE_NONE)
  if canAttachTo(support, projectileClass) then ent:SetParent(support) end
  ent:EmitSound(M.ClaymorePlantSound, 65)
  M.Mark(ent)
 else
  phys:SetVelocity(ply:GetVelocity())
  phys:ApplyForceCenter(aim * 1500)
  phys:AddAngleVelocity(Vector(0,-1000,-500))
 end
 local placed = ply.GW4XPlacedEquipment or {}
 for index = #placed, 1, -1 do
  if not IsValid(placed[index]) then table.remove(placed,index) end
 end
 placed[#placed+1] = ent
 ply.GW4XPlacedEquipment = placed
 return ent
end

function M.StickC4(ent, data, projectileClass)
 local target = data.HitEntity
 if target == ent.GW4XThrower or isCharacter(target) or IsValid(target) and target:GetClass() == projectileClass then return end
 local normal, hit = -data.HitNormal, data.HitPos
 ent.GW4XStuck = true
 timer.Simple(0, function()
  if not IsValid(ent) or ent.GW4XExploded then return end
  local phys = ent:GetPhysicsObject()
  if IsValid(phys) then phys:EnableMotion(false) end
  ent:SetMoveType(MOVETYPE_NONE)
  ent:SetCollisionGroup(COLLISION_GROUP_WEAPON)
  local angle = normal:Angle()
  angle.p = angle.p + 90
  ent:SetAngles(angle)
  ent:SetPos(hit + normal * 3)
  if canAttachTo(target, projectileClass) then ent:SetParent(target) end
  ent:SetOwner(NULL)
  ent:SetNW2Bool("GW4X_Stuck", true)
  ent:EmitSound(M.C4Sounds.stick, 65)
  M.Mark(ent)
 end)
end

local function unobstructed(ent, target, from, to)
 local trace = util.TraceLine({start = from, endpos = to, filter = ent, mask = MASK_SHOT})
 return not trace.Hit or trace.Entity == target
end
function M.ClaymoreTriggered(ent)
 local origin = ent:GetPos() + Vector(0,0,8)
 local forward = -ent:GetRight()
 for _, target in ipairs(ents.FindInSphere(origin, 90)) do
  if target ~= ent.GW4XThrower and isCharacter(target) and target:Health() > 0
   and (not target:IsPlayer() or target:Alive()) then
   local friendly = CoDHUD_ActiveGamemode ~= "dm" and ent.GW4XMineFaction ~= ""
    and target:IsPlayer() and target:GetNW2String("CoDHUD_Faction", "") == ent.GW4XMineFaction
   local point = target:NearestPoint(origin)
   local delta = point - origin
   if not friendly and forward:Dot(delta:GetNormalized()) > .55 and unobstructed(ent, target, origin, point) then return target end
  end
 end
 return false
end

function M.ClaymoreDamage(ent, attacker)
 local origin = ent:GetPos() + Vector(0,0,8)
 local forward = -ent:GetRight()
 for _, target in ipairs(ents.FindInSphere(origin, 255)) do
  if target ~= ent and IsValid(target) and not target:IsWorld() then
   local point = target:WorldSpaceCenter()
   local delta = point - origin
   if delta:LengthSqr() <= 255^2 and forward:Dot(delta) > 0 and unobstructed(ent, target, origin, point) then
    local fraction = math.Clamp((delta:Length() - 170) / 85, 0, 1)
    local damage = DamageInfo()
    damage:SetAttacker(attacker)
    damage:SetInflictor(ent)
    damage:SetDamageType(DMG_BLAST)
    damage:SetDamagePosition(origin)
    damage:SetDamage(Lerp(fraction, 100, 25))
    damage:SetDamageForce(delta:GetNormalized() * 500)
    target:TakeDamageInfo(damage)
   end
  end
 end
end
