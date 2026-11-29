local K,VO=GW4X.Killstreaks,GW4X.Battlechatter
if K.Shutdown then K.Shutdown()end
K.Remote,K.Effects={},{}
local lives,queues=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"})
util.AddNetworkString("GW4X_StreakUse");util.AddNetworkString("GW4X_StreakNotice");util.AddNetworkString("GW4X_AirspaceCrowded")
util.AddNetworkString("GW4X_StreakFeed");util.AddNetworkString("GW4X_AC130Flares");util.AddNetworkString("GW4X_AC130Warning")
for _,event in ipairs({"GW4X_AirSupportTarget","GW4X_AirSupportConfirm","GW4X_AirSupportResult","GW4X_AC130Fire","GW4X_AC130Input","GW4X_AC130Cycle","GW4X_UAVContacts","GW4X_StreakCallScore","GW4X_SentryPlacement","GW4X_EMPPulse"}) do
 util.AddNetworkString(event)
end
local targetPending=setmetatable({},{__mode="k"})
local carePending=setmetatable({},{__mode="k"})
local sentryPlacement=setmetatable({},{__mode="k"})
local requestSerial=0
local factions={"rangers","taskforce141","seals","ussr","arab","militia"}
for _,bank in pairs(VO.KillstreakSounds)do for _,row in pairs(bank)do for _,clips in pairs(row)do for _,path in ipairs(clips)do resource.AddFile("sound/"..path)end end end end
for _,bank in pairs(VO.Sounds)do for _,path in ipairs(bank.sentry_deploy or {})do resource.AddFile("sound/"..path)end end
local function friendly(a,b)
 if a==b then return true end
 return CoDHUD.Factions.Relation(a,b)=="friendly"
