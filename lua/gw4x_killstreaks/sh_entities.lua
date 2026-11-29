local K=GW4X.Killstreaks
local support=K.SupportSoundPath
local function setupOwner(self)
 self:NetworkVar("Entity",0,"StreakOwner")
end
local function setupAircraft(self)
 setupOwner(self)
 self:NetworkVar("Int",0,"CannonIndex")
end
-- GMod vehicle values, so any weapon base's lock-on, tracking, thermal and vehicle damage treat killstreaks as vehicles.
local function vehicle(ent)
 -- Reports as a vehicle like GMod's own, so weapon bases' launchers lock onto it with no special case.
 function ent:IsVehicle() return true end
 function ent:GetDriver() return self:GetStreakOwner() end
 return ent
end
local helicopterRotors={"main_rotor_jnt","tail_rotor_jnt"}
local rotorModels={
 vehicle_ac130_low_mp={"tag_prop_l_1","tag_prop_l_2","tag_prop_r_1","tag_prop_r_2",prop=true},
 littlebird_bench=helicopterRotors,littlebird_armed=helicopterRotors,
 cobra=helicopterRotors,apache=helicopterRotors,mi28=helicopterRotors,hind=helicopterRotors,pavelow=helicopterRotors
}
local turretModels={
 apache={"turret_animate_jnt","barrel_animate_jnt"},
 cobra={"turret_animate_joint","barrel_animate_joint"},
 hind={"turret_animate_jt","barrel_animate_jnt"},
 mi28={"turret_animate_joint","barrel_animate_joint"},
 harrier={"turret_animate_joint","barrel_animate_joint"},
 littlebird_armed={"tag_turret"}
}
local tracer = CLIENT and Material("sprites/laserbeam")
local shellColor = Color(255,222,147)
local rocketColor = Color(255,169,82)
local tracerBounds = Vector(180,180,180)
local function drawProjectile(self,flags)
 local ply=LocalPlayer()
 if IsValid(ply) and ply:GetNW2Entity("GW4X_StreakView")==self then return end
 local trail=self:GetNW2Int("GW4X_StreakTracer",0)
 if trail==0 then self:DrawModel(flags);return end
 if not self.TracerBounds then
  self:SetRenderBounds(-tracerBounds,tracerBounds)
  self.TracerBounds=true
 end
 local pos=self:GetPos()
 render.SetMaterial(tracer)
 local shell=trail==1
 local bomblet=trail==3
 render.DrawBeam(pos,pos-self:GetForward()*(bomblet and 26 or shell and 145 or 102),
  bomblet and 2 or shell and 4 or 7,0,1,(shell or bomblet) and shellColor or rocketColor)
 if trail==2 then self:DrawModel(flags) end
end
local function draw(self,flags)
 local ply=LocalPlayer()
 if IsValid(ply)and ply:GetNW2Entity("GW4X_StreakView")==self then return end
 local path=self:GetModel()
 if self.RotorModel~=path then
  self.RotorModel=path
  self.RotorBones={}
  self.TurretYaw,self.TurretPitch,self.TurretAim=nil,nil,nil
  local key=path and string.StripExtension(string.GetFileFromFilename(path))
  local rotor=rotorModels[key]
  if rotor then
   self.RotorIsProp=rotor.prop
   for i,name in ipairs(rotor) do self.RotorBones[i]=self:LookupBone(name) end
  end
  local turret=turretModels[key]
  if turret then
   self.TurretYaw=self:LookupBone(turret[1])
   self.TurretPitch=turret[2] and self:LookupBone(turret[2])
  end
 end
 if self.RotorBones and self.RotorFrame~=FrameNumber() then
  self.RotorFrame=FrameNumber()
  local t=CurTime()
  for index,bone in pairs(self.RotorBones) do
   local spin=(t*(self.RotorIsProp and 1850 or index==1 and 1570 or 2300))%360
   local angle=self.RotorIsProp and Angle(0,0,spin) or index==1 and Angle(0,spin,0) or Angle(spin,0,0)
   self:ManipulateBoneAngles(bone,angle,false)
  end
  if self.TurretYaw then
   local aim=self:GetNW2Angle("GW4X_AircraftAim",self:GetAngles())
   self.TurretAim=LerpAngle(1-math.exp(-FrameTime()*15),self.TurretAim or aim,aim)
   local relative=self:WorldToLocalAngles(self.TurretAim)
   self:ManipulateBoneAngles(self.TurretYaw,Angle(self.TurretPitch and 0 or relative.p,relative.y,0),false)
   if self.TurretPitch then self:ManipulateBoneAngles(self.TurretPitch,Angle(relative.p,0,0),false) end
  end
 end
 self:DrawModel(flags)
end
local function drawSentry(self,flags)
 if self:GetNW2Bool("GW4X_SentryWreck",false) then self:DrawModel(flags);return end
 if self.HeadBone==nil then self.HeadBone=self:LookupBone("mg01") or false end
 if self.HeadBone and self.HeadFrame~=FrameNumber() then
  local target=self:GetNW2Angle("GW4X_SentryHead",angle_zero)
  self.HeadAngle=LerpAngle(1-math.exp(-FrameTime()*15),self.HeadAngle or target,target)
  local elapsed=CurTime()-self:GetNW2Float("GW4X_SentryShotAt",-1)
  local recoil=elapsed<.1 and math.Clamp(1-elapsed*10,0,1)*2.6 or 0
  self.HeadFrame=FrameNumber()
  self:ManipulateBoneAngles(self.HeadBone,self.HeadAngle-Angle(recoil,0,0),false)
 end
 self:DrawModel(flags)
end
-- Short red laser from the barrel, the Claymore's beam fading out at its tip.
local function drawSentryLaser(self)
 local mines=GW4X.Loadouts and GW4X.Loadouts.Mines
 if not self.HeadBone or not self.HeadAngle or not mines or self:GetNW2Bool("GW4X_SentryWreck",false) then return end
 local origin=self:GetBonePosition(self.HeadBone)
 local dir=Angle(self.HeadAngle.p,self:GetAngles().y+self.HeadAngle.y,0):Forward()
 mines.DrawLaser(origin+dir*24,origin+dir*90,1.5)
end
function K.ClaimedCrate(ply)
 if not IsValid(ply) or not ply:Alive() then return end
 local crate=SERVER and ply.GW4XClaimCrate or ply:GetNW2Entity("GW4X_ClaimCrate")
 if IsValid(crate) then return crate end
end

hook.Add("StartCommand","GW4X.Crate.Capture",function(ply,cmd)
 local crate=K.ClaimedCrate(ply)
 if not crate then return end
 if not cmd:KeyDown(IN_USE) then
  if SERVER then crate:StopClaim() end
  return
 end
 cmd:ClearMovement()
 -- Keep the stance buttons (MWMechanics maps prone to IN_PRONE) so capturing never changes stance.
 local buttons=bit.band(cmd:GetButtons(),bit.bor(IN_USE,IN_SCORE,IN_DUCK,IW4 and IW4.IN_PRONE or 0))
 if ply:Crouching() then buttons=bit.bor(buttons,IN_DUCK) end
 cmd:SetButtons(buttons)
 cmd:SetImpulse(0)
 cmd:SetMouseWheel(0)
 cmd:SetMouseX(0);cmd:SetMouseY(0)
 cmd:SetViewAngles(ply:GetNW2Angle("GW4X_ClaimView"))
end)

