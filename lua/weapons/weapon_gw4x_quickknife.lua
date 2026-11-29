if SERVER then AddCSLuaFile()end
SWEP.Base="weapon_base"
SWEP.PrintName="Knife"
SWEP.DrawAmmo=false
SWEP.DrawCrosshair=false
SWEP.BounceWeaponIcon=false
SWEP.ViewModelFOV=64
SWEP.ViewModelFlip=false
SWEP.Slot=12
SWEP.SlotPos=12
SWEP.Category="Other"
SWEP.HoldType="knife"
SWEP.Spawnable=false
SWEP.AdminSpawnable=false
SWEP.ViewModel="models/weapons/mw2_stabby/mw2knife.mdl"
SWEP.WorldModel=""
SWEP.UseHands=true
SWEP.Weight=0
SWEP.AutoSwitchTo=false
SWEP.AutoSwitchFrom=false
SWEP.Primary={ClipSize=-1,DefaultClip=-1,Ammo="none",Automatic=true}
SWEP.Secondary={ClipSize=-1,DefaultClip=-1,Ammo="none",Automatic=false}
if CLIENT then
 killicon.Add("weapon_gw4x_quickknife","gw4x/deaths/death_knife.png",Color(255,255,255))
 SWEP.WepSelectIcon=surface.GetTextureID("vgui/hud_commando_knife")
end
function SWEP:Initialize()self:SetHoldType(self.HoldType)end
function SWEP:PrimaryAttack()return false end
function SWEP:SecondaryAttack()return false end
function SWEP:Deploy()
 if CLIENT then return true end
 local ply=self:GetOwner();local Q=GW4X.QuickKnife
 if not IsValid(ply)or not ply:Alive()or not ply.GW4XQuickKnife then return false end
 if self.GW4XStarted then return true end
 self.GW4XStarted=true
 local state=ply.GW4XQuickKnife;state.weapon=self
 local start,aim=ply:GetShootPos(),ply:GetAimVector()
 local range=GetConVar("sv_mw2knife_range"):GetFloat()
 if GW4X.Loadouts and GW4X.Loadouts.HasPerk and GW4X.Loadouts.HasPerk(ply,"commando") then range=range*1.75 end
 local finish=start+aim*range
 ply:LagCompensation(true)
 local trace=util.TraceHull({start=start,endpos=finish,filter=ply,mask=MASK_SHOT_HULL,mins=Vector(-1,-1,-1),maxs=Vector(1,1,1)})
 if not IsValid(trace.Entity)then trace=util.TraceLine({start=start,endpos=finish,filter=ply,mask=MASK_SHOT_HULL})end
 local target=trace.Entity
 local living=IsValid(target)and(target:IsPlayer()and target:Alive()or(target:IsNPC()or target:IsNextBot())and target:Health()>0)
 if living then
  local towardAttacker=ply:GetPos()-target:GetPos()
  towardAttacker.z=0
  local facing=Angle(0,target:EyeAngles().y,0):Forward()
  if facing:Dot(towardAttacker:GetNormalized())<-.5 then self.GW4XBackstabTarget=target end
 end
 ply:LagCompensation(false)
 local duration=living and 1 or .7
 self:SetNW2Bool("GW4X_Stab",living or false);self:SetNW2Float("GW4X_KnifeAt",CurTime())
 self:SetNextPrimaryFire(CurTime()+duration);self:SetNextSecondaryFire(CurTime()+duration)
 ply.GW4XKnifeAfter=CurTime()+duration;ply:SetSaveValue("m_flNextAttack",0);ply:SetAnimation(PLAYER_ATTACK1)
 local function active()return IsValid(self)and IsValid(ply)and ply:Alive()and ply.GW4XQuickKnife==state and ply:GetActiveWeapon()==self end
 local function punch(angle)if active()then ply:ViewPunch(angle)end end
 self:EmitSound("mw2knife_swing")
 if living then
  ply:SetVelocity(ply:GetAngles():Forward()*GetConVar("sv_mw2knife_lunge"):GetFloat());punch(Angle(1,-8,-2))
  timer.Simple(.5,function()punch(Angle(-2,-4,2))end)
 else
  punch(Angle(0,3,-1))
 end
 timer.Simple(living and .1 or .3,function()
  if not active()then return end
  if not trace.Hit then punch(Angle(1,-5,1));return end
  self:EmitSound(living and "mw2knife_stab"or IsValid(target)and target:GetClass()=="prop_ragdoll"and "mw2knife_slice"or"mw2knife_hitworld")
  if not living then punch(Angle(-1,-6,1))end
  util.Decal(living and "Impact"or"ManhackCut",trace.HitPos+trace.HitNormal,trace.HitPos-trace.HitNormal)
  if not IsValid(target)then return end
  local damage=DamageInfo()
  damage:SetDamage(GetConVar(living and "sv_mw2knife_fleshdmg"or"sv_mw2knife_worlddmg"):GetFloat())
  damage:SetAttacker(ply);damage:SetInflictor(self);damage:SetDamageForce(aim*(living and 1 or 5));damage:SetDamagePosition(start+aim*32)
  damage:SetDamageType(bit.bor(living and DMG_BULLET or DMG_SLASH,DMG_NEVERGIB))
  target:DispatchTraceAttack(damage,trace,aim)
 end)
 timer.Simple(duration,function()if IsValid(ply)and ply.GW4XQuickKnife==state then Q.Cancel(ply,true)end end)
 return true
end
function SWEP:Think()
 local ply=self:GetOwner()
 if not IsValid(ply)or ply:GetActiveWeapon()~=self then return end
 local at=self:GetNW2Float("GW4X_KnifeAt",0)
 if at<=0 or self.GW4XSequenceAt==at then return end
 local vm=ply:GetViewModel()
 if not IsValid(vm)then return end
 local id=vm:LookupSequence(self:GetNW2Bool("GW4X_Stab",false)and "stab"or"slice")
 if not id or id<0 then return end
 self.GW4XSequenceAt=at;vm:SendViewModelMatchingSequence(id);vm:SetPlaybackRate(1)
 vm:SetCycle(math.Clamp((CurTime()-at)/math.max(.01,vm:SequenceDuration(id)),0,.999))
end
