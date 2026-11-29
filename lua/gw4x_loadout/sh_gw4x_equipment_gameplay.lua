-- Functional equipment for GW4X. Keeps each slot's count independent of generic grenade ammo.
if SERVER then AddCSLuaFile() end
local LOADOUTS = GW4X.Loadouts
local MINES = LOADOUTS.Mines
local PROJECTILE = "gw4x_equipment_projectile"
LOADOUTS.InsertionUseRange = 80
local smokePuffs, smokeClouds = {}, {}
if CLIENT then
 for i = 1, 4 do
  local path = "gw4x_loadout/particles/smoke_puff_" .. i
  if not Material(path):IsError() then smokePuffs[#smokePuffs+1] = path end
  smokeClouds[i] = "gw4x_loadout/particles/dark_smoke_atlas_" .. i
 end
end
local grenadeModels = "models/weapons/grenades/gw4x/"
local models = {
 semtex = "models/weapons/grenades/semtex/w_gw4x_semtex.mdl",
 smoke = grenadeModels .. "w_smoke.mdl",
 stun = grenadeModels .. "w_m84.mdl",
 flash = grenadeModels .. "w_m84.mdl",
 frag = "models/weapons/throwback/item/cod4_m67_frag.mdl",
 throwing_knife = "models/weapons/attachments/tactical/w_iw4_knife.mdl",
 tactical_insertion = "models/weapons/equipment/tac_insert/w_gw4x_flare.mdl",
 care_marker = "models/weapons/grenades/smoke/w_gw4x_airdrop_marker.mdl"
}
local m84 = {
 model = "models/weapons/grenades/m84/viewmodel_m84_lod0.mdl",
 draw = "pullpin", idle = "idle", drawTime = .87, pin = true
}
local equipmentAnimations = {
 flash = m84, stun = m84,
 semtex = {
  model = "models/weapons/grenades/semtex/viewmodel_semtex_grenade_lod0.mdl",
  draw = "pullpin", idle = "idle", drawTime = 26/30, pin = true
 },
 throwing_knife = {
  model = "models/weapons/equipment/throwing_knife/viewmodel_knife_lod0.mdl",
  draw = "hold", drawTime = .1, releaseAt = .1
 },
 tactical_insertion = {
  model = "models/weapons/equipment/tac_insert/viewmodel_flare_lod0.mdl",
  draw = "ignite", drawTime = 2.2, releaseAt = .22
 }
}
local function modelFor(kind)
 local mine = MINES.Models[kind]
 local path = mine and mine.world or models[kind]
 return path and util.IsValidModel(path) and path or "models/weapons/w_grenade.mdl"
end
local function ownerOf(ent)
 return IsValid(ent.GW4XThrower) and ent.GW4XThrower or ent
end
local function isCharacter(ent)
 return IsValid(ent) and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot())
end
local function crater(ent)
 if IW4 and IW4.Impacts then IW4.Impacts.GrenadeCrater(ent) end
end

local function leaveSpentGrenade(ent, model)
 if not util.IsValidModel(model) then
  if ent:GetSmokeUntil() <= CurTime() then ent:Remove() end
  return
 end
 ent:SetEquipmentKind("spent")
 ent.GW4XSpent = true
 ent:PhysicsDestroy()
 ent:SetModel(model)
 ent:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
 if ent:PhysicsInit(SOLID_VPHYSICS) then
  ent:SetMoveType(MOVETYPE_VPHYSICS)
  -- A spent canister stays where it went off: set straight down on the ground and frozen, so no
  -- leftover momentum or slope rolls it away.
  local mins = ent:WorldSpaceAABB()
  local origin = ent:GetPos()
  local floor = util.TraceLine({start = origin, endpos = origin - Vector(0, 0, 4096), filter = ent, mask = MASK_SOLID})
  if floor.Hit then ent:SetPos(origin + Vector(0, 0, floor.HitPos.z - mins.z)) end
  local phys = ent:GetPhysicsObject()
  if IsValid(phys) then phys:EnableMotion(false) end
 end
 SafeRemoveEntityDelayed(ent, 30)
end

local function explode(ent)
 if not IsValid(ent) or ent.GW4XExploded then return end
 ent.GW4XExploded = true
 local pos = ent:GetPos()
 local kind = ent:GetEquipmentKind()
 crater(ent)
 if kind == "claymore" then
  if IW4 and IW4.Explosions then IW4.Explosions.Explode(pos, "c4") end
  MINES.ClaymoreDamage(ent, ownerOf(ent))
 else util.BlastDamage(ent, ownerOf(ent), pos, 300, 180) end
 local clip = kind == "c4" and "gw4x/audio/explo_detpack_main1.wav"
  or ("gw4x/equipment/grenade_explod_a%d.wav"):format(math.random(10,16))
 sound.Play(clip, pos, 93)
 local effect = EffectData()
 effect:SetOrigin(pos)
 effect:SetFlags(4) -- The equipment supplies its own explosion sound.
 util.Effect("Explosion", effect, true, true)
 util.Effect("gw4x_equipment_explosion_smoke",effect,true,true)
 ent:Remove()
end

local ENT = { Type = "anim", Base = "base_anim", PrintName = "Equipment", Spawnable = false, RenderGroup = RENDERGROUP_BOTH }
function ENT:SetupDataTables()
 self:NetworkVar("String", 0, "EquipmentKind")
 self:NetworkVar("Float", 0, "SmokeUntil")
 self:NetworkVar("Float", 1, "FuseAt")
 self:NetworkVar("Entity", 0, "EquipmentOwner")