end
hook.Add("MWC_IW4_LockTargets","GW4X.Killstreak.AirTargets",function(ply,targets)
 for _,aircraft in ipairs(ents.FindByClass("gw4x_streak_aircraft")) do
  local owner=aircraft:GetStreakOwner()
  if aircraft:GetNW2Bool("GW4X_AirTarget",false) and aircraft:Health()>0
   and IsValid(owner) and not friendly(owner,ply) then
   targets[#targets+1]=aircraft
  end
 end
end)
-- The sky camera's place and scale let a streak view outside the map draw the 3D skybox (cl_killstreaks.lua).
local function skyCamera()
 local cam=ents.FindByClass("sky_camera")[1]
 SetGlobal2Vector("GW4X_SkyCamera",IsValid(cam) and cam:GetPos() or vector_origin)
 SetGlobal2Int("GW4X_SkyScale",IsValid(cam) and (tonumber(cam:GetKeyValues().scale) or 16) or 0)
end
hook.Add("InitPostEntity","GW4X.Killstreak.SkyCamera",skyCamera)
hook.Add("PostCleanupMap","GW4X.Killstreak.SkyCamera",skyCamera)
local function sendFeed(code, recipients, name, duration)
 if #recipients==0 then return end
 local format=K.FeedFormats[code]
 net.Start("GW4X_StreakFeed")
 net.WriteUInt(code,4)
 if format[2] then net.WriteString(name) end
 if format[3] then net.WriteUInt(duration,8) end
 net.Send(recipients)
end

local function announceDeployment(owner,d)
 local row=K.FeedMessage[d.id]
 if not row then return end
 local team,enemy={},{}
 for _,ply in ipairs(player.GetAll()) do
  if ply:IsBot() then continue end
  if row.enemy and not friendly(owner,ply) then
   enemy[#enemy+1]=ply
  else
   team[#team+1]=ply
  end
 end
 sendFeed(row.call,team,owner:Nick(),d.duration)
 if row.enemy then sendFeed(row.enemy,enemy,nil,d.duration) end
end

function VO.AnnounceKillstreak(owner,definition,achieved,kills)
 for _,ply in ipairs(achieved and {owner}or player.GetAll())do
  local faction=ply:GetNW2String("CoDHUD_Faction","rangers")
  local phase=achieved and "achieve"or friendly(owner,ply)and "use"or"enemy"
  local factionSounds=VO.KillstreakSounds[faction]
  local row=factionSounds and factionSounds[definition.id]
  local clips=row and row[phase]
  if achieved or clips and #clips>0 then
   net.Start("GW4X_StreakNotice");net.WriteUInt(definition.index,4)
   net.WriteUInt(table.KeyFromValue(factions,faction)or 1,3);net.WriteUInt(phase=="achieve"and 0 or phase=="use"and 1 or 2,2)
   net.WriteUInt(clips and #clips>1 and math.random(0,1) or 0,1)
   if achieved then net.WriteUInt(math.Clamp(kills or 0,0,255),8) end
   net.Send(ply)
  end
 end
end
local function sync(ply)
 local list=queues[ply]or {};local ids={}
 for _,reward in ipairs(list)do ids[#ids+1]=reward.id end
 ply:SetNW2String("GW4X_StreakQueue",table.concat(ids,","))
end
function K.Give(ply,id,care,kills,recovered,savedSentry)
 local d=K.ByID[id]
 if not IsValid(ply) or not ply:IsPlayer() or not d then return false end
 local list=queues[ply]or {};if #list>=10 then return false end
 table.insert(list,1,{id=id,care=care,placeable=id=="sentry_gun" and (care or recovered),savedSentry=savedSentry})
 queues[ply]=list;sync(ply)
 if not recovered then
  VO.AnnounceKillstreak(ply,d,true,care and 0 or kills);hook.Run("GW4XKillstreakEarned",ply,id)
 end
 return true
end
local function putAwayControlUnit(ply,unit,after)
 if unit then return GW4X.LoadoutActions.FinishControlUnit(ply,unit,after) end
end

function K.EndControl(ply,entity,removing)
 local state=K.Remote[ply]
 if not state or entity and entity~=state.entity then return end
 K.Remote[ply]=nil
 if IsValid(ply)then
  ply:SetNW2Entity("GW4X_StreakView",NULL)
  ply:SetNW2Float("GW4X_StreakEntryAt",0)
  ply:SetNW2Float("GW4X_AC130ExitSince",0)
  if state.releaseFreeze then ply:Freeze(false)end
  if ply:Alive() then
   ply:SetEyeAngles(state.eye)
   putAwayControlUnit(ply,state.controlUnit)
  elseif not CoDHUD_RoundEnding and not ply.GW4XPostMatch and (not GW4X.Rules or GW4X.Rules.CanRespawn(ply)) then
   -- Killed while flying it: respawn now that the killstreak is over.
   timer.Simple(0,function() if IsValid(ply) and not ply:Alive() and not K.Remote[ply] then ply:Spawn() end end)
  end
 end
 if not removing and IsValid(state.entity) and K.IsCrewed(state.entity.Definition) and state.entity.BeginDeparture then
  state.entity:BeginDeparture()
 end
end
function K.BeginControl(ply,entity,angle)
 if not IsValid(ply) or not ply:IsPlayer() or not IsValid(entity) or K.Remote[ply] or K.OwnerOf(entity)~=ply then return false end
 local kind=entity.Definition.kind
 local frozen=kind~="missile" and not K.IsCrewed(entity.Definition)
 local state={entity=entity,eye=ply:EyeAngles(),releaseFreeze=frozen and not ply:IsFrozen()}
 K.Remote[ply]=state
 if (kind=="missile" or K.IsCrewed(entity.Definition)) and not ply:IsBot() then
  state.entryAt=CurTime()+K.CrewEntryFade
  ply:SetNW2Float("GW4X_StreakEntryAt",state.entryAt)
 end
 entity:SetNW2Angle("GW4X_ControlBase",ply:EyeAngles());entity:SetNW2Angle("GW4X_ControlView",angle)
 ply:SetNW2Entity("GW4X_StreakView",entity)
 if kind=="missile" then
  entity.BoostReady=not ply:KeyDown(IN_ATTACK)
  entity.FlightStartsAt=state.entryAt
 elseif K.IsCrewed(entity.Definition) then
  local initial=K.ControlAngles(ply,entity,angle)
  if state.entryAt then state.entryAngle=initial else ply:SetEyeAngles(initial) end
 elseif frozen then
  ply:Freeze(true)
 end
 return true
end
local deployingCall
local function entity(class,ply,d,pos,care,delay)
 local ent=ents.Create(class)
 if not IsValid(ent)then return end
 ent.GW4XCall=deployingCall
 if ent.SetStreakOwner then ent:SetStreakOwner(ply) else ent:SetOwner(ply) end
 ent:SetPos(pos);ent:SetNW2String("GW4X_Reward",d.id)
 ent.GW4XKillstreak=true;ent.GW4XFromCarePackage=care;ent.Definition=d;ent.Anchor=pos
 if delay and delay>0 then ent.LaunchAt=CurTime()+delay end
 ent:Spawn()
 return ent
end
local function addEffect(ply,name,duration,source,expiryNotice)
 K.Effects[#K.Effects+1]={owner=ply,name=name,expires=CurTime()+duration,source=source,expiryNotice=expiryNotice}
end
-- Keep the crate's collision hull above the floor even on compact maps.
local crateFloorClearance=23
-- The Little Bird carries its crate slung below it; the contents stay hidden until release.
function K.HangCarePackage(aircraft)
 local crate=entity("gw4x_streak_crate",aircraft:GetStreakOwner(),aircraft.Definition,
  aircraft:GetPos()-Vector(0,0,44),aircraft.GW4XFromCarePackage)
 if not IsValid(crate) then return end
 local phys=crate:GetPhysicsObject();if IsValid(phys) then phys:EnableMotion(false) end
 crate:SetNW2Bool("GW4X_CrateHanging",true)
 -- Its top hangs a little under the Little Bird's skids (the model's lowest point), clear of the cabin.
 local skids=aircraft:GetModelBounds().z*aircraft:GetModelScale()
 local _,crateTop=crate:GetModelBounds()
 aircraft.HungDrop=skids-crateTop.z*crate:GetModelScale()-6
 crate:SetParent(aircraft);crate:SetLocalPos(Vector(0,0,aircraft.HungDrop));crate:SetLocalAngles(angle_zero)
 aircraft:DeleteOnRemove(crate);aircraft.HungCrate=crate
end
function K.DropCarePackage(aircraft,point)
 local height=aircraft.FallbackAirdrop and point.z or math.max(point.z+(aircraft.HungDrop or -44),aircraft.Ground.z+crateFloorClearance)
 local crate=aircraft.HungCrate
 if IsValid(crate) then
  aircraft.HungCrate=nil;aircraft:DontDeleteOnRemove(crate)
  local angles=crate:GetAngles()
  crate:SetParent(NULL);crate:SetPos(Vector(point.x,point.y,height));crate:SetAngles(angles)
  crate:SetNW2Bool("GW4X_CrateHanging",false);crate.Settled=nil;crate.Expires=CurTime()+120
  local phys=crate:GetPhysicsObject();if IsValid(phys) then phys:EnableMotion(true);phys:Wake() end
 else
  crate=entity("gw4x_streak_crate",aircraft:GetStreakOwner(),aircraft.Definition,
   Vector(point.x,point.y,height),aircraft.GW4XFromCarePackage)
 end
 if IsValid(crate) and IsValid(aircraft.GW4XDropMarker) then
  aircraft.GW4XMarkerDrops=(aircraft.GW4XMarkerDrops or 0)+1
  if aircraft.GW4XMarkerDrops>=(aircraft.Definition.kind=="airdrop" and 4 or 1) then
   aircraft.GW4XDropMarker:Remove()
  end
 end
 return crate
end

local flybyInterval=1.3
local callScore={uav=100,counter_uav=100,sentry_gun=150,predator_missile=150,
 precision_airstrike=200,harrier_strike=200,attack_helicopter=200,emergency_airdrop=250,
 pave_low=300,stealth_bomber=300,chopper_gunner=350,ac130=350,emp=500,tactical_nuke=100}

local function launchBombingPass(ply,d,point,care,heading)
 local precision=d.kind=="strike"
 local yaw=heading or ply:EyeAngles().y
 local height=precision and 850 or 2000 -- jets fly at the Little Bird's height
 local lead=K.Flyover(point,yaw,height,heading~=nil,true)
 if not lead then return end
 local span=lead.before+lead.after
 local speed=precision and math.min(8500,span/.48) or math.Clamp(span/d.duration,1150,2500)
 if not precision and (lead.compact or span<1600) then speed=math.min(speed,span/1.5) end
 local aircraft={}
 for index=1,precision and 3 or 1 do
  local offset=precision and (index-2)*math.min(150,span*.045) or 0
  local aim=offset~=0 and point+lead.bearing:Right()*offset or point
  local alternate=offset~=0 and K.Flyover(aim,yaw,height,heading~=nil,true)
  local lane=table.Copy(alternate or lead)
  if not alternate then aim=point end
  lane.bank=alternate and (index-2)*5 or nil
  local jet=entity("gw4x_streak_aircraft",ply,d,lane.start,care,(index-1)*flybyInterval)
  if not IsValid(jet) then
   for _,spawned in ipairs(aircraft) do spawned:Remove() end
   return
  end
  aircraft[#aircraft+1]=jet
  lane.duration=(lane.before+lane.after)/speed
  lane.firstDrop=-math.min(370,lane.before*.9)
  lane.lastDrop=math.min(370,lane.after*.9)
  lane.dropCount=3
  if not precision then
   lane.firstDrop=-lane.before+math.min(64,lane.before*.1)
   lane.lastDrop=lane.after-math.min(64,lane.after*.1)
   lane.dropCount=1+math.ceil((lane.lastDrop-lane.firstDrop)/720)
  end
  lane.speed=speed
  jet.Run,jet.Ground=lane,aim
  jet.Expires=jet.Started+lane.duration+1
  -- The B-2 model spans 2050 units; scale it so its wingspan covers 60 degrees (a third) of the sky overhead.
  if not precision then jet:SetModelScale(math.max(1,(lane.center.z-point.z)*1.155/2050),0) end
  jet:SetAngles(lane.bearing)
 end
 return aircraft[1]
end

local function launchHarriers(ply,d,point,care,heading)
 local lead=K.Flyover(point,heading or ply:EyeAngles().y,780,heading~=nil,true)
 if not lead then return end
 local span=lead.before+lead.after
 local speed=math.max(2550,span/9)
 if lead.compact or span<2000 then speed=math.min(speed,span/1.05) end
 local aircraft={}
 for index=1,3 do
  local run=table.Copy(lead)
  -- In line: the 2nd follows the 1st at the Precision Airstrike jets' spacing; the 3rd, which stays to guard
  -- the area, follows a little further back.
  local jet=entity("gw4x_streak_aircraft",ply,d,run.start,care,({0,flybyInterval,flybyInterval*2.4})[index])
  if not IsValid(jet) then
   for _,spawned in ipairs(aircraft) do spawned:Remove() end
   return
  end
  aircraft[#aircraft+1]=jet
  jet.Ground=point
  jet:SetAngles(run.bearing)
  if index==3 then
   run.duration=math.max(1.5,run.before/1250)
   jet.ApproachRun,jet.GuardRun=run,run
  else
   run.duration=(run.before+run.after)/speed
   run.firstShot=math.max(0,run.before/speed-.65)
   jet.Run=run
   jet.Expires=jet.Started+run.duration+1
  end
 end
 return aircraft[1]
end

function K.Deploy(ply,d,care,selectedPoint,placeable,heading,savedSentry)
 if not IsValid(ply) or not ply:IsPlayer() or not d then return false end
 deployingCall={} -- every aircraft of this call shares it, so a three-jet Harrier Strike counts once
 local point=selectedPoint or K.AimPoint(ply);local ent
 local drop=K.IsCrateDrop(d) and not placeable
 if d.kind=="sentry" and placeable then
  local origin,heading,valid=K.SentrySpot(ply)
  if not valid then return false end
  ent=entity("gw4x_streak_sentry",ply,d,origin,care)
  if not IsValid(ent) then return false end
  ent:SetAngles(heading)
  if savedSentry then
   ent:SetHealth(savedSentry.health)
   ent.Expires=CurTime()+savedSentry.remaining
  end
 elseif d.kind=="harrier" then
  ent=launchHarriers(ply,d,point,care,heading)
  if not IsValid(ent) then return false end
 elseif d.kind=="strike" or d.kind=="bomber" then
  ent=launchBombingPass(ply,d,point,care,heading)
  if not IsValid(ent) then return false end
 elseif drop then
  local run=K.Flyover(point,ply:EyeAngles().y,850)
  if run then
   ent=entity("gw4x_streak_aircraft",ply,d,run.start,care)
   if not IsValid(ent) then return false end
   -- Little Bird speeds (in and out) are 10% under the earlier 340/950 and 480/1260.
   run.cross=math.Clamp(run.before/(run.compact and 306 or 855),1.2,7)
   run.turnAt=run.cross+.22
   run.departAt=run.turnAt+(run.compact and .95 or 1.6) -- 20% faster than the original 1.15/1.9 s
   run.finish,run.exitBearing=K.CareDeparture(run)
   run.duration=run.departAt+math.Clamp(run.finish:Distance(run.center)/(run.compact and 432 or 1134),.6,6)
   ent.Run,ent.Ground=run,point
   ent:SetAngles(run.bearing)
   ent.Expires=CurTime()+run.duration+.1
  else
   ent=entity("gw4x_streak_crate",ply,d,point+Vector(0,0,crateFloorClearance),care)
   if not IsValid(ent) then return false end
  end
 elseif d.kind=="helicopter" or K.IsChopperGunner(d) then
  local route,entry,compact=K.HelicopterPatrolRoute(ply,d)
  if not route then return false end
  ent=entity("gw4x_streak_aircraft",ply,d,route[entry],care)
  if not IsValid(ent) then return false end
  ent.PatrolRoute,ent.PatrolIndex,ent.CompactFlight=route,entry+1,compact
  if compact then
   ent:SetModelScale(.5,0)
   local mins,maxs=ent:GetModelBounds()
   ent:SetCollisionBounds(mins*.5,maxs*.5)
  end
  ent:SetAngles((route[entry+1]-route[entry]):Angle())
  if K.IsChopperGunner(d) then
   ent.GunnerEntering=true
   local view=(route[entry+1]-K.GunshipEye(ent)):Angle()
   view.p=40
   if not K.BeginControl(ply,ent,view) then ent:Remove();return false end
   ent.Expires=(K.Remote[ply].entryAt or ent.Started)+d.duration
   ent:SetNW2Float("GW4X_SupportEnds",ent.Expires)
  end
 elseif d.kind=="airdrop" then
  local run=K.Flyover(point,ply:EyeAngles().y,1350)
  if run then
   ent=entity("gw4x_streak_aircraft",ply,d,run.start,care)
   if not IsValid(ent) then return false end
   run.firstDrop=-math.min(330,run.before*.75)
   run.lastDrop=math.min(330,run.after*.75)
   local releaseSpeed=(run.lastDrop-run.firstDrop)/.8
   run.speed=math.min(releaseSpeed,math.Clamp((run.before+run.after)/4.2,400,2400))
   run.duration=(run.before+run.after)/run.speed
   ent.Run,ent.Ground=run,point
   if run.compact then ent:SetModelScale(.35,0) end
   ent:SetAngles(run.bearing)
   ent.Expires=ent.Started+run.duration+.25
  else
   ent=entity("gw4x_streak_aircraft",ply,d,point,care)
   if not IsValid(ent) then return false end
   ent:SetNoDraw(true)
   ent:SetNW2Bool("GW4X_Airborne",false)
   if ent.Motor then ent.Motor:Stop();ent.Motor=nil end
   ent.FallbackAirdrop={}
   local direction=Angle(0,ply:EyeAngles().y,0):Forward()
   for i=1,4 do
    local offset=point+direction*((i-2.5)*52)
    local ground=K.GroundAtXY(ply,offset.x,offset.y) or point
    ent.FallbackAirdrop[i]=K.AirPoint(ground+Vector(0,0,crateFloorClearance),320)
   end
  end
 elseif d.kind=="nuke"then
  if K.NukeAt then return false end
  ent=entity("gw4x_streak_aircraft",ply,d,ply:GetPos(),care)
  if not IsValid(ent)then return false end
  ent:SetNoDraw(true);K.NukeAt=CurTime()+10;SetGlobalFloat("GW4X_NukeAt",K.NukeAt)
  timer.Create("GW4X.Killstreak.Nuke",10,1,function()
   K.NukeAt=nil;SetGlobalFloat("GW4X_NukeAt",0)
   if not IsValid(ent)or not IsValid(ply)then return end
   SetGlobalFloat("GW4X_NukeBlastAt",CurTime())
   local faction=ply:GetNW2String("CoDHUD_Faction","")
   for _,target in ipairs(player.GetAll())do
    if target:Alive()then local damage=DamageInfo();damage:SetDamage(100000);damage:SetAttacker(ply);damage:SetInflictor(ent);damage:SetDamageType(DMG_BLAST);target:TakeDamageInfo(damage)end
   end
   hook.Run("GW4XEndRoundForFaction",faction);if IsValid(ent)then ent:Remove()end
  end)
 elseif d.kind=="emp"then
  local boundsMin,boundsMax=game.GetWorld():GetModelBounds()
  local center=(boundsMin+boundsMax)*.5
  -- The pulse spreads 3000 units above the ground, kept under the sky ceiling.
  local airspace=K.MapAirspace(ply)
  local ground=K.GroundAtXY(ply,center.x,center.y)
  center.z=ground and ground.z+3000 or ply:EyePos().z
  if airspace then center.z=math.min(center.z,airspace.center.z) end
  local diameter=Vector(boundsMax.x-boundsMin.x,boundsMax.y-boundsMin.y,0):Length()
  net.Start("GW4X_EMPPulse")
  net.WriteVector(center);net.WriteFloat(diameter*.54)
  net.Broadcast()
  addEffect(ply,"emp",d.duration);addEffect(ply,"jam",d.duration)
  for _,class in ipairs({"gw4x_streak_aircraft","gw4x_streak_sentry","gw4x_streak_missile","gw4x_streak_crate"}) do
   for _,other in ipairs(ents.FindByClass(class)) do
    local owner=K.OwnerOf(other)
    if IsValid(owner) and not friendly(ply,owner) then
     if other.Definition and other.Definition.kind=="nuke" then
      timer.Remove("GW4X.Killstreak.Nuke")
      K.NukeAt=nil
      SetGlobalFloat("GW4X_NukeAt",0)
     end
     local fx=EffectData()
     fx:SetOrigin(other:WorldSpaceCenter())
     util.Effect("gw4x_emp_arc",fx)
     other:Remove()
    end
   end
  end
  local electronics={tactical_insertion=true,c4=true,claymore=true}
  for _,equipment in ipairs(ents.FindByClass("gw4x_equipment_projectile")) do
   local owner=equipment.GW4XThrower
   if IsValid(owner) and not friendly(ply,owner) and electronics[equipment:GetEquipmentKind()] then
    local fx=EffectData()
    fx:SetOrigin(equipment:WorldSpaceCenter())
    util.Effect("gw4x_emp_arc",fx)
    equipment:Remove()
   end
  end
 else
  local class=d.kind=="missile"and "gw4x_streak_missile"or"gw4x_streak_aircraft"
  local origin,orbit,bearing
  if d.kind=="missile" or d.kind=="radar" or d.kind=="jam" or K.IsCrewed(d) then
   local airspace=K.MapAirspace(ply)
   if d.kind~="missile" then
    orbit=table.Copy(K.IsCrewed(d) and airspace.gunship or airspace.uav)
    if d.kind=="gunship" then orbit.bank=-15 end -- banked into the circle, left wing towards the centre
    if d.kind=="jam" then
     orbit.phaseOffset=math.pi
     orbit.direction=-1
    end
    origin,bearing=K.OrbitAt(orbit,0)
   elseif airspace.outside then
    -- Over the middle of the map, 4000 above its ceiling.
    origin=K.ClampCoord(airspace.center+Vector(0,0,4000))
   else origin=airspace.predator end
  else
   origin=K.AirPoint(point+Vector(0,0,32),1000)
  end
  ent=entity(class,ply,d,origin,care);if not IsValid(ent)then return false end
  ent.Ground=point;ent.Orbit=orbit;ent:SetAngles(bearing or Angle(0,ply:EyeAngles().y,0))
  if d.kind=="gunship" then ent:SetNW2Vector("GW4X_OrbitFocus",Vector(orbit.center.x,orbit.center.y,K.MapAirspace(ply).ground)) end
  if d.kind=="radar" or d.kind=="jam" then
   -- MW2 flies the UAV 3000-5000 up and 5000-7000 out (about 7200 away): scale it to look that size here.
   local away=math.sqrt(orbit.radius^2+(orbit.center.z-K.MapAirspace(ply).ground)^2)
   local scale=math.Clamp(away/7200,.1,4)
   ent:SetModelScale(scale,0)
   -- Its speed follows its size, so a scaled-down UAV doesn't race round its circuit (60 s a lap at most).
   orbit.period=math.min(orbit.period/scale,60)
  end
  if d.kind=="radar"then
   addEffect(ply,"uav",d.duration,ent,K.FeedMessage.uav.expiry)
  elseif d.kind=="jam" then
   addEffect(ply,"jam",d.duration,ent,K.FeedMessage.counter_uav.expiry)
  end
  if d.kind=="missile" or K.IsCrewed(d) then
   local view=(point-(K.IsCrewed(d) and K.GunshipEye(ent) or origin)):Angle()
   if d.kind=="missile" then
    view=Angle(80,ply:EyeAngles().y,0)
    ent.Direction=view:Forward()
    ent:SetAngles(view)
    ent.Expires=CurTime()+math.max(d.duration,(origin.z-ply:GetPos().z)/ent.Speed+3)
   end
   if not K.BeginControl(ply,ent,view)then ent:Remove();return false end
   if K.IsCrewed(d) then ent.Expires=(K.Remote[ply].entryAt or ent.Started)+d.duration end
   ent:SetNW2Float("GW4X_SupportEnds",ent.Expires)
  end
 end
 local actions=GW4X.LoadoutActions
 local session=ply.GW4XEquipmentSession
 if not ply:IsBot() and actions and actions.BeginRadioCall and K.UsesRadioTrigger(d) and not (session and session.radio) then
  actions.BeginRadioCall(ply)
 end
 local score=not placeable and callScore[d.id]
 if score then
  net.Start("GW4X_StreakCallScore");net.WriteUInt(score,9);net.Send(ply)
 end
 -- A sentry announces once, when it is first planted: not on its Little Bird drop, not when re-planted.
 if not savedSentry and not (d.kind=="sentry" and drop) then
  announceDeployment(ply,d)
  VO.AnnounceKillstreak(ply,d,false)
  if GW4X.Callsign and GW4X.Callsign.Announce then GW4X.Callsign.Announce(ply,d.name)end
 end
 if not savedSentry and not (d.kind=="sentry" and drop) then hook.Run("GW4XKillstreakUsed",ply,d.id,ent) end
 return true,ent
end
local function canCall(ply,unit)
 if not K.Enabled()or not ply:Alive()or ply:InVehicle()or CoDHUD_RoundStarting or CoDHUD_RoundEnding
  or K.ClaimedCrate(ply) then return false end
 if ply:GetNW2Bool("IW4LastStand",false) then return false end
 local session=ply.GW4XEquipmentSession
 return K.Remote[ply]==nil and not IsValid(carePending[ply]) and (not unit or session==unit)
  and not (session and (session.careMarker or (session.radio or session.controlUnit) and session~=unit))
end

-- Aircraft allowed in the air at once. Attack Helicopter and Precision Airstrike: one per team, two in all.
local airspaceLimits={ac130=1,chopper_gunner=1,pave_low=1,harrier_strike=1,stealth_bomber=1,attack_helicopter=2,precision_airstrike=2}
local function airspaceCrowded(ply,d)
 local limit=airspaceLimits[d.id]
 if not limit then return false end
 local calls,total,team={},0,0
 for _,ent in ipairs(ents.FindByClass("gw4x_streak_aircraft")) do
  if ent.GW4XCall and not calls[ent.GW4XCall] and ent.Definition and ent.Definition.id==d.id then
   calls[ent.GW4XCall]=true;total=total+1
   local owner=K.OwnerOf(ent)
   if IsValid(owner) and friendly(ply,owner) then team=team+1 end
  end
 end
 if total<limit and (limit==1 or team==0) then return false end
 if not ply:IsBot() then net.Start("GW4X_AirspaceCrowded");net.Send(ply) end
 return true
end

local function deployReward(ply,list,reward,d,point,heading)
 if queues[ply]~=list or not table.KeyFromValue(list,reward) or airspaceCrowded(ply,d) then return false end
 local deployed,transport=K.Deploy(ply,d,reward.care,point,reward.placeable,heading,reward.savedSentry)
 if not deployed then return false end
 local index=table.KeyFromValue(list,reward)
 if index then table.remove(list,index) end
 sync(ply)
 return true,transport
end

local function useReward(ply,list,reward,d,point,heading)
 if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply,true) end
 return deployReward(ply,list,reward,d,point,heading)
end

local function equipCareMarker(ply,list,reward,d)
 local actions=GW4X.LoadoutActions
 if not actions or not actions.BeginCareMarker then return false end
 actions.Cancel(ply,true)
 return actions.BeginCareMarker(ply,function(marker)
  if not K.Enabled() or CoDHUD_RoundStarting or CoDHUD_RoundEnding or K.Effect(ply,"emp") then return false end
  carePending[ply]=marker
  marker.GW4XMarkerOnReady=function(point)
   if carePending[ply]~=marker then return false end
   carePending[ply]=nil
   if not IsValid(ply) or not K.Enabled() or CoDHUD_RoundStarting or CoDHUD_RoundEnding or K.Effect(ply,"emp") then return false end
   local deployed,transport=deployReward(ply,list,reward,d,point)
   if deployed then
    if IsValid(transport) and transport:GetClass()=="gw4x_streak_aircraft" then
     transport.GW4XDropMarker=marker
     transport:CallOnRemove("GW4X.DropMarker",function() if IsValid(marker) then marker:Remove() end end)
     marker.GW4XMarkerExpires=math.max(marker.GW4XMarkerExpires or CurTime(),transport.Expires+1)
     marker:SetSmokeUntil(marker.GW4XMarkerExpires)
    else marker:Remove() end
    return true
   end
   ply:ChatPrint(d.name.." needs a clear drop zone.")
   return false
  end
  return true
 end,d.kind=="sentry")
end
local function clearPlacement(ply)
 sentryPlacement[ply]=nil
 if not IsValid(ply) then return end
 ply:SetNW2Bool("GW4X_SentryPlacing",false)
 local session=ply.GW4XEquipmentSession
 if session and session.sentryCarry then GW4X.LoadoutActions.Cancel(ply,true) end
end
local function startPlacement(ply,list,reward)
 local actions=GW4X.LoadoutActions
 if actions then actions.Cancel(ply,true) end
 sentryPlacement[ply]={list=list,reward=reward,retry=0}
 ply:SetNW2Bool("GW4X_SentryPlacing",true)
 if actions and actions.BeginSentryCarry and not actions.BeginSentryCarry(ply) then
  clearPlacement(ply)
  return false
 end
 return true
end
function K.RecoverSentry(ply,care,saved)
 if sentryPlacement[ply] or not canCall(ply) or ply.GW4XEquipmentSession then return false end
 if not K.Give(ply,"sentry_gun",care,nil,true,saved) then return false end
 local list=queues[ply]
 if startPlacement(ply,list,list[1]) then return true end
 table.remove(list,1);sync(ply)
 return false
end
K.CancelSentryPlacement=clearPlacement
net.Receive("GW4X_SentryPlacement",function(length,ply)
 if length~=1 or not IsValid(ply) then return end
 local placement=sentryPlacement[ply]
 if not placement then return end
 if not net.ReadBool() then
  if not placement.reward.savedSentry then clearPlacement(ply) end
  return
 end
 local now=CurTime()
 if not canCall(ply) or K.Effect(ply,"emp") or now<placement.retry then return end
 placement.retry=now+.15
 if deployReward(ply,placement.list,placement.reward,K.ByID.sentry_gun) then clearPlacement(ply) end
end)

local function closeTarget(ply,pending)
 targetPending[ply]=nil
 putAwayControlUnit(ply,pending.controlUnit)
end

local function sendTargetResult(ply,serial,result)
 net.Start("GW4X_AirSupportResult");net.WriteUInt(serial,16);net.WriteUInt(result,2);net.Send(ply)
end

local function continueReward(ply,list,reward,d,unit)
 if K.UsesTargetMap(d) and not ply:IsBot() then
  requestSerial=(requestSerial+1)%65536
  local expires=CurTime()+60
  targetPending[ply]={serial=requestSerial,reward=reward,expires=expires,controlUnit=unit}
  if unit then unit.expiresAt=expires end
  net.Start("GW4X_AirSupportTarget");net.WriteUInt(requestSerial,16);net.WriteUInt(d.index,4);net.Send(ply)
  return true
 end
 if not unit then return useReward(ply,list,reward,d) end

 local deployed=deployReward(ply,list,reward,d)
 local remote=K.Remote[ply]
 if deployed and remote then
  remote.controlUnit=unit
  unit.expiresAt=nil
 else
  putAwayControlUnit(ply,unit)
 end
 return deployed
end

function K.Use(ply,cycle)
 if not canCall(ply) or CurTime()<(ply.GW4XStreakUseAt or 0)then return false end
 ply.GW4XStreakUseAt=CurTime()+.25
 local list=queues[ply];if not list or #list==0 then return false end
 targetPending[ply]=nil
 if sentryPlacement[ply] then
  if sentryPlacement[ply].reward.savedSentry then return false end
  clearPlacement(ply)
  if not cycle then return true end
 end
 if cycle then table.insert(list,table.remove(list,1));sync(ply);return true end
 local reward=list[1];local d=K.ByID[reward.id]
 if K.Effect(ply,"emp")and d.kind~="nuke"then return false end
 if airspaceCrowded(ply,d) then return false end
 if reward.placeable and not ply:IsBot() then
  return startPlacement(ply,list,reward)
 end
 if not ply:IsBot() and (K.IsCrateDrop(d) or d.kind=="airdrop") then
  return equipCareMarker(ply,list,reward,d)
 end
 local actions=GW4X.LoadoutActions
 if not ply:IsBot() and K.UsesRadioTrigger(d) then
  if not actions or not actions.BeginRadioCall then return useReward(ply,list,reward,d) end
  actions.Cancel(ply,true)
  return actions.BeginRadioCall(ply,function(session)
   if canCall(ply,session) and list[1]==reward and (not K.Effect(ply,"emp") or d.kind=="nuke") then
    deployReward(ply,list,reward,d)
   end
  end)
 end
 if not ply:IsBot() and actions and actions.BeginControlUnit then
  actions.Cancel(ply,true)
  if actions.BeginControlUnit(ply,function(unit)
   if not canCall(ply,unit) or queues[ply]~=list or list[1]~=reward or K.Effect(ply,"emp") and d.kind~="nuke" then
    putAwayControlUnit(ply,unit)
    return
   end
   continueReward(ply,list,reward,d,unit)
  end) then return true end
 end
 return continueReward(ply,list,reward,d)
end
net.Receive("GW4X_StreakUse",function(length,ply)if length==1 and IsValid(ply)then K.Use(ply,net.ReadBool())end end)
net.Receive("GW4X_AirSupportConfirm",function(length,ply)
 if (length~=16 and length~=80 and length~=112) or not IsValid(ply) then return end
 local serial=net.ReadUInt(16)
 local pending,list=targetPending[ply],queues[ply]
 if not pending or pending.serial~=serial then return end
 if length==16 then closeTarget(ply,pending);return end
 local x,y=net.ReadFloat(),net.ReadFloat()
 local heading=length==112 and net.ReadFloat() or nil
 if heading and (heading~=heading or heading < 0 or heading >= 360) then return end
 local valid=pending.expires>CurTime() and list and list[1]==pending.reward
  and canCall(ply,pending.controlUnit) and not K.Effect(ply,"emp")
 if not valid then
  closeTarget(ply,pending)
  sendTargetResult(ply,serial,0)
  return
 end
 if CurTime()<(pending.retryAt or 0) then sendTargetResult(ply,serial,1);return end
 pending.retryAt=CurTime()+.25
 local point=K.GroundAtXY(ply,x,y)
 local deploy=pending.controlUnit and deployReward or useReward
 if point and deploy(ply,list,pending.reward,K.ByID[pending.reward.id],point,heading) then
  sendTargetResult(ply,serial,2)
  closeTarget(ply,pending)
 else
  sendTargetResult(ply,serial,1)
 end
end)
local function selectedRewards(ply)
 local selected=ply:GetNW2String("GW4X_CallsignRewards",K.DefaultRewards)
 if selected=="" and ply:IsBot() then return K.DefaultRewards end
 -- Only rewards the player has unlocked at their current level count.
 local unlocked,usable=K.UnlockedRewards(ply,ply:GetNW2String("GW4X_KillstreakUnlocks","")),{}
 for id in selected:gmatch("[^,]+") do if unlocked[id] then usable[#usable+1]=id end end
 return table.concat(usable,",")
end
local function count(victim,attacker,inflictor)
 if not K.Enabled()or CoDHUD_RoundStarting or CoDHUD_RoundEnding or not IsValid(attacker)or not attacker:IsPlayer()or not attacker:Alive()or attacker==victim or friendly(attacker,victim)then return end
 if IsValid(inflictor)and inflictor.GW4XFromCarePackage then return end
 local state=lives[attacker]
 if not state then
  state={kills=0,earned={},selected={}};lives[attacker]=state
  local raw=selectedRewards(attacker)
  for id in raw:gmatch("[^,]+")do if K.ByID[id]then state.selected[#state.selected+1]=id end end
 end
 state.kills=state.kills+1;attacker:SetNW2Int("GW4X_Killstreak",state.kills)
 hook.Run("GW4XKillstreakCount",attacker,state.kills,state.selected)
 local hardline=attacker:GetNW2Bool("IW4Perk_specialty_hardline",false)and 1 or 0
 for _,id in ipairs(state.selected)do if not state.earned[id]and state.kills>=K.ByID[id].cost-hardline then
  if K.Give(attacker,id,false,state.kills) then
   state.earned[id]=true
   local loadouts=GW4X.Loadouts
   if state.kills>=2 and loadouts and loadouts.AddProProgress then loadouts.AddProProgress(attacker,"hardline") end
  end
 end end
end
function K.NearReward(ply)
 if not K.Enabled() then return false end
 local nextKill=ply:GetNW2Int("GW4X_Killstreak",0)+1
 if nextKill<=1 then return false end
 local selected=selectedRewards(ply)
 local hardline=ply:GetNW2Bool("IW4Perk_specialty_hardline",false) and 1 or 0
 for id in selected:gmatch("[^,]+") do
  local reward=K.ByID[id]
  if reward and reward.cost-hardline==nextKill then return true end
 end
 return false
end
-- Dying while flying a Predator, AC-130 or Chopper Gunner keeps the controls; the player respawns once it ends.
hook.Add("PlayerDeath","GW4X.Killstreak.Death",function(victim,inflictor,attacker)
 lives[victim]=nil;targetPending[victim]=nil;clearPlacement(victim);count(victim,attacker,inflictor)
end)
hook.Add("PlayerDeathThink","GW4X.Killstreak.HoldRespawn",function(ply) if K.Remote[ply] then return false end end)
hook.Add("OnNPCKilled","GW4X.Killstreak.NPC",function(victim,attacker,inflictor)count(victim,attacker,inflictor)end)
hook.Add("PlayerSpawn","GW4X.Killstreak.Spawn",function(ply)ply.GW4XSpawnedAt=CurTime();lives[ply]=nil;targetPending[ply]=nil;clearPlacement(ply);K.EndControl(ply);ply:SetNW2Int("GW4X_Killstreak",0)end)
hook.Add("SetupPlayerVisibility","GW4X.Killstreak.PVS",function(ply)
 local s=K.Remote[ply]
 if not s or not IsValid(s.entity) then return end
 AddOriginToPVS(s.entity:GetPos())
 if s.viewGround then AddOriginToPVS(s.viewGround) end
 if not util.IsInWorld(s.entity:GetPos()) then AddOriginToPVS(K.MapAirspace(ply).center) end
 if s.entity.Definition.kind=="gunship" then
  for _,ent in ipairs(K.Characters()) do
   if IsValid(ent) and ent:Health()>0 and (not ent:IsPlayer() or ent:Alive()) then AddOriginToPVS(ent:WorldSpaceCenter()) end
  end
 end
end)
hook.Add("PlayerSwitchWeapon","GW4X.Killstreak.RemoteWeapon",function(ply)
 if K.Remote[ply] then return true end
end)
function K.UseMelee(ply)
 local state=K.Remote[ply]
 if not state or not IsValid(state.entity) or state.entity.Definition.kind~="gunship" then return false end
 state.entity:SpendFlares() -- the same single use as the automatic flares
 return true
end
K.UseEquipment=nil
local crewInput=K.CrewInput
net.Receive("GW4X_AC130Input",function(length,ply)
 if length~=MAX_EDICT_BITS+crewInput.bits then return end
 local ent,buttons=net.ReadEntity(),net.ReadUInt(crewInput.bits)
 local state=K.Remote[ply]
 if not state or not IsValid(ent) or state.entity~=ent or not K.IsCrewed(ent.Definition) then return end
 state.input=buttons
 state.inputAt=CurTime()
end)
net.Receive("GW4X_AC130Cycle",function(length,ply)
 if length~=MAX_EDICT_BITS or not IsValid(ply) then return end
 local aircraft=net.ReadEntity()
 local state=K.Remote[ply]
 if not state or state.entity~=aircraft or not IsValid(aircraft) or aircraft:GetStreakOwner()~=ply
  or aircraft.Definition.kind~="gunship" or aircraft.Departure then return end
 local now=CurTime()
 if now<(state.nextCycle or 0) then return end
 state.nextCycle=now+.12
 aircraft:SetCannonIndex(aircraft:GetCannonIndex()%#K.AC130Guns+1)
end)
hook.Add("StartCommand","GW4X.Killstreak.Control",function(ply,cmd)
 local s=K.Remote[ply]
 if sentryPlacement[ply] then cmd:RemoveKey(IN_ATTACK);cmd:RemoveKey(IN_ATTACK2) end
 if not s then return end
 if not IsValid(s.entity) or K.OwnerOf(s.entity)~=ply then K.EndControl(ply,s.entity,true);return end
 local now=CurTime()
 if s.entryAt then
  if now<s.entryAt then
   cmd:SetButtons(K.HeldStance(ply,cmd:GetButtons()))
   cmd:ClearMovement();cmd:SetImpulse(0);cmd:SetMouseWheel(0)
   cmd:SetViewAngles(s.eye)
   return
  end
  if s.entryAngle then
   ply:SetEyeAngles(s.entryAngle)
   cmd:SetViewAngles(s.entryAngle)
  end
  s.entryAt,s.entryAngle=nil,nil
 end
 if s.inputAt and now-s.inputAt>.8 then s.input=0 end
 if K.IsCrewed(s.entity.Definition) then
  if bit.band(s.input or 0,crewInput.exit)~=0 or ply:IsBot() and cmd:KeyDown(IN_USE) then
   if not s.exitSince then s.exitSince=now;ply:SetNW2Float("GW4X_AC130ExitSince",now) end
  elseif s.exitSince then
   s.exitSince=nil;ply:SetNW2Float("GW4X_AC130ExitSince",0)
  end
 end
 local kind=s.entity.Definition.kind
 if (K.IsCrewed(s.entity.Definition) or kind=="missile") and now>=(s.nextPVS or 0) then
   local eye=kind~="missile" and K.GunshipEye(s.entity) or s.entity:GetPos()
   local direction=K.ControlAngles(ply,s.entity,cmd:GetViewAngles()):Forward()
   local trace=K.AirTrace({start=eye,endpos=eye+direction*32768,mask=MASK_SOLID_BRUSHONLY},nil,K.ThroughWalls(s.entity))
   s.viewGround=trace.Hit and not trace.HitSky and not trace.AllSolid and trace.HitPos+trace.HitNormal*32 or nil
   s.nextPVS=now+.2
 end
 if s.exitSince and now-s.exitSince>=3 then
  K.EndControl(ply,s.entity)
  cmd:SetViewAngles(s.eye)
 else
  if s.entity.Control then s.entity:Control(cmd,s) end
  -- The killstreak has read the aim; the soldier's own body keeps the angles it had when they took control.
  cmd:SetViewAngles(s.eye)
 end
 cmd:SetButtons(K.HeldStance(ply,cmd:GetButtons()));cmd:ClearMovement()
 cmd:SetImpulse(0);cmd:SetMouseWheel(0)
end)
hook.Add("EntityTakeDamage","GW4X.Killstreak.FriendlyFire",function(target,damage)
 local ent=damage:GetInflictor();local attacker=damage:GetAttacker()
 if IsValid(ent)and ent.GW4XKillstreak and IsValid(attacker)and target:IsPlayer()and ent:GetNW2String("GW4X_Reward","")~="tactical_nuke"and friendly(attacker,target)then return true end
end)
timer.Create("GW4X.Killstreak.Effects",.25,0,function()
 for ply,pending in pairs(targetPending) do
  if not IsValid(ply) then
   targetPending[ply]=nil
  elseif CurTime()>=pending.expires or not canCall(ply,pending.controlUnit) or K.Effect(ply,"emp") then
   sendTargetResult(ply,pending.serial,0)
   closeTarget(ply,pending)
  end
 end
 if #K.Effects==0 then return end
 local now=CurTime()
 local expiredUAV,expiredCounter
 for i=#K.Effects,1,-1 do
  local e=K.Effects[i]
  if now>=e.expires or not IsValid(e.owner) or e.source and not IsValid(e.source) then
   if now>=e.expires then
    if e.expiryNotice==K.FeedMessage.uav.expiry then expiredUAV=true end
    if e.expiryNotice==K.FeedMessage.counter_uav.expiry then expiredCounter=true end
   end
   table.remove(K.Effects,i)
  end
 end
 local players=player.GetAll()
 if expiredUAV or expiredCounter then
  local recipients={}
  for _,ply in ipairs(players) do
   if not ply:IsBot() then recipients[#recipients+1]=ply end
  end
  if expiredUAV then sendFeed(K.FeedMessage.uav.expiry,recipients) end
  if expiredCounter then sendFeed(K.FeedMessage.counter_uav.expiry,recipients) end
 end
 local targets
 for _,ply in ipairs(players)do
  local ends={uav=0,jam=0,emp=0}
  for _,e in ipairs(K.Effects)do if friendly(e.owner,ply)==(e.name=="uav")then ends[e.name]=math.max(ends[e.name],e.expires)end end
  for name,expires in pairs(ends)do
   if ply:GetNW2Float("GW4X_Streak_"..name,0)~=expires then ply:SetNW2Float("GW4X_Streak_"..name,expires) end
  end
  if not K.Enabled() or ply:IsBot() or not ply:Alive() or ends.uav<=CurTime()
   or ends.jam>CurTime() or ply:GetNW2Int("GW4X_ScrambleStrength",0)>0 then continue end
  if not targets then
   targets={unpack(players)}
   table.Add(targets,ents.FindByClass("npc_*"))
  end
  local contacts={}
  for _,ent in ipairs(targets) do
   if K.IsEnemy(ply,ent) and not (GW4X.Loadouts and GW4X.Loadouts.HasPerk
    and GW4X.Loadouts.HasPerk(ent,"coldblooded")) then
    contacts[#contacts+1]=ent
    if #contacts==255 then break end
   end
  end
  net.Start("GW4X_UAVContacts",true)
  net.WriteUInt(#contacts,8)
  -- 13-bit entity index plus whole-unit coordinates: 64 bits a contact instead of 112.
  for _,ent in ipairs(contacts) do
   local pos=ent:GetPos()
   net.WriteUInt(ent:EntIndex(),13)
   net.WriteInt(math.Round(pos.x),17);net.WriteInt(math.Round(pos.y),17);net.WriteInt(math.Round(pos.z),17)
  end
  net.Send(ply)
 end
end)
function K.Shutdown()
 timer.Remove("GW4X.Killstreak.Nuke");K.NukeAt=nil;SetGlobalFloat("GW4X_NukeAt",0)
 for ply in pairs(K.Remote)do K.EndControl(ply,nil,true)end
 for _,class in ipairs({"gw4x_streak_aircraft","gw4x_streak_sentry","gw4x_streak_missile","gw4x_streak_crate"})do for _,ent in ipairs(ents.FindByClass(class))do ent:Remove()end end
 for _,ent in ipairs(ents.FindByClass("gw4x_equipment_projectile")) do
  if ent:GetEquipmentKind()=="care_marker" then ent:Remove() end
 end
 K.Effects={};lives=setmetatable({},{__mode="k"});queues=setmetatable({},{__mode="k"})
 targetPending=setmetatable({},{__mode="k"})
 carePending=setmetatable({},{__mode="k"})
 for _,ply in ipairs(player.GetAll())do
  clearPlacement(ply)
  local session=ply.GW4XEquipmentSession
  if session and (session.radio or session.careMarker or session.controlUnit) then GW4X.LoadoutActions.Cancel(ply,true) end
  sync(ply);for _,name in ipairs({"uav","jam","emp"})do ply:SetNW2Float("GW4X_Streak_"..name,0)end
 end
end
hook.Add("GW4XRoundStarted","GW4X.Killstreak.Reset",K.Shutdown)
hook.Add("GW4XRoundEnded","GW4X.Killstreak.End",K.Shutdown)
hook.Add("PostCleanupMap","GW4X.Killstreak.Cleanup",K.Shutdown)
hook.Add("PlayerDisconnected","GW4X.Killstreak.Disconnect",function(ply)
 K.EndControl(ply)
 if IsValid(carePending[ply]) then carePending[ply]:Remove() end
 sentryPlacement[ply]=nil
 targetPending[ply]=nil
 lives[ply],queues[ply],carePending[ply]=nil,nil,nil
end)