-- Modern Wokefare Stinger: enemy killstreak aircraft are lock targets (its own filter reads Team(), not factions).
hook.Add("MWC_IW4_LockTargets","GW4X.Killstreaks",function(ply,out)
 for _,ent in ipairs(ents.FindByClass("gw4x_streak_aircraft")) do
  local owner=ent:GetStreakOwner()
  if ent:GetNW2Bool("GW4X_AirTarget",false) and ent:Health()>0 and IsValid(owner) and owner~=ply and CoDHUD.Factions.Relation(ply,owner)=="enemy" then out[#out+1]=ent end
 end
end)
hook.Add("PlayerSwitchWeapon","GW4X.Crate.Capture",function(ply)
 if K.ClaimedCrate(ply) then return true end
end)

if CLIENT then
 hook.Add("InputMouseApply","GW4X.Crate.Capture",function(cmd)
  local ply=LocalPlayer()
  if not K.ClaimedCrate(ply) then return end
  cmd:SetMouseX(0);cmd:SetMouseY(0)
  cmd:SetViewAngles(ply:GetNW2Angle("GW4X_ClaimView"))
  return true
 end)
 local exhaust=Material(K.SupportMaterialPath.."vtol_plume")
 local exhaustGlow=Material(K.SupportMaterialPath.."vtol_glow")
 local exhaustColor=Color(220,236,255,205)
 local function drawAircraftTranslucent(self,flags)
  draw(self,flags)
  if not self:GetNW2Bool("GW4X_HarrierVTOL",false) or exhaust:IsError() then return end
  if GW4X.TacticalMap and GW4X.TacticalMap.IsCapturing() then return end
  if not self.EngineAttachments then
   self.EngineAttachments={}
   for i=1,4 do
    local id=self:LookupAttachment("engine_"..i)
    if id and id>0 then self.EngineAttachments[#self.EngineAttachments+1]=id end
   end
  end
  local down=-self:GetUp()
  for i,id in ipairs(self.EngineAttachments) do
   local nozzle=self:GetAttachment(id)
   if nozzle then
    local pulse=math.sin(CurTime()*31+i*1.7)
    render.SetMaterial(exhaust)
    render.DrawBeam(nozzle.Pos,nozzle.Pos+down*(70+pulse*9),22+pulse*3,0,1,exhaustColor)
    render.SetMaterial(exhaustGlow)
    render.DrawSprite(nozzle.Pos+down*7,31,31,exhaustColor)
   end
  end
 end
 scripted_ents.Register(vehicle({Type="anim",Base="base_anim",Draw=draw,DrawTranslucent=drawAircraftTranslucent,
  RenderGroup=RENDERGROUP_BOTH,SetupDataTables=setupAircraft}),"gw4x_streak_aircraft")
 scripted_ents.Register({Type="anim",Base="base_anim",Draw=draw,DrawTranslucent=draw,
  SetupDataTables=setupOwner},"gw4x_streak_crate")
 scripted_ents.Register({Type="anim",Base="base_anim",RenderGroup=RENDERGROUP_TRANSLUCENT,
  DrawTranslucent=drawProjectile},"gw4x_streak_missile")
 scripted_ents.Register(vehicle({Type="anim",Base="base_anim",Draw=drawSentry,DrawTranslucent=drawSentryLaser,
  RenderGroup=RENDERGROUP_BOTH,SetupDataTables=setupOwner}),"gw4x_streak_sentry")
 return
end
local function finish(self)
 if self.Motor then self.Motor:Stop()end
 local owner=K.OwnerOf(self);if IsValid(owner)and K.EndControl then K.EndControl(owner,self,true)end
end
local function model(path,fallback)
 local stem=path:sub(1,-5)
 return file.Exists(stem..".vvd","GAME")and file.Exists(stem..".dx90.vtx","GAME")and util.IsValidModel(path)and path or fallback
end
local function killstreakModel(name,fallback)
 return model("models/gw4x/killstreaks/"..name..".mdl",fallback)
end
local function initialize(self,path,health)
 self:SetModel(path);self:SetMoveType(MOVETYPE_NONE);self:SetSolid(SOLID_BBOX)
 self:SetCollisionBounds(Vector(-24,-24,0),Vector(24,24,64));self:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
 self:SetHealth(health);self.PhysgunDisabled=true
 self.Definition=self.Definition or K.ByID[self:GetNW2String("GW4X_Reward","")]or K.ByID.attack_helicopter
 self.Started=self.LaunchAt or CurTime()
 self.Expires=self.Started+self.Definition.duration;self.NextShot=0
end
local function damage(self,info)
 if self.GW4XDestroyed or self.WaitingForLaunch then return end
 local attacker=info:GetAttacker()
 if IsValid(attacker)and attacker:IsPlayer()and attacker~=self:GetStreakOwner()
  and CoDHUD.Factions.Relation(self:GetStreakOwner(),attacker)=="friendly"then return end
 local amount=info:GetDamage()
 if amount<=0 then return end
 self:SetHealth(self:Health()-amount)
 local kind=self.Definition.kind
 if kind~="crate" and kind~="airdrop" and kind~="sentry_drop" and CoDHUD.SendHitFeedback then
  CoDHUD.SendHitFeedback(attacker,self,false)
 end
 if (kind=="helicopter" or kind=="gunner" or kind=="crate") and self:Health()>0 and CurTime()>=(self.NextHitAudio or 0) then
  self.NextHitAudio=CurTime()+.2
  self:EmitSound(support..("veh_helicopter_hit%d.wav"):format(math.random(2)),92,100,1,CHAN_AUTO,0,0,K.AllListeners())
 end
 if self:Health()<=0 then
  self.GW4XDestroyed=true
  hook.Run("GW4XKillstreakDestroyed",attacker,self)
  local medals={attack_helicopter="destroyedhelicopter",pave_low="destroyedpavelow",
   chopper_gunner="destroyedgunship",ac130="destroyedac130",uav="destroyeduav",
   counter_uav="destroyedcounteruav",harrier_strike="destroyedharrier"}
  local medal=medals[self.Definition.id]
  local loadouts=GW4X.Loadouts
  local owner=self:GetStreakOwner()
  if loadouts and loadouts.AddProProgress and IsValid(attacker) and attacker:IsPlayer()
   and IsValid(owner) and CoDHUD.Factions.Relation(attacker,owner)=="enemy" then
   loadouts.AddProProgress(attacker,"coldblooded")
  end
  if medal and attacker~=self:GetStreakOwner() and CoDHUD.AwardCombatMedal then CoDHUD.AwardCombatMedal(attacker,medal) end
  if self.BeginCrash and (kind=="helicopter" or kind=="gunner" or kind=="harrier") then self:BeginCrash();return end
  local clip=(kind=="helicopter" or kind=="gunner" or kind=="crate") and support.."expl_heli_crash_big1.wav" or nil
  K.Blast(self,self:GetPos(),100,0,clip)
  if not self.BecomeWreck or not self:BecomeWreck() then self:Remove() end
 end
end
local sentryHalfArc=30
local sentryArcDot=math.cos(math.rad(sentryHalfArc))
local function inTargetArea(self,ent,range,center,forward)
 local delta=ent:WorldSpaceCenter()-center
 if forward then
  if delta.x*forward.x+delta.y*forward.y<math.sqrt(delta.x^2+delta.y^2)*sentryArcDot then return false end
 end
 if K.IsGuardAircraft(self.Definition) then delta.z=0 end
 return delta:LengthSqr()<=range^2
end
local function eligible(self,ent)
 return K.IsEnemy(self:GetStreakOwner(),ent) and not ent:GetNW2Bool("IW4Perk_specialty_cold_blooded",false)
  and not ent:GetNW2Bool("IW4Perk_specialty_coldblooded",false)
  -- Aircraft leave a freshly spawned player alone for 2 s.
  and (self.Definition.kind=="sentry" or not ent:IsPlayer() or CurTime()-(ent.GW4XSpawnedAt or 0)>=2)
end
local function canSee(self,ent,origin)
 local tr=util.TraceLine({start=origin,endpos=ent:WorldSpaceCenter(),filter={self,self:GetStreakOwner()},mask=MASK_SHOT})
 return not tr.Hit or tr.Entity==ent
end
local function target(self,range,center,forward,origin)
 center=center or self:GetPos()
 origin=origin or self:GetPos()+Vector(0,0,32)
 local chosen,distance
 for _,ent in ipairs(K.Characters())do
  if eligible(self,ent) then
   local d=self:GetPos():DistToSqr(ent:WorldSpaceCenter())
   if inTargetArea(self,ent,range,center,forward) and (not distance or d<distance) then
    if canSee(self,ent,origin) then chosen,distance=ent,d end
   end
  end
 end
 return chosen
end
local function shoot(self,aim,amount,origin)
 self:FireBullets({Src=origin or self:GetPos()+Vector(0,0,32),Dir=aim,Num=1,Spread=Vector(.01,.01,0),Tracer=1,Damage=amount,Force=10,Attacker=self:GetStreakOwner(),IgnoreEntity=self:GetStreakOwner()})
 local kind=self.Definition.kind
 if kind=="sentry" then return end -- the sentry's gatling loop is driven by its Think
 local clip=kind=="harrier" and "gw4x/killstreaks/harrier_shoot.wav" or support.."weap_m197_cannon_fire.wav"
 self:EmitSound(clip,90,100,.5,CHAN_AUTO,0,0,K.AllListeners())
end
local SENTRY=vehicle({Type="anim",Base="base_anim",Spawnable=false,OnRemove=finish,OnTakeDamage=damage,SetupDataTables=setupOwner})
function SENTRY:UpdateTransmitState() return TRANSMIT_ALWAYS end
local sentryRange=16.5/0.0254
function SENTRY:Initialize()
 initialize(self,K.SentryModel,1000)
 self:SetCollisionGroup(COLLISION_GROUP_NONE)
 self:SetSequence(0)
 self.HeadPitch=-78
 self:SetNW2Angle("GW4X_SentryHead",Angle(-78,0,0))
 self:SetUseType(SIMPLE_USE)
 self:EmitSound("gw4x/audio/bomb_plant_c4breach1.wav",75)
 local mines=GW4X.Loadouts and GW4X.Loadouts.Mines
 local owner=self:GetStreakOwner()
 if mines and IsValid(owner) then
  local _,bounds=self:GetModelBounds()
  self.FactionMarker=mines.Mark(self,owner,owner:GetNW2String("CoDHUD_Faction",""),bounds.z+9)
 end
end
function SENTRY:BecomeWreck()
 local wreck=killstreakModel("sentry_destroyed")
 if not wreck then return false end
 if IsValid(self.FactionMarker) then self.FactionMarker:Remove() end
 self.Target=nil
 if self.SpinLoop then self.SpinLoop:Stop() end
 if self.FireLoop then self.FireLoop:Stop() end
 self:SetModel(wreck)
 self:SetSequence(0)
 self:SetSolid(SOLID_NONE)
 self:SetNW2Bool("GW4X_SentryWreck",true)
 self.Expires=CurTime()+10
 self:NextThink(self.Expires)
 return true
end
function SENTRY:Use(ply)
 if self.GW4XDestroyed or self.PickupAt or not K.CanPickUpSentry(ply,self) then return end
 self.PickupAt=CurTime()+.85
end

function SENTRY:Think()
 local owner,now=self:GetStreakOwner(),CurTime()
 if not IsValid(owner) or now>=self.Expires or not K.Enabled() then self:Remove();return end
 if self.GW4XDestroyed then self:NextThink(self.Expires);return true end
 if self.PickupAt then
  if not K.CanPickUpSentry(owner,self) or not owner:KeyDown(IN_USE) or owner:GetEyeTrace().Entity~=self
   or K.Effect(owner,"emp") then
   self.PickupAt=nil
  elseif now>=self.PickupAt then
   local saved={health=self:Health(),remaining=self.Expires-now}
   if K.RecoverSentry(owner,self.GW4XFromCarePackage,saved) then self:Remove();return end
   self.PickupAt=nil
  end
 end
 local base,pivot=self:GetPos(),self:GetPos()+Vector(0,0,48)
 local forward=self:GetForward()
 local victim=self.Target
 if victim and not eligible(self,victim) then
  if not IsValid(victim) or victim:Health()<=0 then self.NextShot=math.max(self.NextShot,now+.85) end
  victim=nil
 end
 if victim and (not inTargetArea(self,victim,sentryRange,base,forward) or not canSee(self,victim,pivot)) then
  victim=nil
 end
 if not victim and now>=(self.NextTarget or 0) then
  victim=target(self,sentryRange,base,forward,pivot)
  self.WarmAt,self.NextTarget=now+.7,now+.15
 end
 self.Target=victim
 -- Spin up on a target, hold the minigun loop while engaged, spin down once it's lost.
 if victim then
  if not self.Spinning then
   self.Spinning,self.SpinLoopAt=true,now+.45
   self:EmitSound(support..("weap_minigun_spinup%db.wav"):format(math.random(4)),80)
  end
  self.LastTargetAt=now
 elseif self.Spinning and now-(self.LastTargetAt or 0)>.6 then
  self.Spinning,self.SpinLoopAt=nil,nil
  if self.SpinLoop then self.SpinLoop:Stop() end
  self:EmitSound(support..("weap_minigun_spindown%db.wav"):format(math.random(4)),80)
 end
 if self.SpinLoopAt and now>=self.SpinLoopAt then
  self.SpinLoopAt=nil
  self.SpinLoop=self.SpinLoop or CreateSound(self,support.."weap_minigun_spinloopb.wav")
  self.SpinLoop:PlayEx(.8,100)
 end
 local aim=victim and (victim:WorldSpaceCenter()-pivot):Angle()
 local wanted=aim and math.Clamp(math.AngleDifference(aim.y,self:GetAngles().y),-sentryHalfArc,sentryHalfArc)
  or math.sin((now-self.Started)*1.5)*sentryHalfArc
 local yaw=math.ApproachAngle(self.HeadYaw or 0,wanted,6)
 local pitch=math.ApproachAngle(self.HeadPitch or -78,aim and aim.p or 0,3)
 self.HeadYaw,self.HeadPitch=yaw,pitch
 self:SetNW2Angle("GW4X_SentryHead",Angle(pitch,yaw,0))
 if aim and now>=math.max(self.NextShot,self.WarmAt) and math.abs(yaw-wanted)<3 and math.abs(pitch-aim.p)<3 then
  local barrel=aim:Forward()
  shoot(self,barrel,24,pivot+barrel*math.min(34,pivot:Distance(victim:WorldSpaceCenter())*.5))
  self:SetNW2Float("GW4X_SentryShotAt",now)
  self.NextShot=now+.14
  self.LastShotAt=now
  self.FireLoop=self.FireLoop or CreateSound(self,support.."veh_hind_gatling_fireloop_1.wav")
  if not self.FireLoop:IsPlaying() then self.FireLoop:SetSoundLevel(90);self.FireLoop:PlayEx(.7,100) end
 elseif self.FireLoop and self.FireLoop:IsPlaying() and now-(self.LastShotAt or 0)>.25 then
  -- Burst over: the gatling loop cuts to its cooldown tail.
  self.FireLoop:Stop()
  self:EmitSound(support.."veh_hind_gatling_cooldown_1.wav",90,100,.7)
 end
 self:NextThink(now+.05);return true
end
scripted_ents.Register(SENTRY,"gw4x_streak_sentry")

local launchPayload
local MISSILE={Type="anim",Base="base_anim",Spawnable=false,OnRemove=finish}
local payloadMins,payloadMaxs=Vector(-3,-3,-3),Vector(3,3,3)
function MISSILE:UpdateTransmitState()
 if self.Definition and self.Definition.id=="predator_missile" then return TRANSMIT_ALWAYS end
 return TRANSMIT_PVS
end
function MISSILE:Initialize()
 local path="models/crossbow_bolt.mdl"
 if not self.CannonShell then
  local fallback=model("models/military2/missile/missile_sm2.mdl","models/weapons/w_missile_closed.mdl")
  if self.Cluster then
   path=killstreakModel("cbu97",fallback)
  elseif self.FallFinish then
   path=killstreakModel("stealth_bomb_mk84",fallback)
  elseif not self.ClusterBomblet then
   path=(self.PayloadRocket or self.Definition and self.Definition.kind=="missile") and killstreakModel("hellfire",fallback) or fallback
  end
 end
 initialize(self,path,1)
 if self.Cluster then self:SetModelScale(.6,0) end -- the CBU-97 model is oversized (241 units long)
 self:SetSolid(SOLID_NONE);self:SetNW2Bool("GW4X_Projectile",true)
  self.Last=CurTime()
  self.Speed=self.Speed or (self.Definition.kind=="missile" and 1100 or 850)
  self.Direction=self.Direction or Vector(0,0,-1)
 self.FlightTrace={mins=payloadMins,maxs=payloadMaxs,filter={self,self:GetOwner(),self.Launcher},mask=MASK_SHOT}
 if self.Definition.kind=="missile" then self.BlastSound=false end
 local motor=self.PayloadRocket and "weap_57mm_rocket_trail_close.wav"
  or self.HeavyShell and "move_105mm_proj_loop2.wav"
  or self.CannonShell and self.Radius==250 and "move_40mm_proj_loop2.wav"
 if motor then
  self.Motor=CreateSound(self,support..motor)
  if self.Motor then self.Motor:SetSoundLevel(85);self.Motor:PlayEx(.38,100)end
 end
end
function MISSILE:Control(cmd)
 self.Direction=K.ControlAngles(self:GetOwner(),self,cmd:GetViewAngles()):Forward()
 self:SetAngles(self.Direction:Angle())
 if not self.Boosted then
  if not cmd:KeyDown(IN_ATTACK) then
   self.BoostReady=true
  elseif self.BoostReady then
   self.Boosted=true
   self:SetNW2Float("GW4X_PredatorBoostAt",CurTime())
  end
 end
end
local function detonatePayload(self,tr,radius,amount,clip)
 local normal=tr.HitNormal
 local point=tr.HitPos+normal
 K.Blast(self,point,radius,amount,clip,true)
 -- AC-130 rounds and the Predator use only the supplied particle systems (105/40/25 mm, large missile blast).
 local predator=self.Definition.kind=="missile"
 local particle=self.HeavyShell and "105_explosion" or self.CannonShell and (self.Radius==250 and "40mm_explo" or "25_explo")
  or predator and "h_explo_small"
 if particle then
  ParticleEffect(particle,point,angle_zero)
  -- The Predator has no blast clip of its own (its BlastSound is false), so its impact plays here.
  if predator then K.PlayAt(support.."predator_missile_explosion.wav",point,140,100,1) end
  return
 end
 local effect=EffectData()
 effect:SetOrigin(point+normal*3)
 effect:SetNormal(normal)
 effect:SetScale(radius/250)
 effect:SetFlags(self.Definition.kind=="bomber" and 1 or 0)
 util.Effect("gw4x_support_blast",effect,true,true)
 -- Cluster bomblets and B-2 bombs add the AC-130's 40 mm blast and a harder shake on top of K.Blast's.
 if self.ClusterBomblet or self.Definition.kind=="bomber" then
  ParticleEffect("40mm_explo",point,angle_zero)
  util.ScreenShake(point,1.5,35,.7,radius*4)
 end
end

local function payloadImpact(self,tr)
 if self.Radius then
  detonatePayload(self,tr,self.Radius,self.Damage,self.BlastSound)
  if self.HeavyShell then
   K.PlayAt(support..("exp_105mm_crack_debris%d.wav"):format(math.random(3)),tr.HitPos,95,100,.4)
  end
  return
 end
 if IsValid(tr.Entity) and not tr.HitWorld then
  local info=DamageInfo()
  info:SetAttacker(self:GetOwner());info:SetInflictor(self)
  info:SetDamage(self.Damage);info:SetDamageType(DMG_BULLET)
  info:SetDamageForce(self.Direction*self.Damage*20);info:SetDamagePosition(tr.HitPos)
  tr.Entity:DispatchTraceAttack(info,tr,self.Direction)
 end
 local fx=EffectData()
 fx:SetOrigin(tr.HitPos);fx:SetStart(tr.StartPos);fx:SetNormal(tr.HitNormal)
 fx:SetEntity(tr.Entity);fx:SetSurfaceProp(tr.SurfaceProps);fx:SetDamageType(DMG_BULLET)
 util.Effect("Impact",fx,true,true)
end
local function bombPose(pitch,yaw,cluster)
 local pose=Angle(pitch,yaw,0)
 -- The compiled CBU-97 points along local +Y. The MK84 points along +X.
 if cluster then pose:RotateAroundAxis(pose:Up(),-90) end
 return pose
end

local clusterDebris={"cbu97_shell","cbu97_shell","cbu97_tail"}
local function openCluster(self,position)
 local direction,angles=self.Direction,self:GetAngles()
 local burst=EffectData()
 burst:SetOrigin(position)
 burst:SetScale(.35)
 burst:SetNormal(-direction)
 util.Effect("gw4x_support_blast",burst,true,true)
 for i,name in ipairs(clusterDebris) do
  local path=killstreakModel(name)
  if not path then continue end
  local prop=ents.Create("prop_physics")
  if not IsValid(prop) then continue end
  local shell=i<3
  local side=shell and angles:Forward()*(i==1 and 1 or -1) or -direction
  local offset=side*18
  prop:SetModel(path)
  prop:SetPos(position+offset)
  local pose=Angle(angles.p,angles.y,angles.r)
  if i==2 then pose:RotateAroundAxis(-angles:Right(),180) end
  prop:SetAngles(pose)
  prop:Spawn()
  -- 60% size, like the carrier, with its collision hulls scaled to match.
  prop:SetModelScale(.6,0)
  local hulls=IsValid(prop:GetPhysicsObject()) and prop:GetPhysicsObject():GetMeshConvexes()
  if hulls then
   for _,hull in ipairs(hulls) do for v,vertex in ipairs(hull) do hull[v]=vertex.pos*.6 end end
   prop:PhysicsInitMultiConvex(hulls)
   prop:SetMoveType(MOVETYPE_VPHYSICS)
   prop:SetSolid(SOLID_VPHYSICS)
  end
  prop:SetCollisionGroup(COLLISION_GROUP_WORLD)
  prop.GW4XClusterDebris=true
  prop:SetCustomCollisionCheck(true)
  prop.PhysgunDisabled=true
  local phys=prop:GetPhysicsObject()
  if IsValid(phys) then
   -- Heavy steel casing: real mass, no air drag, a gentler kick and slower tumble.
   phys:SetMass(shell and 120 or 60)
   phys:EnableDrag(false)
   phys:SetVelocity(direction*(shell and 135 or 55)+side*(shell and 150 or 170)+Vector(0,0,shell and 30 or 50))
   phys:AddAngleVelocity(Vector(50,65*i,25))
  end
  SafeRemoveEntityDelayed(prop,15)
 end
 for _,point in ipairs(self.Cluster.points) do
  local delta=point-position
  local aim=delta:LengthSqr()>4 and delta:GetNormalized() or direction
  launchPayload(self,position,aim,false,1250,self.Radius,self.Damage,self.BlastSound)
 end
 self:Remove()
end

function MISSILE:Think()
 if not IsValid(self:GetOwner()) then self:Remove();return end
 if self.FlightStartsAt then
  if CurTime()<self.FlightStartsAt then self:NextThink(self.FlightStartsAt);return true end
  self.Last,self.FlightStartsAt=CurTime(),nil
 end
 local predator=self.Definition.kind=="missile"
 if CurTime()>=self.Expires then
  if predator and util.IsInWorld(self:GetPos()) then K.Blast(self,self:GetPos(),self.Radius or 500,self.Damage or 200,self.BlastSound) end
  self:Remove();return
 end
 local now=CurTime();local dt=math.Clamp(now-self.Last,.001,.1);self.Last=now
 if self.Ballistic then
  -- Nose follows the velocity along the arc, with a slow spiral like a thrown football.
  local b,t=self.Ballistic,now-self.FallStart
  local velocity=b.velocity-Vector(0,0,b.gravity*t)
  local heading=velocity:LengthSqr()>1 and velocity:GetNormalized() or Angle(0,self.FallYaw,0):Forward()
  local pose=bombPose(heading:Angle().p,self.FallYaw,self.Cluster)
  pose:RotateAroundAxis(heading,t*120)
  self:SetAngles(pose)
  local point=b.origin+b.velocity*t-Vector(0,0,.5*b.gravity*t*t)
  local step=point-self:GetPos()
  if step:LengthSqr()>.01 then self.Direction,self.Speed=step:GetNormalized(),step:Length()/dt end
 end
 if self.Cluster and now>=self.Cluster.openAt then openCluster(self,self:GetPos());return end
 -- Players near the impact hear a 105/40 mm round whistle in over its last two seconds.
 if not self.Whistled and (self.HeavyShell or self.CannonShell and self.Radius==250) then
  local pos=self:GetPos()
  local ahead=K.AirTrace({start=pos,endpos=pos+self.Direction*self.Speed*2,mask=MASK_SOLID_BRUSHONLY},nil,K.ThroughWalls(self))
  if ahead.Hit and not ahead.AllSolid then
   self.Whistled=true
   K.PlayAt(support..(self.HeavyShell and "105mminair.wav" or "40mminair.wav"),ahead.HitPos,90,100,1)
  end
 end
  if self.Boosted then self.Speed=math.Approach(self.Speed,2800,dt*5500) end
 local pos=self:GetPos()
 local flight=self.FlightTrace
 flight.start,flight.endpos=pos,pos+self.Direction*self.Speed*dt
 -- A round launched outside the map traces a line: a hull still overlaps the shell's inner face after passing it.
 if self.FromOutside==nil then self.FromOutside=bit.band(util.PointContents(pos),CONTENTS_SOLID)~=0 end
 if self.FromOutside then
  -- Until it reaches open map space the round ignores the void and the map's shell: find where this step
  -- first enters the map (every 4 units) and trace on from there, or keep flying if it never does.
  local step=flight.endpos-pos
  local samples=math.max(1,math.ceil(step:Length()/4))
  local entry
  for i=0,samples do
   local point=pos+step*(i/samples)
   if bit.band(util.PointContents(point),CONTENTS_SOLID)==0 then entry=point break end
  end
  if not entry then self:SetPos(flight.endpos);self:NextThink(now);return true end
  flight.start=entry
 end
 local tr=K.AirTrace(flight,not self.FromOutside and not (self.CannonShell and not self.Radius),K.ThroughWalls(self))
 -- Still outside the map: keep flying.
 if tr.AllSolid then self:SetPos(flight.endpos);self:NextThink(now);return true end
 self:SetPos(tr.HitPos)
 if tr.Hit then
  if self.Cluster and not tr.HitSky then
   openCluster(self,tr.HitPos+tr.HitNormal*6)
   return
  end
  if not tr.HitSky and self.CannonShell then payloadImpact(self,tr)
  elseif not tr.HitSky then
   local clip=self.BlastSound
   if clip==nil then clip=support.."explo_distant02.wav" end
   detonatePayload(self,tr,self.Radius or 500,self.Damage or 200,clip)
  end
  self:Remove();return
 end
 self:NextThink(now);return true
end
scripted_ents.Register(MISSILE,"gw4x_streak_missile")

local AIR=vehicle({Type="anim",Base="base_anim",Spawnable=false,OnRemove=finish,OnTakeDamage=damage,SetupDataTables=setupAircraft})
function AIR:UpdateTransmitState()return TRANSMIT_ALWAYS end
local dropship="models/combine_dropship.mdl"
local helicopter="models/combine_helicopter.mdl"
local scanner="models/combine_scanner.mdl"
local aircraftModels={
 uav={"uav",scanner},
 counter_uav={"uav",scanner},
 care_package={"littlebird_bench",helicopter},
 sentry_gun={"littlebird_bench",helicopter},
 precision_airstrike={"f15",dropship},
 harrier_strike={"harrier",dropship},
 attack_helicopter={"cobra","models/gw4x/killstreaks/littlebird_armed.mdl"},
 pave_low={"pavelow",helicopter},
 stealth_bomber={"b2",dropship},
 chopper_gunner={"apache",helicopter},
 emergency_airdrop={"vehicle_ac130_low_mp",dropship},
 ac130={"vehicle_ac130_low_mp",dropship}
}
-- Spetsnaz, OpFor and Militia: Hind for the Attack Helicopter, Mi-28 for the Chopper Gunner.
local alternateAircraft={precision_airstrike="mig29",attack_helicopter="hind",chopper_gunner="mi28"}
local aircraftHealth={
 uav=650,counter_uav=650,harrier_strike=900,attack_helicopter=900,pave_low=2000,chopper_gunner=1450
}
local easternFaction={arab=true,ussr=true,militia=true}
local motors={
 crate="veh_littlebird_move_loop_v1res.wav",
 helicopter="veh_cobra_move_loop_v3res.wav",
 gunner="veh_cobra_move_loop_v3res.wav",
 airdrop="veh_ac130_dist_loop.wav",
 harrier="veh_harrier_move1.wav",
 strike="veh_mig29_flyby_short01_mp.wav",
 bomber="veh_b2_flyby_short1.wav",
 radar="veh_mig29_dist_loop.wav",
 jam="veh_mig29_dist_loop.wav"
}

local motorLevels={crate=119,helicopter=122,gunner=122,gunship=133,airdrop=127,
 harrier=126,strike=128,bomber=0,radar=121,jam=121} -- 0 = no falloff: the whole map hears the B-2
local airListeners=K.AllListeners

local function playMotor(self,clip,level,gain,pitch)
 if self.Motor then self.Motor:Stop() end
 self.MotorClip=clip
 self.Motor=CreateSound(self,clip,airListeners())
 if not self.Motor then return end
 self.MotorGain=gain
 self.Motor:SetSoundLevel(level)
 self.MotorPitch=pitch or 100
 self.Motor:PlayEx(gain,self.MotorPitch)
 self.MotorPeriod=math.max(1,SoundDuration(clip)*100/self.MotorPitch)
 self.MotorRefresh=CurTime()+self.MotorPeriod
end

function AIR:Initialize()
 local d=self.Definition or K.ByID.attack_helicopter
 local row=aircraftModels[d.id]
 local path=dropship
 if row then
  local owner=self:GetStreakOwner()
  local faction=IsValid(owner) and owner:GetNW2String("CoDHUD_Faction","") or ""
  local name=easternFaction[faction] and alternateAircraft[d.id] or row[1]
  path=killstreakModel(name,row[2])
 end
 initialize(self,path,aircraftHealth[d.id] or 1200)
 if d.kind=="nuke"then self.Expires=self.Expires+2 end
 self:SetCollisionBounds(Vector(-64,-64,-24),Vector(64,64,24))
 if d.kind=="bomber" then self:SetModelScale(2,0) end
 self.Anchor=self.Anchor or self:GetPos()
 if d.kind=="gunship" then
  self:SetCannonIndex(1)
  for index,gun in ipairs(K.AC130Guns) do self:SetNW2Int("GW4X_AC130Ammo"..index,gun.magazine) end
 end
 local waiting=self.Started>CurTime()
 self.WaitingForLaunch=waiting
 self:SetNoDraw(waiting)
 self:SetNW2Bool("GW4X_Airborne",not waiting)
 if d.kind=="strike" or d.kind=="bomber" or d.kind=="airdrop" or d.kind=="nuke" then
  self:SetSolid(SOLID_NONE)
 else
  local mins,maxs=self:GetModelBounds()
  self:SetSolid(SOLID_OBB)
  self:SetCollisionGroup(COLLISION_GROUP_NONE)
  self:SetCollisionBounds(mins,maxs)
  self:SetMaxHealth(self:Health())
  self:AddFlags(FL_AIMTARGET)
  self:SetNW2Bool("GW4X_AirTarget",not waiting)
  self.CanBeAirTarget=true
 end
 local motor=motors[d.kind]
 if d.id=="attack_helicopter" or d.id=="chopper_gunner" then
  if path:find("littlebird",1,true) then motor=motors.crate
  elseif path:find("hind",1,true) then motor="veh_hind_move_v3.wav" end
 end
 if d.id=="pave_low" then motor="veh_seaknight_move_v4.wav" end
 if d.kind=="strike" then
  self.FlybySound=support..("veh_mig29_flyby_short%02d_mp.wav"):format(math.random(1,3))
  motor=nil
 end
 local kind=K.IsCrateDrop(d) and "crate" or d.kind
 if kind=="crate" then motor=motors.crate end
 if motor then
  local gain=(kind=="radar" or kind=="jam") and .42 or .74
  local pitch=kind=="airdrop" and 91 or kind=="jam" and 108 or 100
  local audio={support..motor,motorLevels[kind],gain,pitch}
  if waiting then self.PendingMotor=audio else playMotor(self,unpack(audio)) end
 end
end

function AIR:DeployFlares(departing)
 if self.Definition.kind~="gunship" then return end
 local now=CurTime()
 if not departing and (now<(self.NextFlares or 0) or self.Departure) then return end
 self.NextFlares=now+1.6
 local origin=self:GetPos()-Vector(0,0,24)
 -- Every client draws the Angel of Death burst and plays its sound map-wide (cl_air_support).
 net.Start("GW4X_AC130Flares");net.WriteVector(origin);net.WriteNormal(self:GetForward());net.Broadcast()
 local decoy
 for _,missile in ipairs(ents.FindInSphere(origin,2200)) do
  local class=missile:GetClass()
  if (class:find("missile",1,true) or class:find("rocket",1,true))
   and isfunction(missile.GetTarget) and isfunction(missile.SetTarget) and missile:GetTarget()==self then
   if not IsValid(decoy) then
    decoy=ents.Create("info_target")
    if not IsValid(decoy) then break end
    decoy:SetPos(origin-self:GetForward()*200+Vector(0,0,-160));decoy:Spawn()
    self:DeleteOnRemove(decoy)
    SafeRemoveEntityDelayed(decoy,3)
   end
   missile:SetTarget(decoy)
  end
 end
end

-- The AC-130 has one use of flares. Spent by hand or by the first incoming enemy rocket, they draw off
-- every rocket coming at it, which bursts among the flares. The gunner's view flashes at the lower left.
function AIR:SpendFlares()
 if (self.FlaresLeft or 1)<=0 or self.Departure then return false end
 self.FlaresLeft=0
 self:DeployFlares(true)
 for ent,track in pairs(self.Incoming or {}) do track.decoyed=CurTime() end
 local owner=self:GetStreakOwner()
 if IsValid(owner) then net.Start("GW4X_AC130Warning");net.WriteBool(true);net.Send(owner) end
 return true
end
-- Enemy rockets heading for the gunship (weapon bases lock on by themselves: IsVehicle above). A new one sounds
-- the gunner's missile alarm and, while there are flares, sets them off.
function AIR:WatchMissiles(now)
 if now<(self.NextMissileScan or 0) then return end
 local dt=now-(self.LastMissileScan or now)
 self.NextMissileScan,self.LastMissileScan=now+.1,now
 local pos,owner=self:GetPos(),self:GetStreakOwner()
 local incoming=self.Incoming or {}
 self.Incoming=incoming
 for _,ent in ipairs(ents.FindInSphere(pos,5000)) do
  if ent~=self and not ent.GW4XKillstreak and not ent:IsPlayer() and not ent:IsNPC() and not ent:IsWeapon()
   and ent:GetMoveType()~=MOVETYPE_NONE then
   local shooter=ent:GetOwner()
   if not (IsValid(shooter) and shooter:IsPlayer()) then shooter=ent.Owner end
   local track=incoming[ent]
   if track then
    local to=pos-ent:GetPos()
    if track.decoyed and (to:Length()<1600 or now-track.decoyed>.8) then
     -- Drawn into the flares: it bursts there, short of the aircraft.
     local effect=EffectData();effect:SetOrigin(ent:GetPos());util.Effect("Explosion",effect)
     incoming[ent]=nil;ent:Remove()
    else track.last=ent:GetPos() end
   elseif IsValid(shooter) and shooter:IsPlayer() and IsValid(owner) and CoDHUD.Factions.Relation(shooter,owner)=="enemy" then
    local seen=self.Moving and self.Moving[ent]
    self.Moving=self.Moving or setmetatable({},{__mode="k"})
    self.Moving[ent]=ent:GetPos()
    local velocity=ent:GetVelocity()
    if velocity:LengthSqr()<160000 and seen and dt>0 then velocity=(ent:GetPos()-seen)/dt end
    local to=pos-ent:GetPos()
    if velocity:LengthSqr()>=160000 and velocity:GetNormalized():Dot(to:GetNormalized())>.85 then
     incoming[ent]={last=ent:GetPos()}
     net.Start("GW4X_AC130Warning");net.WriteBool(false);net.Send(owner)
     self:SpendFlares()
    end
   end
  end
 end
 for ent in pairs(incoming) do if not IsValid(ent) then incoming[ent]=nil end end
end

launchPayload=function(air,origin,direction,rocket,speed,radius,amount,blast,shell,heavy,cluster,fallTime)
 local bomb=ents.Create("gw4x_streak_missile")
 if not IsValid(bomb) then return end
 bomb:SetOwner(K.OwnerOf(air));bomb:SetPos(origin);bomb:SetAngles(direction:Angle())
 bomb.Launcher,bomb.Definition=air,air.Definition
 bomb.GW4XKillstreak=true
 bomb.GW4XFromCarePackage=air.GW4XFromCarePackage
 bomb:SetNW2String("GW4X_Reward",air.Definition.id)
 bomb.Direction,bomb.Speed=direction,speed
 bomb.PayloadRocket,bomb.CannonShell,bomb.HeavyShell=rocket,shell,heavy
 bomb.Cluster,bomb.ClusterBomblet=cluster,air.Cluster~=nil
 if cluster or fallTime then
  bomb.FallStart=CurTime()
  bomb.FallFinish=cluster and cluster.openAt or bomb.FallStart+fallTime
  -- Ballistic drop: the bomb leaves level with the aircraft's forward momentum, then gravity bends it
  -- nose-down along its arc. Gravity is solved so it still reaches the same point at the same time.
  local time=bomb.FallFinish-bomb.FallStart
  local finish=origin+direction*speed*time
  if cluster and air.Run and air.Run.direction then finish=finish+air.Run.direction*math.min(260,(air.Run.speed or 0)*.25) end
  bomb.Ballistic={origin=origin,velocity=Vector((finish.x-origin.x)/time,(finish.y-origin.y)/time,0),
   gravity=2*math.max(origin.z-finish.z,8)/(time*time)}
  bomb.FallYaw=bomb.Ballistic.velocity:Length2DSqr()>1 and bomb.Ballistic.velocity:Angle().y or air:GetAngles().y
  bomb:SetAngles(bombPose(0,bomb.FallYaw,cluster))
 end
 bomb.Damage,bomb.Radius,bomb.BlastSound=amount,radius,blast
 if bomb.ClusterBomblet then
  bomb:SetNW2Int("GW4X_StreakTracer",3)
 elseif K.IsCrewed(air.Definition) then
  bomb:SetNW2Int("GW4X_StreakTracer",shell and 1 or 2)
 end
 bomb:Spawn()
 bomb.Expires=CurTime()+8
 if rocket then air:EmitSound(support..("weap_57mm_rocket_fire%d.wav"):format(math.random(3)),96,100,.75,CHAN_AUTO,0,0,K.AllListeners())end
end

local function dropCluster(air,run,harrier)
 local count=harrier and 7 or run.dropCount
 local points,owner={},air:GetStreakOwner()
 for i=0,count-1 do
  local offset=Lerp(i/(count-1),run.firstDrop or 0,run.lastDrop or 0)
  if harrier then offset=(i-3)*math.min(165,(i<3 and run.before or run.after)*.24) end
  local point=air.Ground+run.direction*offset
  if harrier then point=point+run.bearing:Right()*(i%2-.5)*(run.compact and 20 or 95) end
  points[#points+1]=K.GroundAtXY(owner,point.x,point.y,air:GetPos().z) or point
 end
 local start=air:GetPos()-Vector(0,0,run.compact and 12 or 52)
 local center=points[math.ceil(#points*.5)]
 local openZ=math.min(start.z-12,math.max(air.Ground.z+40,start.z-165))
 local delta=Vector(center.x,center.y,openZ)-start
 local direction=delta:LengthSqr()>1 and delta:GetNormalized() or Vector(0,0,-1)
 local travel=850*math.Clamp(delta:Length()/850,.07,.45)
 local duration=1.15
 local speed=travel/duration
 local cluster={points=points,openAt=CurTime()+duration}
 launchPayload(air,start,direction,false,speed,300,harrier and 160 or 100,
  support..(harrier and "exp_grenade_distant01mn.wav" or "explo_distant03.wav"),false,false,cluster)
end

local function releasePayload(air,targetPoint,rocket,radius,amount,lateral)
 local origin=air:GetPos()-Vector(0,0,air.Run and air.Run.compact and 16 or 64)+(lateral or vector_origin)
 local direction=targetPoint and (targetPoint-origin):GetNormalized() or Vector(0,0,-1)
 local blast=rocket and "exp_grenade_distant01mn.wav"
  or air.Definition.kind=="bomber" and "explo_distant05.wav"
  or "explo_distant03.wav"
 local speed=rocket and 1850 or 1250
 local distance=targetPoint and origin:Distance(targetPoint)
 if distance then speed=math.max(speed,distance/4.5) end
 local fallTime
 if air.Definition.kind=="bomber" and distance and distance>0 then
  fallTime=math.max(1.35,distance/speed)
  speed=distance/fallTime
 end
 launchPayload(air,origin,direction,rocket,speed,radius,amount,support..blast,nil,nil,nil,fallTime)
end

function AIR:Control(cmd,state)
 local owner=self:GetStreakOwner()
 if not IsValid(owner) or not owner:IsPlayer() then return end
 local input=K.CrewInput
 local aim=K.ControlAngles(owner,self,cmd:GetViewAngles())
 local fire=owner:IsBot() and cmd:KeyDown(IN_ATTACK) or bit.band(state.input or 0,input.fire)~=0
 if K.IsChopperGunner(self.Definition) then
  self.GunnerAim=aim
  if fire and not self.Departure then self:FireGunnerCannon(aim) end
  return
 end
 if not fire then return end
 local now=CurTime()
 self:UpdateCannonReloads(now)
 local cannon=self:GetCannonIndex()
 local readyKey="GW4X_AC130Ready"..cannon
 if now<self:GetNW2Float(readyKey,0) then return end
 local gun=K.AC130Guns[cannon]
 local ammoKey="GW4X_AC130Ammo"..cannon
 local ammunition=self:GetNW2Int(ammoKey,gun.magazine)
 if ammunition<=0 then return end
 local direction=aim:Forward()
 local eye=K.GunshipEye(self)
 -- Zero the offset muzzles against the sights. Each projectile traces its own path in flight.
 local far=eye+direction*32768
 local trace=K.AirTrace({start=eye,endpos=far,filter={self,owner},mask=MASK_SHOT},nil,true)
 local aimPoint=trace.Hit and not trace.HitSky and not trace.AllSolid and trace.HitPos or far
 local muzzle=eye-aim:Up()*20-aim:Right()*36
 local blast=gun.blastVariants and gun.blast:format(math.random(gun.blastVariants)) or gun.blast
 launchPayload(self,muzzle,(aimPoint-muzzle):GetNormalized(),false,gun.speed,gun.radius,gun.damage,support..blast,true,cannon==1)
 self:EmitSound(support..gun.outside:format(math.random(3)),108,100,.7,CHAN_AUTO,0,0,K.AllListeners())
 ammunition=ammunition-1
 self:SetNW2Int(ammoKey,ammunition)
 local reloading=ammunition==0
 self:SetNW2Float(readyKey,now+(reloading and gun.reloadTime or gun.interval))
 if reloading then self:SetNW2Float("GW4X_AC130Reload"..cannon,now+gun.reloadTime) end
 net.Start("GW4X_AC130Fire",true);net.WriteUInt(cannon,2);net.WriteBool(reloading);net.Send(owner)
end

function AIR:UpdateCannonReloads(now)
 for index,gun in ipairs(K.AC130Guns) do
  local key="GW4X_AC130Reload"..index
  local reloadAt=self:GetNW2Float(key,0)
  if reloadAt>0 and now>=reloadAt then
   self:SetNW2Int("GW4X_AC130Ammo"..index,gun.magazine)
   self:SetNW2Float(key,0)
  end
 end
end

local gunnerListeners=RecipientFilter()
function AIR:FireGunnerCannon(aim)
 local now=CurTime()
 if now<self.NextShot then return end
 local gun=K.ChopperGun
 local origin=K.AircraftGunPivot(self)
 local direction=aim:Forward()
 launchPayload(self,origin+direction*24,direction,false,gun.speed,gun.radius,gun.damage,support.."exp_grenade_distant01mn.wav",true)
 gunnerListeners:RemoveAllPlayers()
 gunnerListeners:AddPAS(origin)
 gunnerListeners:RemovePlayer(self:GetStreakOwner())
 self:EmitSound(support.."weap_20mm_chopgunner_player.wav",94,100,.48,CHAN_WEAPON,0,1,gunnerListeners)
 net.Start("GW4X_AC130Fire",true)
 net.WriteUInt(0,2);net.WriteBool(false);net.Send(self:GetStreakOwner())
 self.NextShot=now+gun.interval
end

local function trackTurret(self,aim)
 local last=self.TurretTarget
 if last and math.abs(math.AngleDifference(last.y,aim.y))<.6 and math.abs(last.p-aim.p)<.6 then return end
 self.TurretTarget=aim
 self:SetNW2Angle("GW4X_AircraftAim",aim)
end

local function helicopterPose(bearing,age,pitch)
 return Angle(pitch+math.sin(age*3.2)*.8,bearing.y,bearing.r+math.sin(age*2.4)*1.6)
end

local function steerHelicopter(self,now,age,wish,yaw,speed)
 local dt=math.Clamp(now-(self.LastSteerAt or now-.025),.001,.075)
 self.LastSteerAt=now
 local angles=self:GetAngles()
 local moving=wish:LengthSqr()>0
 local patrol=self.Definition.kind=="helicopter"
 local responsiveness=patrol and 1.65 or 2.4
 local velocity=LerpVector(1-math.exp(-dt*(moving and responsiveness or 1.8)),self.FlightVelocity or vector_origin,wish*speed)
 if velocity:LengthSqr()>1 then
  local start=self:GetPos()
  local trace=K.TraceHelicopter(start,start+velocity*dt,self.CompactFlight)
  if trace.StartSolid or not util.IsInWorld(trace.HitPos) then
   velocity=vector_origin
  else
   self:SetPos(trace.HitPos)
   if trace.Hit then
    velocity=velocity-trace.HitNormal*math.min(0,velocity:Dot(trace.HitNormal))
    velocity.z=0
   end
  end
 end
 self.FlightVelocity=velocity
 local body=Angle(0,moving and math.ApproachAngle(angles.y,yaw,(patrol and 47 or 70)*dt) or angles.y,0)
 local pitch=velocity:Dot(body:Forward())*17/speed+math.sin(age*2.7)*.65
 local roll=velocity:Dot(body:Right())*20/speed+math.sin(age*2)*1.2
 local bank=1-math.exp(-dt*4)
 self:SetAngles(Angle(Lerp(bank,angles.p,pitch),body.y,Lerp(bank,angles.r,roll)))
end

local function flyPatrol(self,now,age)
 local route,index=self.PatrolRoute,self.PatrolIndex
 local pos=self:GetPos()
 if pos:DistToSqr(route[index])<=(self.CompactFlight and 24 or 210)^2 then
  index=index%#route+1
  self.PatrolIndex=index
  self.GunnerEntering=nil
 end
 local delta=route[index]-pos
 local heavy=self.Definition.id=="pave_low"
 local gunner=K.IsChopperGunner(self.Definition)
 local speed=self.CompactFlight and (gunner and 220 or 150) or heavy and 350
  or self.GunnerEntering and 820 or gunner and 260 or 325
 local distance=delta:Length()
 local throttle=math.Clamp(distance/(self.CompactFlight and 100 or 375),.30,1)
 local heading=delta:Angle()
 local weave=math.sin(age*(gunner and 1.48 or .65))*math.min(1,distance/(self.CompactFlight and 64 or 450))
 local scaled=gunner and .14 or .16
 local wish=delta:GetNormalized()+heading:Right()*weave*scaled
 -- Steer clear of other helicopters on patrol, harder the closer they are.
 local clearance=self.CompactFlight and 150 or 900
 for _,other in ipairs(ents.FindByClass("gw4x_streak_aircraft")) do
  if other~=self and other.PatrolRoute then
   local away=pos-other:GetPos()
   local gap=away:Length()
   if gap>1 and gap<clearance then wish=wish+away/gap*(1-gap/clearance)*2 end
  end
 end
 wish=wish:GetNormalized()
 steerHelicopter(self,now,age,wish*throttle,wish:Angle().y,speed)
end

-- The Chopper Gunner flies its slow octagon around the map (K.HelicopterPatrolRoute) instead of chasing players.
local function flyGunner(self,now,age)
 trackTurret(self,self.GunnerAim or self:GetAngles())
 flyPatrol(self,now,age)
end

local function sweepHarrier(self,run,age)
 local progress=math.Clamp(age/run.duration,0,1)
 self:SetPos(LerpVector(progress,run.start,run.finish))
 self:SetAngles(Angle(-2*math.sin(progress*math.pi),run.bearing.y,4*math.sin(progress*math.pi*2)))
 if not run.clusterDropped and age>=run.firstShot then
  run.clusterDropped=true
  dropCluster(self,run,true)
 end
 if age>=run.duration then
  self:Remove()
 end
end

local function flyCarePackage(self,run,age)
 if not run.hung then run.hung=true;K.HangCarePackage(self) end
 if age<run.cross then
  self:SetPos(LerpVector(age/run.cross,run.start,run.center))
  self:SetAngles(run.bearing)
  return
 end
 if not run.dropped then
  run.dropped=true
  K.DropCarePackage(self,run.center)
  if self.Motor then self.Motor:ChangePitch(88,.2) end
 end
 if age<run.departAt then
  self:SetPos(run.center)
  local turn=math.Clamp((age-run.turnAt)/(run.departAt-run.turnAt),0,1)
  local eased=turn*turn*(3-2*turn)
  local yaw=LerpAngle(eased,run.bearing,run.exitBearing).y
  local bank=math.sin(turn*math.pi)^2
  self:SetAngles(Angle(0,yaw,-15*bank))
  return
 end
 if not run.departed then
  run.departed=true
  if self.Motor then self.Motor:ChangePitch(111,.28) end
 end
 local progress=math.Clamp((age-run.departAt)/(run.duration-run.departAt),0,1)
 local acceleration=.24
 local travel=(progress<acceleration and progress*progress/(2*acceleration)
  or progress-acceleration/2)/(1-acceleration/2)
 self:SetPos(LerpVector(travel,run.center,run.finish))
 self:SetAngles(Angle(5*math.sin(math.pi*progress),run.exitBearing.y,0))
end

local function flyBombingPass(self,run,age)
 if self.FlybySound then
  self:EmitSound(self.FlybySound,motorLevels.strike,100,.9,CHAN_STATIC,0,1,airListeners())
  self.FlybySound=nil
 end
 self:SetPos(LerpVector(math.Clamp(age/run.duration,0,1),run.start,run.finish))
 local heavy=self.Definition.kind=="bomber"
 -- A light map-wide rumble as it comes over the target: the B-2 shakes more, and longer, than the jets.
 if not run.shook and age>=run.before/run.speed-(heavy and 1.5 or .5) then
  run.shook=true
  util.ScreenShake(self:GetPos(),heavy and 2 or .8,heavy and 30 or 40,heavy and 4 or 1.5,32768,true)
 end
 local drops=run.dropCount
 self:SetAngles(Angle(-2*math.sin(age/run.duration*math.pi),run.bearing.y,run.bank or 0))
 if not heavy then
  if not run.clusterDropped and age>=run.before/run.speed then
   run.clusterDropped=true
   dropCluster(self,run,false)
  end
  if age>=run.duration then self:Remove() end
  return
 end
 local dropped=run.shots or 0
 -- Bombs keep some of the bomber's forward speed, so each one is released ahead of its impact point.
 local lead=run.speed*.35*math.Clamp((self:GetPos().z-self.Ground.z)/1250,1.35,4.5)
 while dropped<drops do
  local offset=Lerp(dropped/(drops-1),run.firstDrop,run.lastDrop)
  if age<(run.before+offset-lead)/run.speed then break end
  local point=self.Ground+run.direction*offset
  -- Two weapon bays: the left bay drops, then the right one a moment later, alternating down the run.
  for bay=-1,1,2 do
   timer.Simple(bay==1 and .2 or 0,function()
    if not IsValid(self) then return end
    local target=point+run.bearing:Right()*bay*140
    releasePayload(self,K.GroundAtXY(self:GetStreakOwner(),target.x,target.y,self:GetPos().z) or target,false,520,250,
     self:GetRight()*bay*90*self:GetModelScale())
   end)
  end
  dropped=dropped+1
 end
 run.shots=dropped
 if age>=run.duration then self:Remove() end
end

local function flyAirdrop(self,run,age)
 local progress=math.Clamp(age/run.duration,0,1)
 self:SetPos(LerpVector(progress,run.start,run.finish))
 self:SetAngles(Angle(-3*math.sin(progress*math.pi),run.bearing.y,0))
 local dropped=run.shots or 0
 while dropped<4 do
  local offset=Lerp(dropped/3,run.firstDrop,run.lastDrop)
  if age<(run.before+offset)/run.speed then break end
  local p=run.center+run.direction*offset
  K.DropCarePackage(self,p)
  dropped=dropped+1
 end
 run.shots=dropped
 if progress>=1 then self:Remove() end
end

function AIR:BeginDeparture()
 if self.Departure or self.GW4XDestroyed then return end
 local from,angles=self:GetPos(),self:GetAngles()
 local guard=self.GuardRun
 local climb=guard and guard.center or from
 if self.Definition.kind=="helicopter" or K.IsChopperGunner(self.Definition) then
  local trace=K.TraceHelicopter(from,from+Vector(0,0,420),self.CompactFlight)
  if not trace.StartSolid and util.IsInWorld(trace.HitPos) then climb=trace.HitPos end
 end
 local destination=guard and guard.finish or K.FlightExit(climb,angles.y)
 local delta=destination-climb
 local yaw=delta:LengthSqr()>1 and delta:Angle().y or angles.y
 local turn=math.abs(math.AngleDifference(yaw,angles.y))
 local duration=math.Clamp(delta:Length()/1250,2.5,8)
 self.Departure={from=from,climb=climb,destination=destination,angles=angles,yaw=yaw,
  started=CurTime(),climbTime=climb:DistToSqr(from)>1 and 2.1 or 0,turnTime=math.max(.6,turn/100),duration=duration}
 local owner=self:GetStreakOwner()
 if K.IsCrewed(self.Definition) and IsValid(owner) then K.EndControl(owner,self,true) end
 if self.Definition.kind=="harrier" then
  if self.HoverAt then self:SetNW2Bool("GW4X_HarrierVTOL",false) end
  if self.Motor then self.Motor:FadeOut(.35) end
  self:EmitSound(support.."veh_harrier_flyaway_short1.wav",motorLevels.harrier,100,.7,CHAN_STATIC,0,1,airListeners())
 end
end

local function flyOut(self,now)
 local flight=self.Departure
 local elapsed=now-flight.started
 local t=math.Clamp((elapsed-flight.climbTime)/flight.duration,0,1)
 local turning=math.Clamp(elapsed/flight.turnTime,0,1)
 local climbFraction=flight.climbTime>0 and math.Clamp(elapsed/flight.climbTime,0,1) or 1
 local pos=LerpVector(climbFraction,flight.from,flight.climb)
 if elapsed>=flight.climbTime then
  pos=LerpVector(flight.climbTime>0 and t*t or t,flight.climb,flight.destination)
 end
 self:SetPos(pos)
 -- The AC-130 keeps its orbit bank as it leaves; everything else levels out.
 local roll=self.Definition.kind=="gunship" and flight.angles.r or 0
 self:SetAngles(LerpAngle(turning,flight.angles,Angle(-10*(1-climbFraction),flight.yaw,roll)))
 -- The AC-130 pops its flares 1 s after the crew's time runs out or they leave.
 if self.Definition.kind=="gunship" and not flight.flared and elapsed>=1 then
  flight.flared=true
  self:DeployFlares(true)
 end
 if self.Definition.kind=="gunship" and not flight.faded and elapsed>=flight.climbTime+flight.duration-.85 then
  flight.faded=true
  if self.Motor then self.Motor:FadeOut(.65) end
  self:EmitSound(support.."veh_ac130_ext_dist1_fade.wav",motorLevels.gunship,100,.65,CHAN_STATIC,0,1,airListeners())
 end
 if t>=1 then self:Remove();return end
 self:NextThink(now);return true
end

local burstProfiles={
 attack_helicopter={count=6,interval=.15,pause=1},
 pave_low={count=12,interval=.085,pause=.48},
 harrier_strike={count=6,interval=.12,pause=.68}
}

local function attackTargets(self,now,center,range,damage)
 local muzzle=K.AircraftGunPivot(self)
 local victim=self.Target
 if IsValid(victim) and (victim:Health()<=0 or victim:IsPlayer() and not victim:Alive()) then
  self.Target=nil
  self.NextTarget=math.max(self.NextTarget or 0,now+.85)
  victim=nil
 end
 if not eligible(self,victim) or not inTargetArea(self,victim,range,center) then
  if now<(self.NextTarget or 0) then return end
  victim=target(self,range,center,nil,muzzle)
  self.Target,self.NextTarget=victim,now+.2
  if not IsValid(victim) then return end
 end
 if not canSee(self,victim,muzzle) then self.Target=nil;return end
 local aim=(victim:WorldSpaceCenter()-muzzle):GetNormalized()
 self.GuardAim=LerpAngle(.32,self.GuardAim or self:GetAngles(),aim:Angle())
 if self.Definition.id~="pave_low" then trackTurret(self,self.GuardAim) end
 if now>=self.NextShot and self.GuardAim:Forward():Dot(aim)>.996 then
  shoot(self,aim,damage,muzzle)
  local profile=burstProfiles[self.Definition.id]
  local shots=(self.BurstShots or 0)+1
  self.NextShot=now+(shots<profile.count and profile.interval or profile.pause)
  self.BurstShots=shots%profile.count
  if not IsValid(victim) or victim:Health()<=0 or victim:IsPlayer() and not victim:Alive() then
   self.Target=nil
   self.NextTarget=now+.85
  end
 end
end

hook.Add("ShouldCollide","GW4X.ClusterDebris.WorldOnly",function(a,b)
 if a.GW4XClusterDebris then return b:IsWorld() end
 if b.GW4XClusterDebris then return a:IsWorld() end
end)

function AIR:BeginCrash()
 local now=CurTime()
 -- Going down: the Harrier's engine spins down; the Attack Helicopter and Chopper Gunner sound damaged.
 local id=self.Definition.id
 local clip=self.Definition.kind=="harrier" and "helicopter_spindown_stream1.wav"
  or (id=="attack_helicopter" or id=="chopper_gunner") and ("veh_helicopter_damaged%d.wav"):format(math.random(4))
 if clip then self:EmitSound(support..clip,100,100,1,CHAN_STATIC,0,0,airListeners()) end
 self.Crash={start=now,angles=self:GetAngles(),drift=self:GetForward()*180}
 self:SetNW2Float("GW4X_HeliCrashAt",now)
 self:SetNW2Bool("GW4X_AirTarget",false)
 self:SetSolid(SOLID_NONE)
 finish(self)
end

function AIR:Think()
 local d=self.Definition;local now=CurTime();local owner=self:GetStreakOwner()
 if not IsValid(owner) or not K.Enabled() then self:Remove();return end
 if self.Crash then
  local crash=self.Crash
  local age=now-crash.start
  local previous=self:GetPos()
  local dt=math.Clamp(now-(crash.last or crash.start),.001,.06)
  local position=previous+(crash.drift-Vector(0,0,125+age*440))*dt
  local trace=util.TraceLine({start=previous,endpos=position,mask=MASK_SOLID_BRUSHONLY})
  if trace.Hit or age>=3.4 or not util.IsInWorld(position) then
   K.Blast(self,trace.Hit and trace.HitPos or previous,190,0,support.."expl_heli_crash_big1.wav")
   self:Remove()
   return
  end
  crash.last=now
  self:SetPos(position)
  self:SetAngles(Angle(Lerp(math.min(age*1.6,1),crash.angles.p,49),crash.angles.y+age*(100+age*22),crash.angles.r+math.sin(age*4)*28))
  self:NextThink(now)
  return true
 end
 -- The round-ending timer owns the nuke. Its final Think may run before the timer.
 if d.kind=="nuke"then self:NextThink(now+1);return true end
 if now>=self.Expires and not self.Departure then
  if K.IsCrewed(d) or K.IsGuardAircraft(d) or self.PatrolRoute or self.Orbit then self:BeginDeparture()
  else self:Remove();return end
 end
 if self.Departure then return flyOut(self,now) end
 if now<self.Started then self:NextThink(math.min(self.Started,now+.1));return true end
 if self.WaitingForLaunch then
  self.WaitingForLaunch=nil
  self:SetNoDraw(false)
  self:SetNW2Bool("GW4X_Airborne",true)
  if self.CanBeAirTarget then self:SetNW2Bool("GW4X_AirTarget",true) end
 end
 if self.PendingMotor then playMotor(self,unpack(self.PendingMotor));self.PendingMotor=nil end
 if self.Motor and now>=self.MotorRefresh then
  if d.kind~="strike" and d.kind~="bomber" then
   self.Motor:Stop();self.Motor:PlayEx(self.MotorGain or .55,self.MotorPitch or 100)
  end
  self.MotorRefresh=now+self.MotorPeriod
 end
 local age=now-self.Started
 if d.kind=="gunship" then self:UpdateCannonReloads(now);if SERVER then self:WatchMissiles(now) end end
 if K.IsChopperGunner(d) then
  flyGunner(self,now,age)
  self:NextThink(now);return true
 end
 if self.Orbit then
  local pos,angles=K.OrbitAt(self.Orbit,age)
  self:SetPos(pos);self:SetAngles(angles)
  self:NextThink(now);return true
 end
 if self.FallbackAirdrop then
  local dropped=self.AirdropCount or 0
  while dropped<4 and age>=(dropped+1)*.45 do
   dropped=dropped+1
   K.DropCarePackage(self,self.FallbackAirdrop[dropped])
  end
  self.AirdropCount=dropped
  if dropped==4 then self:Remove();return end
  self:NextThink(self.Started+(dropped+1)*.45);return true
 end
 if self.Run then
  if d.kind=="harrier" then
   sweepHarrier(self,self.Run,age)
  elseif K.IsCrateDrop(d) then
   flyCarePackage(self,self.Run,age)
  elseif d.kind=="airdrop" then
   flyAirdrop(self,self.Run,age)
  else
   flyBombingPass(self,self.Run,age)
  end
  if IsValid(self) then self:NextThink(now);return true end
  return
 end
 if self.ApproachRun then
  local run=self.ApproachRun
  local progress=math.Clamp(age/run.duration,0,1)
  self:SetPos(LerpVector(1-(1-progress)^2,run.start,run.center))
  self:SetAngles(Angle(-9*math.sin(progress*math.pi),run.bearing.y,0))
  if progress>=1 then
   self.ApproachRun=nil
   self.HoverAt=now
   self:SetNW2Bool("GW4X_HarrierVTOL",true)
   self:SetNW2Bool("GW4X_StopWingTrail",true)
   self.Expires=now+d.duration
  end
  self:NextThink(now);return true
 end
 if K.IsGuardAircraft(d) then
  local hover=support.."veh_harrier_idle1.wav"
  if self.MotorClip~=hover then playMotor(self,hover,motorLevels.harrier,.65) end
  local run=self.GuardRun
  if run then
   local phase=(now-(self.HoverAt or self.Started))*.51
   local radius=math.min(195,run.before*.38,run.after*.38)*(run.compact and .42 or 1)
   local blend=math.min(1,phase*1.65)
   local offset=(run.bearing:Right()*(math.sin(phase)*radius)
    +run.direction*((1-math.cos(phase*2))*radius*.28)+Vector(0,0,(1-math.cos(phase))*6))*blend
   local position=run.center+offset
   local trace=K.TraceHelicopter(self:GetPos(),position,run.compact,true)
   if not trace.StartSolid and util.IsInWorld(trace.HitPos) then self:SetPos(trace.HitPos) end
   self:SetAngles(Angle(math.sin(phase*2)*4,run.bearing.y+math.sin(phase)*12,-math.cos(phase)*6))
  end
  attackTargets(self,now,self.Ground or self:GetPos(),1500,24)
  self:NextThink(now);return true
 end
 if self.PatrolRoute then
  flyPatrol(self,now,age)
  -- The Attack Helicopter and Pave Low fly in for 3 s before they start engaging.
  if age>=3 then attackTargets(self,now,self:GetPos(),d.id=="pave_low" and 4500 or 5500,d.id=="pave_low" and 45 or 24) end
  self:NextThink(now);return true
 end
 self:NextThink(now+.1);return true
end
scripted_ents.Register(AIR,"gw4x_streak_aircraft")

local CRATE={Type="anim",Base="base_anim",Spawnable=false,SetupDataTables=setupOwner}
function CRATE:UpdateTransmitState() return TRANSMIT_ALWAYS end
local crateRewards={
 {"ammo",17,12},{"uav",17,12},{"counter_uav",15,16},{"sentry_gun",12,16},
 {"predator_missile",12,14},{"precision_airstrike",11,10},{"harrier_strike",7,5},
 {"attack_helicopter",7,5},{"pave_low",5,3},{"stealth_bomber",5,3},
 {"chopper_gunner",3,2},{"ac130",3,2},{"emp",1,0}
}
local function rollCrateReward(airdrop)
 local weight=airdrop and 3 or 2
 local roll=math.random(airdrop and 100 or 115)
 for _,entry in ipairs(crateRewards) do
  roll=roll-entry[weight]
  if roll<=0 then return entry[1] end
 end
end

local crateFactions={rangers=true,taskforce141=true,seals=true,ussr=true,arab=true,militia=true}
function CRATE:Initialize()
 self:SetModel(killstreakModel("care_crate","models/props_junk/wood_crate001a.mdl"))
 local owner=self:GetStreakOwner()
 local faction=IsValid(owner) and owner:GetNW2String("CoDHUD_Faction","")
 if crateFactions[faction] then
  for index,name in ipairs(self:GetMaterials()) do
   if name:find("mtl_plastic_case_dummy",1,true) then
    self:SetSubMaterial(index-1,"models/gw4x/killstreaks/mc/faction_128_"..faction.."_crate")
    break
   end
  end
 end
 self:PhysicsInit(SOLID_VPHYSICS);self:SetMoveType(MOVETYPE_VPHYSICS);self:SetSolid(SOLID_VPHYSICS)
 self:SetUseType(SIMPLE_USE);self.Expires=CurTime()+120
 local phys=self:GetPhysicsObject();if IsValid(phys)then phys:SetMass(phys:GetMass()*1.5);phys:Wake()end
 self.SentryDrop=self.Definition and self.Definition.kind=="sentry"
 self.Reward=self.SentryDrop and "sentry_gun" or rollCrateReward(self.Definition and self.Definition.kind=="airdrop")
 self:SetNW2String("GW4X_CrateReward",self.Reward)
end
function CRATE:PhysicsCollide(data)
 local now=CurTime()
 if data.Speed<60 or now<(self.NextImpact or 0) then return end
 self.NextImpact=now+.12
 -- Every hard contact knocks; the first landing carries furthest, later bumps scale with speed.
 self:EmitSound(support..("bullet_imp_crate0%d.wav"):format(math.random(4)),self.Landed and 72 or 80,math.random(84,92),math.Clamp(data.Speed/400,.25,1))
 self.Landed=true
end

local function settleCrate(crate,now)
 local phys=crate:GetPhysicsObject()
 if not IsValid(phys) or not phys:IsMotionEnabled() then return true end
 if phys:GetVelocity():LengthSqr()>24^2 or phys:GetAngleVelocity():LengthSqr()>35^2 then
  crate.RestingSince=nil
  return false
 end

 local mins,maxs=crate:WorldSpaceAABB()
 local halfX,halfY=(maxs.x-mins.x)*.35,(maxs.y-mins.y)*.35
 local center=Vector((mins.x+maxs.x)*.5,(mins.y+maxs.y)*.5,mins.z)
 local hit=util.TraceHull({start=center+Vector(0,0,4),endpos=center-Vector(0,0,10),
  mins=Vector(-halfX,-halfY,0),maxs=Vector(halfX,halfY,1),mask=MASK_SOLID,filter=crate})
 local support=hit.Entity
 if not hit.Hit or hit.StartSolid or hit.HitNormal.z<.55
  or IsValid(support) and (support:IsPlayer() or support:IsNPC() or support:IsNextBot()) then
  crate.RestingSince=nil
  return false
 end
 crate.RestingSince=crate.RestingSince or now
 if now-crate.RestingSince<.22 then return false end
 phys:EnableMotion(false)
 return true
end

local function canClaim(crate,ply)
 return IsValid(ply) and ply:IsPlayer() and ply:Alive() and not ply:InVehicle() and ply:KeyDown(IN_USE)
  and not ply.GW4XEquipmentSession and not IsValid(ply:GetNW2Entity("GW4X_StreakView"))
  and ply:GetPos():DistToSqr(crate:GetPos())<=120^2 and ply:GetEyeTrace().Entity==crate
end

function CRATE:Use(ply)
 if IsValid(self.Claimant) or not canClaim(self,ply) or K.ClaimedCrate(ply) then return end
 local now=CurTime()
 self.Claimant=ply
 self.ClaimEnds=now+(ply==self:GetStreakOwner() and 2 or 4)
 ply.GW4XClaimCrate=self
 self.ClaimWeapon=ply:GetActiveWeapon()
 ply:SetActiveWeapon(NULL)
 ply:SetNW2Angle("GW4X_ClaimView",ply:EyeAngles())
 self:SetNW2Float("GW4X_ClaimStarted",now)
 self:SetNW2Float("GW4X_ClaimEnds",self.ClaimEnds)
 self:SetNW2Entity("GW4X_Claimant",ply)
 ply:SetNW2Entity("GW4X_ClaimCrate",self)
 self:NextThink(now)
end

function CRATE:StopClaim()
 local ply,weapon=self.Claimant,self.ClaimWeapon
 self.Claimant,self.ClaimWeapon=nil,nil
 if IsValid(self) then self:SetNW2Entity("GW4X_Claimant",NULL) end
 if not IsValid(ply) or ply.GW4XClaimCrate~=self then return end
 ply.GW4XClaimCrate=nil
 ply:SetNW2Entity("GW4X_ClaimCrate",NULL)
 if ply:Alive() and IsValid(weapon) and weapon:GetOwner()==ply and not IsValid(ply:GetActiveWeapon()) then
  ply:SelectWeapon(weapon:GetClass())
 end
end

function CRATE:OnRemove()
 self:StopClaim()
end

hook.Add("PlayerDeath","GW4X.Crate.CancelCapture",function(ply)
 local crate=ply.GW4XClaimCrate
 if IsValid(crate) then crate:StopClaim() end
end)

local function claimReward(crate,ply)
 if crate.Reward~="ammo" then return K.Give(ply,crate.Reward,not crate.SentryDrop,nil,crate.SentryDrop) end
 for _,wep in ipairs(ply:GetWeapons()) do
  if wep:GetMaxClip1()>0 and wep:GetPrimaryAmmoType()>=0 then
   ply:GiveAmmo(wep:GetMaxClip1()*3,wep:GetPrimaryAmmoType(),true)
  end
 end
 return true
end

function CRATE:Think()
 local now=CurTime()
 if now>=self.Expires then self:Remove();return end
 if not self.Settled then self.Settled=settleCrate(self,now) end
 local ply=self.Claimant
 if ply then
  if not canClaim(self,ply) then
   self:StopClaim()
  elseif now>=self.ClaimEnds then
   if claimReward(self,ply) then
    local owner=self:GetStreakOwner()
    if IsValid(owner) and owner~=ply and CoDHUD.AwardCombatMedal then
     local relation=CoDHUD.Factions.Relation(ply,owner)
     if relation=="enemy" then CoDHUD.AwardCombatMedal(ply,"hijacker");hook.Run("GW4XCrateHijacked",ply)
     elseif relation=="friendly" then CoDHUD.AwardCombatMedal(owner,"sharepackage") end
    end
    self:Remove()
    return
   end
   self:StopClaim()
  end
 end
 self:NextThink(now+((self.Claimant or not self.Settled) and .08 or .25));return true
end
scripted_ents.Register(CRATE,"gw4x_streak_crate")