end
function ENT:Initialize()
 if CLIENT then return end
 local kind = self:GetEquipmentKind()
 self:SetModel(modelFor(kind))
 if kind == "tactical_insertion" then
  self:SetMoveType(MOVETYPE_NONE)
  self:SetSolid(SOLID_NONE)
 else
  self:PhysicsInit(SOLID_VPHYSICS)
  self:SetMoveType(MOVETYPE_VPHYSICS)
  self:SetSolid(SOLID_VPHYSICS)
  self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)
  if kind == "care_marker" then self:SetCustomCollisionCheck(true) end
  local phys = self:GetPhysicsObject()
  if IsValid(phys) then phys:Wake() end
 end
 self:SetUseType(SIMPLE_USE)
 self:SetHealth(20)
 self.GW4XArmAt = CurTime() + 1
 if kind=="tactical_insertion" then
  local function burn()
   if not IsValid(self) then return end
   self.GW4XFlareLoop=CreateSound(self,"gw4x/equipment/emt_flare_tacinsert_burn.wav")
   if self.GW4XFlareLoop then self.GW4XFlareLoop:SetSoundLevel(60);self.GW4XFlareLoop:PlayEx(.2,100) end
  end
  if self.GW4XIgnited then
   burn()
  else
   self:EmitSound("gw4x/equipment/scn_mp_tacinsert_flare_lift.wav",65)
   timer.Simple(.4,function()
    if not IsValid(self) then return end
    self:EmitSound("gw4x/equipment/scn_mp_tacinsert_flare_ignite.wav",65)
    burn()
   end)
  end
 end
 if kind=="throwing_knife" or kind=="semtex" then self.GW4XLastPos=self:GetPos() end
 if kind == "frag" then
  if self:GetFuseAt() <= 0 then self:SetFuseAt(CurTime() + 5) end
 elseif kind == "semtex" then
  self.GW4XNextBeep=CurTime()
 elseif kind == "flash" or kind == "stun" then
  timer.Simple(1.5, function() if IsValid(self) then self:Disorient() end end)
 elseif kind == "smoke" then
  self.SmokeExpireAt=CurTime()+45
 elseif kind == "care_marker" then
  self.GW4XMarkerExpires=CurTime()+15
 else
  timer.Simple(120, function() if IsValid(self) then self:Remove() end end)
 end
end
function ENT:Disorient()
 local kind, origin = self:GetEquipmentKind(), self:GetPos()
 local thrower, affectedOther = ownerOf(self), nil
 crater(self)
 local burst=EffectData();burst:SetOrigin(origin);util.Effect("gw4x_equipment_flash",burst,true,true)
 self:EmitSound(("gw4x/equipment/weap_expl_flash_bang%d.wav"):format(math.random(3)), 85, 100)
 local factions=CoDHUD and CoDHUD.Factions
 local start=origin+Vector(0,0,4)
 local now=CurTime()
 for _, target in player.Iterator() do
  if not target:Alive() then continue end
  if target~=thrower and thrower~=self and factions and factions.Relation(thrower,target)=="friendly" then continue end
  local eye=target:EyePos()
  local distance=eye:DistToSqr(origin)
  if distance < 650^2 then
   local trace=util.TraceLine({start=start,endpos=eye,filter={self,target},mask=MASK_SOLID})
   if not trace.Hit or trace.Entity == target then
    local strength = math.Clamp(1 - math.sqrt(distance) / 650, 0.15, 1)
    if kind == "flash" then
     local facing = target:GetAimVector():Dot((origin - eye):GetNormalized())
     local duration = math.max(.65, (facing > 0 and 4 or 1.8) * strength)
     target:SetNW2Float("GW4X_FlashUntil", now + duration + .35)
     target:SetNW2Float("GW4X_FlashDuration", duration)
     target:ScreenFade(SCREENFADE.IN, Color(255,255,255,255), .55, math.max(.1, duration-.2))

    else
     target:SetNW2Float("GW4X_StunnedUntil", math.max(target:GetNW2Float("GW4X_StunnedUntil", 0), now + 4 * strength))
     target:SetNW2Float("GW4X_StunFlashUntil", now + .7)
     target:ScreenFade(SCREENFADE.IN, Color(255,255,255,100), 0.7, 0)
     target:ViewPunch(Angle(-8, 4, 0))
    end
    if target ~= thrower then affectedOther = target end
   end
  end
 end
 if affectedOther and CoDHUD and CoDHUD.SendHitFeedback then CoDHUD.SendHitFeedback(thrower, affectedOther, false) end
 leaveSpentGrenade(self, grenadeModels .. "w_m84_burnt.mdl")
end
local bouncingGrenade = {frag = true, flash = true, stun = true, smoke = true, semtex = true}
local function playGrenadeBounce(ent, data)
 if IsValid(ent.GW4XHeldBy) then return end
 local speedSqr = data.OurOldVelocity and data.OurOldVelocity:LengthSqr() or (data.Speed or 0)^2
 if speedSqr < 70^2 then return end
 local now = CurTime()
 if now < (ent.GW4XNextBounce or 0) then return end
 local footsteps = IW4 and IW4.Footsteps
 if not footsteps or not IW4.PlayAliasAt then return end
 ent.GW4XNextBounce = now + .12
 local surfaceName = footsteps.CollisionSurfaceName(data.TheirSurfaceProps, data.HitPos)
 local alias = "grenade_bounce_" .. surfaceName
 if not IW4.SOUND_ALIASES[alias] then alias = "grenade_bounce_default" end
 IW4.PlayAliasAt(alias, data.HitPos, ent)
end

-- MW2 phy_knife impacts by surface (file family, count); other surfaces keep the IW4 bounce alias.
local knifeImpacts = {flesh={"flesh",1}, metal={"metal",7}, paintedmetal={"paintedmetal",7}, wood={"wood",4}, bark={"wood",4},
 dirt={"dirt",3}, mud={"dirt",3}, grass={"dirt",3}, sand={"dirt",3}, gravel={"dirt",3}, snow={"dirt",3}, foliage={"dirt",3}}
local function playKnifeImpact(ent, data, flesh)
 local footsteps = IW4 and IW4.Footsteps
 local surfaceName = flesh and "flesh" or footsteps and footsteps.CollisionSurfaceName(data.TheirSurfaceProps, data.HitPos)
 local impact = knifeImpacts[surfaceName]
 if impact then
  sound.Play(("gw4x/equipment/phy_knife_%s%d.wav"):format(impact[1], math.random(impact[2])), data.HitPos, 70)
  return
 end
 if not footsteps or not IW4.PlayAliasAt then return end
 local alias = "knife_bounce_" .. surfaceName
 if not IW4.SOUND_ALIASES[alias] then alias = "knife_bounce_default" end
 IW4.PlayAliasAt(alias, data.HitPos, ent)
