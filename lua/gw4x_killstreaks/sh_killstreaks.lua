GW4X.Killstreaks=GW4X.Killstreaks or {}
local K=GW4X.Killstreaks
K.Definitions={
 {"uav","UAV",3,"radar",30,"radar"},{"care_package","Care Package",4,"crate",120,"carepackage"},
 {"counter_uav","Counter-UAV",4,"jam",30,"counteruav"},{"sentry_gun","Sentry Gun",5,"sentry",120,"sentrygun"},
 {"predator_missile","Predator Missile",5,"missile",12,"hellfire"},{"precision_airstrike","Precision Airstrike",6,"strike",8,"jetstart"},
 {"harrier_strike","Harrier Strike",7,"harrier",45,"harrierstrike"},{"attack_helicopter","Attack Helicopter",7,"helicopter",60,"heliaway"},
 {"emergency_airdrop","Emergency Airdrop",8,"airdrop",120,"emergencyairdrop"},{"pave_low","Pave Low",9,"helicopter",60,"pavelow"},
 {"stealth_bomber","Stealth Bomber",9,"bomber",8,"stealthbomber"},{"chopper_gunner","Chopper Gunner",11,"gunner",48,"choppergunner"},
 {"ac130","AC130",11,"gunship",42,"ac130"},{"emp","EMP",15,"emp",20,"emp"},{"tactical_nuke","Tactical Nuke",25,"nuke",10,"nuclearstrike"}
}
K.DefaultRewards="uav,care_package,predator_missile"
K.ByID={}
for index,d in ipairs(K.Definitions)do d.id,d.name,d.cost,d.kind,d.duration,d.sound=d[1],d[2],d[3],d[4],d[5],d[6];d.index=index;K.ByID[d.id]=d end
-- MW2 starts with UAV, Care Package and Predator Missile; one unlock token arrives at each of these levels.
K.StarterRewards={uav=true,care_package=true,predator_missile=true}
K.UnlockLevels={10,15,23,35,47,51,55,59,63,66,68,69}
function K.UnlockTokens(ply)
 local levels,xp,count=CoDHUD and CoDHUD.mw2 and CoDHUD.mw2.Levels,IsValid(ply) and ply:GetNW2Float("CoDHUD_XP",0) or 0,0
 if not levels then return 0 end
 for _,level in ipairs(K.UnlockLevels) do if levels[level] and xp>=levels[level][2] then count=count+1 end end
 return count
end
-- Starter rewards plus the first unlocks in the player's list that their tokens cover.
function K.UnlockedRewards(ply,raw)
 if GW4X.Loadouts and GW4X.Loadouts.UnlockAll and GW4X.Loadouts.UnlockAll(ply) then
  local all={}
  for id in pairs(K.ByID) do all[id]=true end
  return all,0
 end
 local result,count,tokens=table.Copy(K.StarterRewards),0,K.UnlockTokens(ply)
 for id in string.gmatch(string.sub(tostring(raw or ""),1,256),"[^,]+") do
  if K.ByID[id] and not result[id] and count<tokens then result[id]=true;count=count+1 end
 end
 return result,tokens-count