end

function ENT:PhysicsCollide(data, phys)
 if CLIENT or self.GW4XStuck then return end
 local kind = self:GetEquipmentKind()
 if data.HitNormal and (kind=="c4" or kind=="claymore" or kind=="semtex" or kind=="frag"
  or kind=="flash" or kind=="stun" or kind=="smoke") then
  self.GW4XCraterContact={data.HitPos, data.HitNormal}
 end
 if kind=="care_marker" then
  if not self.GW4XMarkerPoint and data.OurOldVelocity.z<0 and math.abs(data.HitNormal.z)>.55 then
   self.GW4XMarkerImpact=true
  end
  if not self.GW4XMarkerPoint then playGrenadeBounce(self,data) end
  return
 end
 if kind == "c4" then MINES.StickC4(self, data, PROJECTILE) return end
 local target=data.HitEntity
 if kind=="throwing_knife" and self.GW4XKnifeHit and IsValid(target) and (target:IsPlayer() or target:IsNPC()) then return end
 if kind=="semtex" and target==ownerOf(self) then return end
 if bouncingGrenade[kind] then playGrenadeBounce(self, data) end
 if kind == "throwing_knife" then
  if IsValid(target) and (target:IsPlayer() or target:IsNPC()) and not self.GW4XKnifeHit then
   self.GW4XKnifeHit=true
   self.GW4XKnifeVictim=target
   playKnifeImpact(self, data, true)
   local damage = DamageInfo()
   damage:SetDamage(math.max(200,(target:Health()+(target:IsPlayer() and target:Armor() or 0))*4))
   damage:SetDamageType(DMG_SLASH)
   damage:SetAttacker(ownerOf(self))
   damage:SetInflictor(self)
   damage:SetDamagePosition(data.HitPos)
   target:TakeDamageInfo(damage)
   return
  end
 end
 if kind == "semtex" or kind == "throwing_knife" then
  local hitPos, hitNormal = data.HitPos, data.HitNormal
  if kind == "throwing_knife" and hitNormal and data.OurOldVelocity then
   local approach = data.OurOldVelocity - (data.TheirOldVelocity or vector_origin)
   if hitNormal:Dot(approach) > 0 then hitNormal = -hitNormal end
  end
  self.GW4XStuck = true
  self:SetNW2Bool("GW4X_Stuck",true)
  if kind == "throwing_knife" then playKnifeImpact(self, data, false) end
  -- Physics callbacks must defer changes to the physics object.
  timer.Simple(0, function()
   if not IsValid(self) then return end
   local current = self:GetPhysicsObject()
   if IsValid(current) then current:EnableMotion(false) end
   self:SetPos(hitPos)
   if kind=="semtex" then
    if IsValid(self.GW4XTrail) then self.GW4XTrail:Remove() end
    self:StopSound("gw4x/equipment/semtex_first_beep.wav")
    local duration=math.max(2,SoundDuration("gw4x/equipment/weap_semtex_beep_2sec.wav"))
    self:SetFuseAt(CurTime()+duration)
    self:EmitSound("gw4x/equipment/weap_semtex_beep_2sec.wav",75,100,.8)
    timer.Simple(duration,function()explode(self)end)
   end
   if kind=="throwing_knife" then
    local normal = hitNormal and hitNormal:LengthSqr() > .001 and hitNormal:GetNormalized() or self:GetForward()
    local up = self:GetUp()
    up = up - normal * up:Dot(normal)
    self:SetAngles(up:LengthSqr() > 0.001 and normal:AngleEx(up:GetNormalized()) or normal:Angle())
    local minimum = self:GetModelBounds()
    self:SetPos(hitPos + normal * math.max(0, -minimum.x - 2))
   end
   if kind=="semtex" and isCharacter(target) then
    -- Track the carrier without parenting so removing it cannot remove the live grenade.
    self.GW4XCarrier=target
    self.GW4XCarrierPos=target:WorldToLocal(self:GetPos())
    self.GW4XCarrierAngles=target:WorldToLocalAngles(self:GetAngles())
    self:SetMoveType(MOVETYPE_NONE)
    self:SetSolid(SOLID_NONE)
    hook.Run("GW4XSemtexStuck", ownerOf(self), target)
   elseif IsValid(target) and not target:IsWorld() and not (kind=="throwing_knife" and target:IsPlayer()) then
    self:SetParent(target)
   end
  end)
 end
end
function LOADOUTS.InsertionOwnerForUse(ply, ent)
 if not IsValid(ent) or ent:GetClass()~=PROJECTILE or ent:GetEquipmentKind()~="tactical_insertion"
  or ent.GW4XResolved or ply:GetPos():DistToSqr(ent:GetPos())>LOADOUTS.InsertionUseRange^2 then return end
 local owner=SERVER and ent.GW4XThrower or ent:GetEquipmentOwner()
 if not IsValid(owner) or (owner~=ply and CoDHUD.Factions.Relation(ply,owner)~="enemy") then return end
 local trace=util.TraceLine({start=ply:GetShootPos(),endpos=ent:WorldSpaceCenter(),filter=ply,mask=MASK_SHOT})
 if not trace.Hit or trace.Entity==ent then return owner end
end

function ENT:Use(ply)
 if CLIENT or not IsValid(ply) or not ply:IsPlayer() then return end
 if not ply:Alive() or ply:GetPos():DistToSqr(self:GetPos())>80^2 then return end
 if self:GetEquipmentKind() == "throwing_knife" and self.GW4XStuck then
  if ply:GetNW2String("GW4X_Loadout_equipment", "") == "throwing_knife"
   and LOADOUTS.GetEquipmentCount(ply, "equipment") < 1 then
   LOADOUTS.SetEquipmentCount(ply, "equipment", 1)
   local weapon = ply:GetWeapon("gw4x_equipment_throwing_knife")
   if IsValid(weapon) then weapon:SetClip1(1) end
   ply:EmitSound("gw4x/equipment/pu_throwing_knife1.wav", 60)
   self:Remove()
  end
 elseif self:GetEquipmentKind() == "claymore" then
  if self.GW4XThrower ~= ply or self.GW4XExploded or ply.GW4XEquipmentSession
   or ply:GetNW2String("GW4X_Loadout_equipment", "") ~= "claymore"
   or LOADOUTS.GetEquipmentCount(ply, "equipment") > 0 then return end
  LOADOUTS.SetEquipmentCount(ply, "equipment", 1)
  ply:EmitSound(MINES.ClaymorePickupSound, 60)
  self:Remove()
 elseif self:GetEquipmentKind() == "tactical_insertion" then
  if self.GW4XResolved or ply.GW4XEquipmentSession then return end
  local owner=LOADOUTS.InsertionOwnerForUse(ply,self)
  if not IsValid(owner) then return end
  self.GW4XResolved=true
  if owner==ply then
   if ply:GetNW2String("GW4X_Loadout_equipment","")=="tactical_insertion" then
    LOADOUTS.SetEquipmentCount(ply,"equipment",1)
   end
   ply:EmitSound(MINES.ClaymorePickupSound,60)
  elseif CoDHUD.AwardCombatMedal then
   CoDHUD.AwardCombatMedal(ply,"denied")
  end
  if owner~=ply and LOADOUTS.EquipmentDestroyed then LOADOUTS.EquipmentDestroyed(ply,self) end
  if IsValid(owner) and owner.GW4XTacticalInsertion==self then owner.GW4XTacticalInsertion=nil end
  self:Remove()
 end
end
function ENT:OnTakeDamage(damage)
 if CLIENT then return end
 local kind=self:GetEquipmentKind()
 if kind=="frag" or kind=="tactical_insertion" or kind=="care_marker" or self.GW4XSpent then return end
 self:SetHealth(self:Health() - damage:GetDamage())
 if self:Health() <= 0 then
  if kind=="c4" or kind=="claymore" or kind=="semtex" then
   if LOADOUTS.EquipmentDestroyed then LOADOUTS.EquipmentDestroyed(damage:GetAttacker(),self) end
   explode(self)
  else self:Remove() end
 end
end
local function renderSmoke(ent)
 local now=CurTime()
 if now >= ent:GetSmokeUntil() then
  if ent.SmokeEmitter then ent.SmokeEmitter:Finish();ent.SmokeEmitter=nil end
  return
 end
 if (ent.NextSmoke or 0) > now then return end
 local marker=ent:GetEquipmentKind()=="care_marker"
 local position=ent:GetPos()
 local emitter=ent.SmokeEmitter or ParticleEmitter(position)
 if not emitter then return end
 ent.SmokeEmitter=emitter
 ent.NextSmoke=now+(marker and .09 or .045)
 local textures=marker and smokePuffs or smokeClouds
 for i=1,marker and 2 or 3 do
  local origin=position+VectorRand()*(marker and 3 or 7)+Vector(0,0,5)
  local material=#textures>0 and textures[math.random(#textures)] or "particle/particle_smokegrenade"
  local puff=emitter:Add(material,origin)
  if not puff then continue end
  if marker then
   puff:SetVelocity(VectorRand()*7+Vector(0,0,86))
  else
   local angle=now*3+i*2.094
   local radial=Vector(math.cos(angle),math.sin(angle),0)
   local tangent=Vector(-radial.y,radial.x,0)
   puff:SetVelocity(radial*math.Rand(19,39)+tangent*24+Vector(0,0,19+i*8))
   puff:SetAirResistance(18)
   puff:SetRollDelta(math.Rand(-.7,.7))
  end
  puff:SetDieTime(marker and 2.1 or math.Rand(3.2,4.7))
  puff:SetStartAlpha(marker and 165 or 177);puff:SetEndAlpha(0)
  puff:SetStartSize(marker and 8 or 10);puff:SetEndSize(marker and 19 or math.Rand(118,184))
  if marker then puff:SetColor(212,31,28) else puff:SetColor(119,117,114) end
  puff:SetRoll(math.Rand(0,360))
 end
end

local function settledSmokeFloor(ent,now,marker)
 local contact=marker and ent.GW4XMarkerImpact or ent.GW4XCraterContact
 if not contact or IsValid(ent.GW4XHeldBy) or ent:GetSmokeUntil()>0 then return end
 local phys=ent:GetPhysicsObject()
 if not IsValid(phys) or phys:GetVelocity():LengthSqr()>18^2 then ent.SmokeRestAt=nil;return end
 local origin=ent:GetPos()
 local floor=util.TraceLine({start=origin+Vector(0,0,3),endpos=origin-Vector(0,0,10),filter=ent,
  mask=marker and MASK_SOLID_BRUSHONLY or MASK_SOLID})
 if not floor.Hit or floor.HitSky or floor.HitNormal.z<(marker and .55 or .35) then
  ent.SmokeRestAt=nil
  return
 end
 ent.SmokeRestAt=ent.SmokeRestAt or now
 if now-ent.SmokeRestAt>=.25 then return floor end
end

local function settleSmoke(ent,now)
 if not settledSmokeFloor(ent,now,false) then return end
 crater(ent)
 ent:SetSmokeUntil(now+15)
 ent:EmitSound("gw4x/audio/grenade_smoke_st_2d.wav", 65, 100)
 leaveSpentGrenade(ent,grenadeModels.."w_smoke_burnt.mdl")
end