end
-- Supplied particle systems for AC-130 and Predator explosions.
for _,pcf in ipairs({"105_explo","40mm_explo","25mm_explo","gw_gbu12","ac130_flra"}) do game.AddParticles("particles/"..pcf..".pcf") end
for _,name in ipairs({"105_explosion","40mm_explo","25_explo","h_explo_small","flare_gns"}) do PrecacheParticleSystem(name) end
K.KillfeedIcons = {
    attack_helicopter = "heli", chopper_gunner = "heli", harrier_strike = "harrier", pave_low = "pavelow",
    precision_airstrike = "airstrike", stealth_bomber = "airstrike", tactical_nuke = "nuke", predator_missile = "hellfire_missile",
    ac130 = "ac130", sentry_gun = "sentry"
}
K.CrewEntryFade = .32
K.SupportSoundPath="gw4x/killstreaks/support/"
K.SupportMaterialPath="gw4x/killstreaks/support/"
K.SentryModel="models/gw4x/killstreaks/sentry.mdl"
K.SentryPreviewModel="models/gw4x/killstreaks/sentry_folded.mdl"
local sentryMins,sentryMaxs=Vector(-29,-29,0),Vector(29,29,60)
local sentryProbe=Vector(0,0,32)
local sentryFeet={Vector(-17,17,0),Vector(-17,-17,0),Vector(18,0,0)}
K.AC130Guns={
 {name="105 mm",fov=34,interval=.2,magazine=1,reloadTime=5,speed=4700,radius=650,damage=250,overlay="ac130_overlay_105mm.png",
  fire="ac130_105canon_fire.wav",reload="ac130_105canon_reload.wav",outside="weap_ac130_105mm_dist%d.wav",blast="exp_105mm_boom%d.wav",blastVariants=5},
 {name="40 mm",fov=17,interval=.7,magazine=6,reloadTime=3,speed=5500,radius=250,damage=120,overlay="ac130_overlay_40mm.png",
  fire="ac130_40mm_fire_c2.wav",reload="ac130_40mm_reload.wav",outside="weap_ac130_40mm_dist%d.wav",blast="exp_40mm_distant_impact%d.wav",blastVariants=4},
 {name="25 mm",fov=8.5,interval=.12,magazine=18,reloadTime=1,speed=6500,radius=80,damage=60,overlay="ac130_overlay_25mm.png",
  fire="ac130_25mm_fire_rev01sh2.wav",outside="weap_ac130_25mm_dist%d.wav",blast="exp_grenade_distant01mn.wav"}
}
-- One shot per 0.15 s matches the length of the cannon sound's report; each round bursts like the AC-130 25 mm.
K.ChopperGun={name="20 mm Cannon",interval=.15,speed=5300,damage=35,radius=80}
function K.IsChopperGunner(d) return d and d.kind=="gunner" end
function K.IsCrewed(d) return d and (d.kind=="gunship" or K.IsChopperGunner(d)) end
function K.IsGuardAircraft(d) return d.kind=="harrier" end
function K.UsesTargetMap(d) return K.IsGuardAircraft(d) or d.kind=="strike" or d.kind=="bomber" end
function K.IsCrateDrop(d) return d.kind=="crate" or d.kind=="sentry" end
function K.UsesRadioTrigger(d)
 return d.kind=="radar" or d.kind=="jam" or d.kind=="helicopter" or d.kind=="emp" or d.kind=="nuke"
end

K.FeedMessage={
 uav={call=1,enemy=2,expiry=3},counter_uav={call=4,enemy=5,expiry=6},
 precision_airstrike={call=7},harrier_strike={call=7},tactical_nuke={call=8}
}
K.FeedFormats={
 {"UAV Recon called in by %s for %d seconds",true,true},
 {"Enemy acquired UAV Recon for %d seconds",false,true},
 {"UAV Recon expired"},
 {"Counter-UAV called in by %s for %d seconds",true,true},
 {"Enemy acquired Counter-UAV for %d seconds",false,true},
 {"Counter-UAV expired"},
 {"Airstrike called in by %s",true},
 {"Tactical nuke called in by %s",true}
}
K.CrewInput={fire=1,exit=2,bits=2}

-- Model-space positions of the compiled barrel pivots.
local gunPivots={
 ["models/gw4x/killstreaks/apache.mdl"]=Vector(86,4,-129),
 ["models/gw4x/killstreaks/hind.mdl"]=Vector(205,0,-130),
 ["models/gw4x/killstreaks/mi28.mdl"]=Vector(112,0,-138),
 ["models/gw4x/killstreaks/littlebird_armed.mdl"]=Vector(71,0,-89),
 ["models/gw4x/killstreaks/harrier.mdl"]=Vector(108,1,-11)
}
local fallbackGunPivot=Vector(44,0,-48)
function K.AircraftGunPivot(ent)
 local model=ent:GetModel()
 if model=="models/gw4x/killstreaks/cobra.mdl" then
  local id=ent:LookupAttachment("muzzle")
  local muzzle=id and id>0 and ent:GetAttachment(id)
  if muzzle then return muzzle.Pos end
 end
 return ent:LocalToWorld((gunPivots[model] or fallbackGunPivot)*ent:GetModelScale())