function ENT:Think()
 if CLIENT then renderSmoke(self);return end
 if self:GetEquipmentKind() == "frag" and self:GetFuseAt() > 0 and CurTime() >= self:GetFuseAt() then explode(self) return end
 local kind=self:GetEquipmentKind()
 if kind=="smoke" then
  if CurTime()>=self.SmokeExpireAt then self:Remove();return end
  settleSmoke(self,CurTime())
  self:NextThink(CurTime()+.04)
  return true
 end
 if kind=="care_marker" then
  local now=CurTime()
  if now>=self.GW4XMarkerExpires then self:Remove();return end
  local floor=settledSmokeFloor(self,now,true)
  if floor then
   self.GW4XMarkerPoint=floor.HitPos
   self.GW4XMarkerCallAt=now -- MW2 calls the drop as soon as the marker smoke pops
   self.GW4XMarkerExpires=now+15
   self:SetSmokeUntil(self.GW4XMarkerExpires)
   self:EmitSound("gw4x/audio/grenade_smoke_st_2d.wav",65,100)
   -- Spent like a smoke grenade: burnt canister and a scorch decal, while it keeps marking the drop.
   crater(self)
   if util.IsValidModel(grenadeModels.."w_smoke_burnt.mdl") then
    -- The burnt canister is 12.8 units tall against the marker's 7.7: scale it to the marker's size and pin it.
    self:SetModel(grenadeModels.."w_smoke_burnt.mdl")
    self:SetModelScale(.6,0)
    local phys=self:GetPhysicsObject()
    if IsValid(phys) then phys:EnableMotion(false) end
   end
  end
  if self.GW4XMarkerCallAt and now>=self.GW4XMarkerCallAt then
   self.GW4XMarkerCallAt=nil
   if not self.GW4XMarkerOnReady or not self.GW4XMarkerOnReady(self.GW4XMarkerPoint) then self:Remove();return end
  end
  self:NextThink(now+.02);return true
 end
 if kind=="tactical_insertion"and self.GW4XFlareLoop and not self.GW4XFlareLoop:IsPlaying()then self.GW4XFlareLoop:PlayEx(.2,100)end
 if kind=="semtex" then
  local carrier=self.GW4XCarrier
  if IsValid(carrier) and carrier:Health()>0 and (not carrier:IsPlayer() or carrier:Alive()) then
   self:SetPos(carrier:LocalToWorld(self.GW4XCarrierPos))
   self:SetAngles(carrier:LocalToWorldAngles(self.GW4XCarrierAngles))
   self:NextThink(CurTime());return true
  end
  self.GW4XCarrier=nil
  if not self.GW4XStuck and CurTime()>=(self.GW4XNextBeep or 0) then
   self:EmitSound("gw4x/equipment/semtex_first_beep.wav",75,100,.8)
   self.GW4XNextBeep=CurTime()+.8
  end
 end
 if (kind=="throwing_knife" or kind=="semtex") and not self.GW4XStuck then
  local pos=self:GetPos()
  local trace=util.TraceHull({start=self.GW4XLastPos or pos,endpos=pos,
   mins=Vector(-3,-3,-3),maxs=Vector(3,3,3),mask=MASK_SHOT,filter=function(ent)
    if ent==self or ent==ownerOf(self) or ent==self.GW4XKnifeVictim then return false end
    return true
   end})
  self.GW4XLastPos=pos
  if trace.HitSky then self:Remove() return end
  if trace.Hit then
   local hit = {HitEntity=trace.Entity, HitPos=trace.HitPos, HitNormal=trace.HitNormal}
   if kind == "throwing_knife" then hit.TheirSurfaceProps = trace.SurfaceProps end
   self:PhysicsCollide(hit, self:GetPhysicsObject())
  end
  self:NextThink(CurTime());return true
 end
 if kind == "claymore" and CurTime() >= (self.GW4XArmAt or 0) then
  if self.GW4XTriggeredAt then
   if CurTime() >= self.GW4XTriggeredAt then explode(self);return end
  else
   local target = MINES.ClaymoreTriggered(self)
   if target then
    if LOADOUTS.HasPerk and LOADOUTS.HasPerk(target, "scrambler", true) then
     self.GW4XTriggeredAt = CurTime() + 1
    else
     explode(self)
     return
    end
   end
  end
 end
 self:NextThink(CurTime() + 0.1)
 return true
end
function ENT:OnRemove()
 if CLIENT and self.SmokeEmitter then self.SmokeEmitter:Finish();self.SmokeEmitter=nil end
 if self.GW4XFlareLoop then self.GW4XFlareLoop:Stop()end
 if self:GetEquipmentKind()=="semtex" then
  self:StopSound("gw4x/equipment/semtex_first_beep.wav")
  self:StopSound("gw4x/equipment/weap_semtex_beep_2sec.wav")
 end
end
if CLIENT then
 function ENT:Draw()
  self:DrawModel()
  if self:GetEquipmentKind() == "tactical_insertion" then
   render.SetMaterial(Material("sprites/light_glow02_add"))
   local _,bounds=self:GetModelBounds()
   render.DrawSprite(self:LocalToWorld(Vector(0,0,bounds.z-1)),28,28,Color(255,60,35))
  end
 end
 function ENT:DrawTranslucent()
  if self:GetEquipmentKind() == "claymore" then MINES.DrawClaymoreBeams(self) end
 end
end
scripted_ents.Register(ENT, PROJECTILE)

local function detonateOwnedC4(ply, placedOnly)
 local detonated = false
 for _, ent in ipairs(ply.GW4XPlacedEquipment or {}) do
  if MINES.IsOwnedC4(ent, ply) and (not placedOnly or ent.GW4XStuck) then
   explode(ent)
   detonated = true
  end
 end
 if detonated then hook.Run("GW4XEquipmentUsed", ply, "c4_detonate") end
end

if SERVER then
 hook.Add("KeyPress","GW4X.Equipment.DoubleUse",function(ply,key)
  if key~=IN_USE or not ply:Alive() then return end
  local now=CurTime()
  if now-(ply.GW4XLastUse or -1)<.3 then
   ply.GW4XLastUse=nil
   local session = ply.GW4XEquipmentSession
   if session and session.detonate and not session.radio then GW4X.LoadoutActions.Cancel(ply, true) end
   detonateOwnedC4(ply)
  else ply.GW4XLastUse=now end
 end)
end

local BASE = {
 Base = "weapon_base", Spawnable = false, AdminOnly = false,
 Category = "GW4X Equipment", Slot = 4, SlotPos = 1, UseHands = true,
 ViewModel = "models/weapons/c_grenade.mdl", WorldModel = "models/weapons/w_grenade.mdl",
 DrawAmmo = false, DrawCrosshair = false, HoldType = "grenade",
 AutoSwitchTo = false, AutoSwitchFrom = false, Weight = 0,
 Primary = { ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = "none" },
 Secondary = { ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = "none" }
}
function BASE:Initialize() self:SetHoldType(self.GW4XMineAnimation and "slam" or "grenade") end
function BASE:Deploy()
 local grenades = GW4X.Grenades
 local equipment = self.GW4XEquipmentAnimation
 if equipment and grenades then
  local ply=self:GetOwner()
  if IsValid(ply) then ply:SetSaveValue("m_flNextAttack",0) end
  if SERVER then
   local vm,id=grenades.Play(self,equipment.draw)
   local duration=IsValid(vm) and vm:SequenceDuration(id) or equipment.drawTime
   local now=CurTime()
   self:SetNW2Float("GW4X_PrimedAt",now)
   self:SetNW2Float("GW4X_EquipmentDrawTime",duration)
   local session=IsValid(ply) and ply.GW4XEquipmentSession
   if session and session.weapon==self then session.readyAt=now+math.max(.1,duration) end
   if equipment.pin then
    timer.Simple(.4,function()
     if IsValid(self) and IsValid(ply) and ply:GetActiveWeapon()==self then
      self:EmitSound("GW4X.Grenade.Pin")
     end
    end)
   elseif self.EquipmentID=="tactical_insertion" then
    self:EmitSound("gw4x/equipment/scn_mp_tacinsert_flare_lift.wav",65)
   end
  else
   self.GW4XAnimationStage=nil
   grenades.SyncAnimation(self)
  end
 elseif self.GW4XMineAnimation and grenades then
  local ply = self:GetOwner()
  if IsValid(ply) then ply:SetSaveValue("m_flNextAttack",0) end
  self:SetDeploySpeed(1)
  if self.EquipmentID == "c4" and not self:GetNW2Bool("GW4X_Detonator", false) then
   self.GW4XAnimationStage = nil
   return true
  end
  local radio=self:GetNW2Bool("GW4X_RadioCall",false)
  -- Killstreak calls switch straight to the C4 and play only the putaway.
  if not radio then self:SendWeaponAnim(ACT_VM_DRAW) end
  if SERVER then
   if not radio then grenades.Play(self, "pullout", .8) end
   if self.EquipmentID == "c4" and not radio then
    timer.Simple(.3, function()
     if IsValid(self) and IsValid(ply) and ply:GetActiveWeapon() == self then self:EmitSound(MINES.C4Sounds.draw, 45) end
    end)
   end
  else self.GW4XAnimationStage=nil; grenades.SyncAnimation(self) end
 elseif grenades and grenades.Animated[self.EquipmentID] then
  local ply=self:GetOwner()
  if IsValid(ply) then ply:SetSaveValue("m_flNextAttack",0) end
  local back = self:GetNW2Bool("GW4X_Throwback", false)
  if SERVER then grenades.Play(self, back and "pickup" or "pullpin", back and 0.4 or 0.8)
  else self.GW4XAnimationStage=nil;grenades.SyncAnimation(self) end
  if SERVER and not back then self:EmitSound("GW4X.Grenade.Pin") end
 else self:SendWeaponAnim(ACT_VM_DRAW) end
 return true
end
function BASE:Think()
 if CLIENT and GW4X.Grenades and (self.GW4XEquipmentAnimation or self.GW4XMineAnimation
  or GW4X.Grenades.Animated[self.EquipmentID]) then
  GW4X.Grenades.SyncAnimation(self)
 end
end
function BASE:Reload() end

local function queueEquipmentAction(session, sequence, delay, commit)
 local vm, id = GW4X.Grenades.ReleaseAnimation(session.weapon, sequence)
 session.commitAt = CurTime() + delay
 session.commit = commit
 session.returnDelay = math.max(delay + .1, IsValid(vm) and vm:SequenceDuration(id) or .5)
end