end
function K.GunshipEye(ent)
 if K.IsChopperGunner(K.ByID[ent:GetNW2String("GW4X_Reward","")]) then return K.AircraftGunPivot(ent) end
 return ent:GetPos()-Vector(0,0,24)
end
function K.SentrySpot(ply)
 local heading=Angle(0,ply:EyeAngles().y,0)
 local feet=ply:GetPos()
 local target=feet+heading:Forward()*82
 local filter={filter=ply,mask=MASK_PLAYERSOLID}
 filter.start,filter.endpos=target+sentryProbe,target-Vector(0,0,42)
 local floor=util.TraceLine(filter)
 local origin=floor.Hit and not floor.StartSolid and floor.HitPos+Vector(0,0,3) or target
 if not floor.HitWorld or floor.StartSolid or floor.HitNormal.z<.85 then return origin,heading,false end
 filter.start,filter.endpos=feet+sentryProbe,origin+sentryProbe
 if util.TraceLine(filter).Hit then return origin,heading,false end
 filter.start,filter.endpos=origin,origin
 filter.mins,filter.maxs=sentryMins,sentryMaxs
 local blocked=util.TraceHull(filter)
 if blocked.Hit or blocked.StartSolid then return origin,heading,false end
 for _,foot in ipairs(sentryFeet) do
  local point=origin+heading:Forward()*foot.x+heading:Right()*foot.y
  filter.start,filter.endpos=point+Vector(0,0,7),point-Vector(0,0,10)
  local support=util.TraceLine(filter)
  if not support.HitWorld or support.StartSolid or support.HitNormal.z<.85 then return origin,heading,false end
 end
 return origin,heading,true
end
function K.Enabled()
 local cv=GetConVar("gw4x_rule_killstreaks")
 return not cv or cv:GetBool()
end
-- Aircraft, sentries and crates must interact with their caller's traces.
-- Their replicated caller is independent of the engine's collision owner.
function K.OwnerOf(ent)
 if ent.GetStreakOwner then return ent:GetStreakOwner() end
 return ent:GetOwner()
end
function K.IsEnemy(owner,target)
 if not IsValid(owner)or not IsValid(target)or owner==target then return false end
 if target:IsPlayer()and not target:Alive()or not target:IsPlayer()and not(target:IsNPC()or target:IsNextBot())then return false end
 if target:Health()<=0 then return false end
 local factions=CoDHUD and CoDHUD.Factions
 if factions and factions.Relation then return factions.Relation(owner,target)=="enemy"end
 return target:IsNPC()or CoDHUD_ActiveGamemode=="dm"or CoDHUD_ActiveGamemodeCL=="dm"or owner:GetNW2String("CoDHUD_Faction","")~=target:GetNW2String("CoDHUD_Faction","")
end
function K.CanPickUpSentry(ply,sentry)
 return IsValid(ply) and ply:Alive() and IsValid(sentry) and sentry:GetClass()=="gw4x_streak_sentry"
  and sentry:GetStreakOwner()==ply and not sentry:GetNW2Bool("GW4X_SentryWreck",false)
  and ply:GetPos():DistToSqr(sentry:GetPos())<=120^2
end
function K.Effect(ply,name)
 return K.Enabled()and ply:GetNW2Float("GW4X_Streak_"..name,0)>CurTime()
end
-- Buttons a remote-controlling player keeps: the scoreboard and their stance (a crouch is held for them).
function K.HeldStance(ply,buttons)
 buttons=bit.band(buttons,bit.bor(IN_SCORE,IN_DUCK,IW4 and IW4.IN_PRONE or 0))
 if ply:Crouching() then buttons=bit.bor(buttons,IN_DUCK) end
 return buttons