local function placeEquipment(weapon, ply, kind)
 local ent = ents.Create(PROJECTILE)
 if not IsValid(ent) then return end
 ent:SetEquipmentKind(kind)
 ent.GW4XThrower = ply
 ent:SetOwner(ply)
 local placement = kind == "tactical_insertion"
 ent.GW4XIgnited = placement and weapon.GW4XEquipmentAnimation~=nil
 local origin = ply:GetShootPos() + ply:GetAimVector() * 24
 if placement then
  local trace = util.TraceLine({ start = ply:GetPos() + Vector(0,0,40), endpos = ply:GetPos() + ply:GetAimVector() * 45 - Vector(0,0,60), filter = ply })
  if not trace.Hit or trace.HitSky then ent:Remove() return end
  origin = trace.HitPos + trace.HitNormal * 1.25
 end
 ent:SetPos(origin)
 ent:SetAngles(kind=="throwing_knife"and(-ply:GetAimVector()):Angle()or Angle(0,ply:EyeAngles().y,placement and 90 or 0))
 ent:Spawn()
 if not placement then
  local phys = ent:GetPhysicsObject()
  if IsValid(phys) then
   phys:SetVelocity(ply:GetAimVector() * (kind == "throwing_knife" and 1600 or 800) + Vector(0,0,120) + ply:GetVelocity())
   phys:AddAngleVelocity(kind == "throwing_knife" and Vector(0, 1080, 0) or Vector(300,0,0))
  end
  if kind == "throwing_knife" then
   ent:EmitSound("gw4x/audio/h2h_knife_swing1.wav", 65)
  end
 end
 if kind == "tactical_insertion" then
  if IsValid(ply.GW4XTacticalInsertion) then ply.GW4XTacticalInsertion:Remove() end
  ent.GW4XSpawnYaw = ply:EyeAngles().y
  ply.GW4XTacticalInsertion = ent
  MINES.Mark(ent,ply,ply:GetNW2String("CoDHUD_Faction",""))
  ent:SetEquipmentOwner(ply)
  ent:SetOwner(NULL)
 end
 ply.GW4XPlacedEquipment = ply.GW4XPlacedEquipment or {}
 ply.GW4XPlacedEquipment[#ply.GW4XPlacedEquipment + 1] = ent
 weapon:SetClip1(weapon:Clip1() - 1)
 hook.Run("GW4XEquipmentUsed", ply, kind)
 return true
end

function BASE:PrimaryAttack()
 self:SetNextPrimaryFire(CurTime() + 0.8)
 if CLIENT then return end
 local ply = self:GetOwner()
 if not IsValid(ply) or not ply:Alive() then return end
 local session = ply.GW4XEquipmentSession
 if not session or not session.firing or session.weapon ~= self then return end
 local kind = self.EquipmentID
 local grenades = GW4X.Grenades
 if grenades and grenades.Animated[kind] then grenades.Throw(ply, session) return end
 if self:Clip1() <= 0 then return end
 if self.GW4XMineAnimation then
  if kind == "c4" then self:EmitSound(MINES.C4Sounds.toss, 65) end
  ply:SetAnimation(PLAYER_ATTACK1)
  queueEquipmentAction(session, "throw", kind == "c4" and .095 or .4, function()
   if MINES.Place(ply, kind, PROJECTILE) then
    self:SetClip1(self:Clip1()-1)
    hook.Run("GW4XEquipmentUsed", ply, kind)
   end
  end)
  -- The claymore "throw" sequence is the plant (frames 0-23) followed by a full re-raise.
  if kind == "claymore" then session.returnDelay = 23/30 end
 elseif grenades and self.GW4XEquipmentAnimation then
  if kind=="tactical_insertion" then self:EmitSound("gw4x/equipment/scn_mp_tacinsert_flare_ignite.wav",65) end
  ply:SetAnimation(PLAYER_ATTACK1)
  queueEquipmentAction(session, "throw", self.GW4XEquipmentAnimation.releaseAt, function()
   placeEquipment(self, ply, kind)
  end)
 elseif placeEquipment(self, ply, kind) then
  self:SendWeaponAnim(ACT_VM_THROW)
  ply:SetAnimation(PLAYER_ATTACK1)
 end
end
function BASE:SecondaryAttack()
 self:SetNextSecondaryFire(CurTime() + 0.5)
 if CLIENT or self.EquipmentID ~= "c4" then return end
 local ply = self:GetOwner()
 if not IsValid(ply) or not ply:Alive() then return end
 local session = ply.GW4XEquipmentSession
 if not session or not session.firing or session.weapon ~= self then return end
 if not session.detonate or not MINES.HasPlacedC4(ply) then return end
 queueEquipmentAction(session, "detonator_fire", .175, function() detonateOwnedC4(ply, true) end)
end
weapons.Register(BASE, "gw4x_equipment_base")
weapons.Register({
 Base="gw4x_equipment_base", PrintName="Sentry Gun", Spawnable=false,
 EquipmentID="sentry_carry", ViewModel="", WorldModel="", UseHands=false, DrawCrosshair=false,
 Deploy=function() return true end, PreDrawViewModel=function() return true end, DrawWorldModel=function() end,
 PrimaryAttack=function() end, SecondaryAttack=function() end
}, "gw4x_equipment_sentry_carry")
for _, roster in ipairs({ LOADOUTS.EquipmentRoster, LOADOUTS.TacticalRoster }) do
 for _, entry in ipairs(roster) do
  local def = {
   Base = "gw4x_equipment_base", PrintName = entry.name, EquipmentID = entry.id,
   Spawnable = false, WorldModel = modelFor(entry.id),
   DrawAmmo=false,Primary = { ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = "none" }
  }
  if entry.id == "frag" or entry.id == "semtex" or entry.id == "flash" or entry.id == "stun" or entry.id == "smoke" then
   def.ViewModel = "models/weapons/throwback/c_cod4_frag.mdl"
   def.ViewModelFOV = 64
   def.DrawCrosshair = false
  end
  local equipment = equipmentAnimations[entry.id]
  if equipment and util.IsValidModel(equipment.model) then
   def.ViewModel, def.ViewModelFOV = equipment.model, 64
   def.GW4XEquipmentAnimation = equipment
  end
  local mine = MINES.Models[entry.id]
  if mine then
   def.ViewModel, def.ViewModelFOV = mine.view, mine.fov
   def.GW4XMineAnimation = true
   if CLIENT then def.DrawWorldModel = MINES.DrawWorldModel end
  end
  if CLIENT then
   def.WepSelectIcon = surface.GetTextureID(string.StripExtension(entry.icon))
   killicon.Add(entry.class, entry.hudIcon or entry.icon, Color(255,255,255))
  end
  weapons.Register(def, entry.class)
 end
end

local markerModel = "models/weapons/grenades/smoke/viewmodel_ussmokegrenade_lod0.mdl"
local hasMarkerModel = util.IsValidModel(markerModel)
weapons.Register({
 Base = "gw4x_equipment_smoke", PrintName = "Airdrop Marker", Spawnable = false,
 ViewModel = hasMarkerModel and markerModel or "models/weapons/throwback/c_cod4_frag.mdl",
 WorldModel = modelFor("care_marker"),
 GW4XEquipmentAnimation = hasMarkerModel and {
  draw = "pullout", idle = "idle", drawTime = 26/30, prime = "pullpin", pinAt = 14/30
 } or nil,
 PrimaryAttack = function(self)
  if CLIENT then return end
  local owner=self:GetOwner()
  local session=IsValid(owner) and owner.GW4XEquipmentSession
  if session and session.weapon==self and session.careMarker then session.released=true end
 end
}, "gw4x_equipment_care_marker")
weapons.Register({
 Base = "gw4x_equipment_care_marker", PrintName = "Sentry Airdrop Marker", Spawnable = false
}, "gw4x_equipment_sentry_marker")

LOADOUTS.ControlUnitModel = "models/weapons/killstreaks/weapon_uav_control_unit_lod0.mdl"
weapons.Register({
 Base = "gw4x_equipment_base", PrintName = "Killstreak Control Unit", Spawnable = false,
 EquipmentID = "control_unit", ViewModel = LOADOUTS.ControlUnitModel, ViewModelFOV = 54,
 WorldModel = "", UseHands = true,
 Deploy = function(self)
  self.GW4XControlUnitPhase=nil
  return true
 end,
 PreDrawViewModel = function(self,vm)
  if CLIENT then GW4X.Grenades.SyncControlUnit(self,vm) end
 end,
 DrawWorldModel = function() end,
 PrimaryAttack = function() end,
 SecondaryAttack = function() end
}, "gw4x_equipment_control_unit")

hook.Add("ShouldCollide", "GW4X.AirdropMarker.Crate", function(a,b)
 if a:GetClass()=="gw4x_streak_crate" then a,b=b,a end
 if a:GetClass()==PROJECTILE and b:GetClass()=="gw4x_streak_crate"
  and a:GetEquipmentKind()=="care_marker" then return false end
end)

hook.Add("SetupMove", "GW4X.Equipment.Stun", function(ply, move)
 if ply:GetNW2Float("GW4X_StunnedUntil", 0) > CurTime() then
  move:SetMaxSpeed(math.min(move:GetMaxSpeed(), 80))
  move:SetMaxClientSpeed(math.min(move:GetMaxClientSpeed(), 80))
 end
end)
if SERVER then
 hook.Add("EntityTakeDamage", "GW4X.Equipment.BlastShield", function(target, damage)
  if target:IsPlayer() and target:GetNW2Bool("GW4X_BlastShield", false) and damage:IsExplosionDamage() then damage:ScaleDamage(0.35) end
 end)
 hook.Add("GW4XLoadoutApplied", "GW4X.Equipment.Apply", function(ply, classID, record)
  if ply:GetNW2String("GW4X_Loadout_equipment", "") ~= "blast_shield" then
   ply:SetNW2Bool("GW4X_BlastShield", false)
  end
  local retained = {}
  for _, ent in ipairs(ply.GW4XPlacedEquipment or {}) do
   if IsValid(ent) then
    if ent:GetEquipmentKind() == "tactical_insertion" then retained[#retained + 1] = ent else ent:Remove() end
   end
  end
  ply.GW4XPlacedEquipment = retained
 end)
 hook.Add("PlayerSpawn", "GW4X.Equipment.Insertion", function(ply)
  ply:SetNW2Bool("GW4X_BlastShield", false)
  ply:SetNW2Float("GW4X_StunnedUntil", 0)
  ply:SetNW2Float("GW4X_FlashUntil", 0)
  ply:SetNW2Float("GW4X_StunFlashUntil", 0)
  local marker = ply.GW4XTacticalInsertion
  if not IsValid(marker) then return end
  ply.GW4XTacticalInsertion = nil
  ply.GW4XInsertedAt = CurTime() -- Jack-in-the-Box / Tactical Deletion challenges
  local pos = marker:GetPos() + Vector(0,0,8)
  local angles = Angle(0,marker.GW4XSpawnYaw or marker:GetAngles().y,0)
  marker:Remove()
  timer.Simple(0, function()
   if not IsValid(ply) or not ply:Alive() then return end
   local trace = util.TraceHull({ start = pos, endpos = pos, mins = Vector(-16,-16,0), maxs = Vector(16,16,72), filter = ply, mask = MASK_PLAYERSOLID })
   if not trace.StartSolid and not trace.Hit and util.IsInWorld(pos) then ply:SetPos(pos) ply:SetEyeAngles(angles) end
  end)
 end)
 hook.Add("PlayerDisconnected", "GW4X.Equipment.Cleanup", function(ply)
  for _, ent in ipairs(ply.GW4XPlacedEquipment or {}) do if IsValid(ent) then ent:Remove() end end
 end)
else
 hook.Add("AdjustMouseSensitivity", "GW4X.Equipment.StunSensitivity", function()
  local ply = LocalPlayer()
  if not IsValid(ply) or not ply:Alive() or IsValid(ply:GetNW2Entity("GW4X_StreakView")) then return end
  local remaining = ply:GetNW2Float("GW4X_StunnedUntil", 0) - CurTime()
  if remaining > 0 then return Lerp(math.Clamp(remaining/.6,0,1),1,.23) end
 end)
 local gasMask = Material("gw4x_loadout/equipment_hud/gasmask_overlay.png", "smooth")
 function LOADOUTS.DrawBlastShieldOverlay()
  if gasMask:IsError() then return end
  surface.SetMaterial(gasMask)
  surface.SetDrawColor(255, 255, 255, 255)
  surface.DrawTexturedRect(0, 0, ScrW(), ScrH())
 end
 hook.Remove("HUDPaintBackground", "GW4X.Equipment.BlastShield")
 hook.Add("HUDPaint", "GW4X.Equipment.BlastShieldBlack", function()
  local ply = LocalPlayer()
  if not IsValid(ply) or not ply:Alive() then return end
  local left = ply:GetNW2Float("GW4X_BlastShieldUsed", -1) + .5 - CurTime()
  if left <= 0 or left > .5 then return end
  surface.SetDrawColor(0, 0, 0, 255 * math.min(1, left / .2))
  surface.DrawRect(0, 0, ScrW(), ScrH())
 end)
 hook.Add("RenderScreenspaceEffects", "GW4X.Equipment.BlastShield", function()
  if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
  local ply = LocalPlayer()
  if not IsValid(ply) or not ply:Alive() or not ply:GetNW2Bool("GW4X_BlastShield", false) then return end
  if GetViewEntity() ~= ply or ply:ShouldDrawLocalPlayer() or IsValid(ply:GetNW2Entity("GW4X_StreakView")) then return end
  if GW4X.Killcam and GW4X.Killcam.IsActive() then return end
  if GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen() then return end
  if GW4X.MenuScene and GW4X.MenuScene.IsActive() then return end
  if GW4X.TacticalMap and GW4X.TacticalMap.IsCapturing() then return end
  if hook.Run("HUDShouldDraw", "GW4XBlastShield") == false or gasMask:IsError() then return end
  LOADOUTS.DrawBlastShieldOverlay()
 end)
end