end
function K.ControlAngles(ply,ent,eye)
 eye=eye or ply:EyeAngles()
 local definition=K.ByID[ent:GetNW2String("GW4X_Reward","")]
 if definition and definition.kind=="gunship" then
  -- The gunner looks up to 60 degrees either side of the line to the orbit's centre and 45 above or below it.
  local base=(ent:GetNW2Vector("GW4X_OrbitFocus")-K.GunshipEye(ent)):Angle()
  return Angle(math.Clamp(base.p+math.Clamp(math.AngleDifference(eye.p,base.p),-45,45),5,89),
   base.y+math.Clamp(math.AngleDifference(eye.y,base.y),-60,60),0)
 end
 if K.IsCrewed(definition) then
  return Angle(math.Clamp(eye.p,K.IsChopperGunner(definition) and -20 or 12,89),eye.y,0)
 end
 local base=ent:GetNW2Angle("GW4X_ControlBase",angle_zero)
 local initial=ent:GetNW2Angle("GW4X_ControlView",Angle(65,base.y,0))
 return Angle(math.Clamp(initial.p+math.AngleDifference(eye.p,base.p),ent:GetNW2String("GW4X_Reward","")=="predator_missile"and 10 or 5,89),initial.y+math.AngleDifference(eye.y,base.y),0)
end
-- From outside the map a trace first hits the outer face of the map's shell (the skybox brushes).
-- Pass through that brush and carry on inside the map, so rounds land on the ground and players.
local function outside(pos) return bit.band(util.PointContents(pos),CONTENTS_SOLID)~=0 end
-- Invisible walls (world brushes with these tool textures) stop players, not the Predator or the AC-130's rounds:
-- only real geometry and the ground do. Pass throughWalls to trace through them like the shell.
local invisibleWalls={["tools/toolsinvisible"]=true,["tools/toolsclip"]=true,["tools/toolsplayerclip"]=true,
 ["tools/toolsnpcclip"]=true,["tools/toolsblockbullets"]=true,["tools/toolsblockbullets2"]=true}
local function invisibleWall(tr) return tr.HitWorld and invisibleWalls[string.lower(tr.HitTexture or "")] end
-- A map's scripted blockers: a non-character entity that isn't drawn (func_brush walls, nodraw or fully
-- transparent brush entities) or is textured with a tool texture. Visible entities still count as geometry.
local function invisibleEntity(tr)
 local ent=tr.Entity
 if not IsValid(ent) or tr.HitWorld or ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() then return false end
 return invisibleWalls[string.lower(tr.HitTexture or "")] or ent:GetNoDraw() or ent:GetRenderMode()==RENDERMODE_NONE
  or ent:GetColor().a==0
end
function K.ThroughWalls(ent)
 local id=IsValid(ent) and ent.Definition and ent.Definition.id
 return id=="predator_missile" or id=="ac130"
end
function K.AirTrace(data,hull,throughWalls)
 local run=hull and util.TraceHull or util.TraceLine
 local start,finish,filter=data.start,data.endpos,data.filter
 local direction,length=(finish-start):GetNormalized(),start:Distance(finish)
 local tr=run(data)
 for _=1,32 do -- grazing shots can cross many shell brushes
  if not tr.Hit or tr.AllSolid then break end
  if throughWalls and invisibleEntity(tr) then
   -- Leave the blocker out and trace the same step again.
   if data.filter==filter then data.filter=istable(filter) and table.Copy(filter) or {filter} end
   data.filter[#data.filter+1]=tr.Entity
   tr=run(data)
   continue
  end
  if not (outside(data.start) or throughWalls and invisibleWall(tr)) then break end
  local inside=tr.StartSolid and LerpVector(tr.FractionLeftSolid,data.start,finish)+direction or tr.HitPos+direction*2
  -- This step ends inside the shell: report it as solid all the way, so a round keeps flying.
  if inside:Distance(start)>=length then tr.AllSolid,tr.HitPos=true,finish break end
  data.start=inside
  tr=run(data)
 end
 data.start,data.filter=start,filter
 return tr
end
-- Source drops entities past its coordinate limit.
function K.ClampCoord(v)
 return Vector(math.Clamp(v.x,-15800,15800),math.Clamp(v.y,-15800,15800),math.Clamp(v.z,-15800,15800))
end

if CLIENT then return end
local characters,nextCharacterScan={},0
function K.Characters()
 local now=CurTime()
 if now>=nextCharacterScan then
  characters=player.GetAll()
  for _,ent in ents.Iterator() do
   if ent:IsNPC() or ent:IsNextBot() then characters[#characters+1]=ent end
  end
  nextCharacterScan=now+.5
 end
 return characters
end
-- Other aircraft use the ceiling near the caller's target.
function K.AirPoint(origin,height,offset)
 local tr=util.TraceHull({start=origin,endpos=origin+Vector(0,0,height)+(offset or vector_origin),mins=Vector(-8,-8,-8),maxs=Vector(8,8,8),mask=MASK_SOLID_BRUSHONLY})
 if tr.StartSolid then return origin end
 return tr.HitPos+(tr.Hit and tr.HitNormal*12 or vector_origin)
end

local flightMins,flightMaxs=Vector(-12,-12,-12),Vector(12,12,12)
local function traceAir(startPos,endPos)
 return util.TraceHull({
  start=startPos,endpos=endPos,mins=flightMins,maxs=flightMaxs,mask=MASK_SOLID_BRUSHONLY
 })
end

local function overhead(origin)
 local tr=traceAir(origin,origin+Vector(0,0,32768))
 if tr.StartSolid or not tr.Hit then return end
 local rise=tr.HitPos.z-origin.z
 if rise<=0 then return end
 local pos=tr.HitPos-Vector(0,0,math.min(64,rise*.5))
 if util.IsInWorld(pos) then return pos,tr.HitSky end
end

local function reach(origin,direction,trace,limit)
 limit=limit or 32768
 local tr=(trace or traceAir)(origin,origin+direction*limit)
 if tr.StartSolid then return 0 end
 if tr.Hit then return origin:Distance(tr.HitPos) end
 if util.IsInWorld(tr.HitPos) then return limit end
 local low,high=0,limit
 for _=1,15 do
  local mid=(low+high)*.5
  if util.IsInWorld(origin+direction*mid) then low=mid else high=mid end
 end
 return low
end

local east,north=Vector(1,0,0),Vector(0,1,0)
local flightAirspace
local function recenter(origin)
 local target=origin+east*((reach(origin,east)-reach(origin,-east))*.5)
 if traceAir(origin,target).Hit or not util.IsInWorld(target) then target=origin end
 local centered=target+north*((reach(target,north)-reach(target,-north))*.5)
 if traceAir(target,centered).Hit or not util.IsInWorld(centered) then return target end
 return centered
end

local spokeDirections={}
for i=0,63 do
 local theta=math.pi*2*i/64
 spokeDirections[#spokeDirections+1]=Vector(math.cos(theta),math.sin(theta),0)
end

local function orbitRadius(center,margin)
 local limit=math.huge
 for _,direction in ipairs(spokeDirections) do limit=math.min(limit,reach(center,direction)) end
 local low,high=0,math.max(0,limit-math.min(margin,limit*.5))
 local function ringClear(radius)
  for i,direction in ipairs(spokeDirections) do
   local from=center+direction*radius
   local to=center+spokeDirections[i%#spokeDirections+1]*radius
   local trace=traceAir(from,to)
   if trace.Hit or trace.StartSolid or not util.IsInWorld(from) then return false end
  end
  return true
 end
 if ringClear(high) then return high end
 for _=1,10 do
  local radius=(low+high)*.5
  if ringClear(radius) then low=radius else high=radius end
 end
 return low
end

function K.OrbitAt(orbit,elapsed)
 local direction=orbit.direction or 1
 local phase=(orbit.phaseOffset or 0)+elapsed*math.pi*2/orbit.period*direction
 return orbit.center+Vector(math.cos(phase),math.sin(phase),0)*orbit.radius,
  Angle(0,math.deg(phase)+90*direction,(orbit.bank or 0)*direction)
end

function K.MapAirspace(ply)
 if flightAirspace then return flightAirspace end
 local spawns=ents.FindByClass("info_player_*")
 local low,high
 for _,spawn in ipairs(spawns) do
  local pos=spawn:GetPos()+Vector(0,0,64)
  if util.IsInWorld(pos) then
   low=low and Vector(math.min(low.x,pos.x),math.min(low.y,pos.y),math.min(low.z,pos.z)) or pos
   high=high and Vector(math.max(high.x,pos.x),math.max(high.y,pos.y),math.max(high.z,pos.z)) or pos
  end
 end
 local anchor,sky
 if low then anchor,sky=overhead((low+high)*.5) end
 if not sky then
  for _,spawn in ipairs(spawns) do
   local pos,open=overhead(spawn:GetPos()+Vector(0,0,64))
   if open then anchor,sky=pos,true break end
   anchor=anchor or pos
  end
 end
 local spawnAirspace=anchor~=nil
 if not sky then
  local pos,open=overhead(ply:EyePos())
  if open or not anchor then anchor,sky=pos,open end
 end
 anchor=anchor or ply:EyePos()

 -- Use playable airspace instead of BSP dimensions that can include a detached skybox.
 local center=recenter(anchor)
 local top,open=overhead(center)
 if top and (open or not sky) then center=recenter(top) end
 local floor=traceAir(center,Vector(center.x,center.y,-32768))
 local ground=floor.Hit and not floor.StartSolid and floor.HitPos.z or center.z-1500
 local available=math.max(0,center.z-ground)
 -- Fixed heights above the ground, kept under the sky: Predator highest, UAV and AC-130 on one level.
 local orbitCenter=recenter(Vector(center.x,center.y,ground+math.min(6000,available*.85)))
 local uavRadius,radius=orbitRadius(orbitCenter,190),orbitRadius(orbitCenter,420)
 local ceilingRadius=orbitRadius(center,420)
 if radius<ceilingRadius*.6 then orbitCenter,uavRadius,radius=center,orbitRadius(center,190),ceilingRadius end
 local airspace={
  center=center,ground=ground,
  predator=Vector(center.x,center.y,ground+math.min(7000,available*.95)),
  uav={center=orbitCenter,radius=uavRadius,period=30},
  gunship={center=orbitCenter,radius=radius,period=75}
 }
 -- Small maps: the AC-130 and Predator fly outside the playable area at fixed MW2-style
 -- distances, above the map's ceiling; cl_killstreaks.lua draws the skybox behind them.
 if radius<2500 or available<3000 then
  airspace.outside=true
  airspace.gunship={center=K.ClampCoord(Vector(center.x,center.y,math.max(ground+6000,center.z+800))),radius=5000,period=airspace.gunship.period}
 end
 if SERVER then SetGlobal2Vector("GW4X_SkyAnchor",center) end
 if sky or airspace.uav.radius>=80 or (spawnAirspace and airspace.uav.radius>0) then flightAirspace=airspace end
 return airspace
end
hook.Add("PostCleanupMap","GW4X.Killstreak.FlightBounds",function()flightAirspace=nil end)

local strikeClearance=360
local strikeLaneMins=Vector(-12,-12,-strikeClearance)
local function traceStrikeLane(startPos,endPos)
 return util.TraceHull({start=startPos,endpos=endPos,mins=strikeLaneMins,
  maxs=flightMaxs,mask=MASK_SOLID_BRUSHONLY})
end

local function flyoverLane(center,bearing,direction,compact,trace)
 local before,after=reach(center,-direction,trace),reach(center,direction,trace)
 local marginBefore=compact and math.min(12,before*.25) or 48
 local marginAfter=compact and math.min(12,after*.25) or 48
 before,after=before-marginBefore,after-marginAfter
 local minimum=compact and 6 or 32
 if before<=minimum or after<=minimum then return end
 return {start=center-direction*before,center=center,finish=center+direction*after,
  bearing=bearing,direction=direction,before=before,after=after,compact=compact}
end

local flyoverHeadings={0,45,90,135}
local function findFlyover(center,yaw,compact,directed,trace)
 if directed then
  local heading=Angle(0,yaw,0)
  return flyoverLane(center,heading,heading:Forward(),compact,trace)
 end
 local best,bestSpan
 for _,offset in ipairs(flyoverHeadings) do
  local heading=Angle(0,yaw+offset,0)
  local lane=flyoverLane(center,heading,heading:Forward(),compact,trace)
  if lane then
   local span=lane.before+lane.after
   if not bestSpan or span>bestSpan then best,bestSpan=lane,span end
  end
 end
 return best
end

function K.Flyover(point,yaw,height,directed,strike)
 local start=point+Vector(0,0,18)
 local center=height and K.AirPoint(start,height) or overhead(start)
 if center and not height then center=center-Vector(0,0,64) end
 local trace=strike and traceStrikeLane or traceAir
 local minimumZ=strike and point.z+strikeClearance or start.z+100
 if center and center.z>=minimumZ then
  local lane=findFlyover(center,yaw,false,directed,trace)
  if lane then
   if lane.before+lane.after<600 then return findFlyover(center,yaw,true,directed,trace) or lane end
   return lane
  end
 end
 -- Use the actual headroom above the target when the usual lane cannot fit.
 local ceiling=traceAir(start,start+Vector(0,0,32768))
 if ceiling.StartSolid or not ceiling.Hit then return end
 local available=ceiling.HitPos.z-start.z
 if available<12 then return end
 local fractions=strike and {.92,.8,.55} or {.8,.55,.3}
 for _,fraction in ipairs(fractions) do
  local candidate=start+Vector(0,0,available*fraction)
  if not strike or candidate.z>=minimumZ then
   local lane=findFlyover(candidate,yaw,true,directed,trace)
   if lane then return lane end
  end
 end
end

local helicopterMins,helicopterMaxs=Vector(-125,-125,-165),Vector(125,125,95)
local smallHelicopterMins,smallHelicopterMaxs=helicopterMins*.5,helicopterMaxs*.5
local harrierMins,smallHarrierMins=Vector(-125,-125,-strikeClearance),Vector(-62.5,-62.5,-strikeClearance)
function K.TraceHelicopter(startPos,endPos,compact,harrier)
 local mins=compact and smallHelicopterMins or helicopterMins
 if harrier then mins=compact and smallHarrierMins or harrierMins end
 return util.TraceHull({start=startPos,endpos=endPos,
  mins=mins,
  maxs=compact and smallHelicopterMaxs or helicopterMaxs,mask=MASK_SOLID_BRUSHONLY})
end
local function traceSmallHelicopter(startPos,endPos)
 return K.TraceHelicopter(startPos,endPos,true)
end

local patrolHeadings={0,180,90,270,45,225,135,315}
local function patrolAt(center,gunner,trace,compact)
 local route,entry,entryDistance={},1,0
 -- Every helicopter gets its own patrol: the headings turned by a random amount, in a shuffled order,
 -- each leg reaching a random share of the open distance.
 local turn,headings=math.random()*45,table.Copy(patrolHeadings)
 for i=#headings,2,-1 do local j=math.random(i);headings[i],headings[j]=headings[j],headings[i] end
 for _,heading in ipairs(headings) do
  local yaw=heading+turn
  local direction=Angle(0,yaw,0):Forward()
  local distance=reach(center,direction,trace,8192)
  if distance>(compact and 32 or 420) then
   local margin=(compact and math.min(24,distance*.2) or 185)+math.random()*distance*.35
   route[#route+1]=center+direction*(distance-margin)
   if gunner and distance>entryDistance then entry,entryDistance=#route,distance end
   route[#route+1]=center
  end
 end
 if #route>=2 then return route,entry end
end

-- The Chopper Gunner's slow octagon: eight points at 60% of the open distance in each direction.
local function octagonAt(center,trace)
 local route={}
 for i=0,7 do
  local direction=Angle(0,i*45,0):Forward()
  local distance=reach(center,direction,trace,8192)
  if distance>420 then route[#route+1]=center+direction*distance*.6 end
 end
 if #route>=4 then return route,1 end
end

function K.HelicopterPatrolRoute(ply,d)
 local center=K.MapAirspace(ply).center
 local top=center-Vector(0,0,164)
 local floor=K.TraceHelicopter(top,Vector(top.x,top.y,-32768))
 local gunner=K.IsChopperGunner(d)
 if not floor.StartSolid and floor.Hit then
  local altitude=floor.HitPos.z+(gunner and 1100 or d.id=="pave_low" and 900 or 700)
  local levels={altitude,altitude+180,altitude+360,top.z}
  for _,z in ipairs(levels) do
   local altitudePoint=Vector(top.x,top.y,math.min(z,top.z))
   local route,entry
   if gunner then route,entry=octagonAt(altitudePoint,K.TraceHelicopter)
   else route,entry=patrolAt(altitudePoint,gunner,K.TraceHelicopter) end
   if route then return route,entry end
  end
 end
 -- Smaller arenas can use a shorter patrol with a half-scale aircraft.
 for _,offset in ipairs({0,-48,-96,32}) do
  local point=center+Vector(0,0,offset)
  if util.IsInWorld(point) and not traceSmallHelicopter(point,point).StartSolid then
   local route,entry=patrolAt(point,gunner,traceSmallHelicopter,true)
   if route then return route,entry,true end
  end
 end
end

function K.CareDeparture(run)
 local bearing=Angle(0,run.bearing.y+80,0)
 local direction=bearing:Forward()
 local distance=reach(run.center,direction)-(run.compact and 16 or 64)
 if distance>=64 then return run.center+direction*distance,bearing end
 return run.finish,run.bearing
end

function K.FlightExit(origin,yaw)
 if not util.IsInWorld(origin) then return K.ClampCoord(origin+Angle(0,yaw,0):Forward()*8000) end
 local best,bestScore
 for _,turn in ipairs({0,25,-25,55,-55,90,-90,135,-135,180}) do
  local direction=Angle(0,yaw+turn,0):Forward()
  local distance=math.max(0,reach(origin,direction)-40)
  local score=distance*(1-math.abs(turn)/270)
  if not bestScore or score>bestScore then
   best,bestScore=origin+direction*distance,score
  end
 end
 return best
end

function K.GroundAtXY(ply,x,y,height)
 if x~=x or y~=y or math.abs(x)>32768 or math.abs(y)>32768 then return end
 height=height or K.MapAirspace(ply).center.z
 local function groundBelow(z)
  local start=Vector(x,y,z)
  if not util.IsInWorld(start) then return end
  local trace=util.TraceLine({start=start,endpos=Vector(x,y,-32768),mask=MASK_SOLID_BRUSHONLY})
  if trace.Hit and not trace.HitSky and not trace.StartSolid and trace.HitNormal.z>.2 then
   return trace.HitPos+trace.HitNormal*8
  end
  return nil,trace.StartSolid
 end
 local ground,blocked=groundBelow(height)
 if ground or not blocked then return ground end
 -- The tactical map can point into a roof or through a low indoor ceiling.
 local eye=ply:EyePos().z
 for _,offset in ipairs({0,-32,-64}) do
  if eye+offset<height then
   ground=groundBelow(eye+offset)
   if ground then return ground end
  end
 end
end

function K.AimPoint(ply)
 local tr=ply:GetEyeTrace()
 if tr.Hit and not tr.HitSky then return tr.HitPos+tr.HitNormal*8 end
 return ply:GetPos()+Angle(0,ply:EyeAngles().y,0):Forward()*500
end
-- Server: every player as listener. Aircraft are often outside every player's audible set (PAS), so their sounds
-- go to everyone and fade by sound level alone.
function K.AllListeners()
 local listeners=RecipientFilter()
 listeners:AddAllPlayers()
 return listeners
end
function K.PlayAt(path,pos,level,pitch,volume)
 EmitSound(path,pos,0,CHAN_AUTO,volume or 1,level or 75,0,pitch or 100,0,K.AllListeners())
end
function K.Blast(ent,pos,radius,damage,clip,customEffect)
 if not IsValid(ent)then return end
 local owner=K.OwnerOf(ent)
 util.BlastDamage(ent,IsValid(owner) and owner or ent,pos,radius,damage)
 -- Every killstreak explosion gives nearby players a small kick, scaled by blast size (felt out to 4x the radius).
 util.ScreenShake(pos,math.Clamp(radius/200,.5,3),30,.5+radius/1000,radius*4)
 if not customEffect then
  local fx=EffectData()
  fx:SetOrigin(pos);fx:SetFlags(4);util.Effect("Explosion",fx,true,true)
 end
 if clip~=false then K.PlayAt(clip or "gw4x/killstreaks/105_explosion.wav",pos,100,100,.8) end
end
