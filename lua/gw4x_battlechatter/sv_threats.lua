-- Server-owned perception. No client supplies targets, positions or sound paths.
local VO=GW4X.Battlechatter
local grenades,npcs={},{}
local observers=setmetatable({},{__mode="k"})
local cursor=0
local initialized=false
local grenadeClasses={npc_grenade_frag=true,grenade_ar2=true,grenade_helicopter=true,
 gw4x_equipment_projectile=true,mwc_offhand_projectile=true,mwc_grenade=true,mg_grenade=true}
local classEvents={sniper_rifles="enemy_sniper",light_machine_guns="enemy_lmg",launchers="enemy_launcher",riot_shield="enemy_riot"}
local function opposingPlayer(observer,target)
 if CoDHUD and CoDHUD.Factions and CoDHUD.Factions.Relation then
  return CoDHUD.Factions.Relation(observer,target)=="enemy"
 end
 if CoDHUD_ActiveGamemode=="dm"then return true end
 local a,b=observer:GetNW2String("CoDHUD_Faction",""),target:GetNW2String("CoDHUD_Faction","")
 if a~=""and b~=""then return a~=b end
 return false
end

function VO.IsEnemy(observer,target)
 if not IsValid(target)or target==observer then return false end
 if target:IsPlayer()then
  if not target:Alive()or target:GetObserverMode()~=OBS_MODE_NONE then return false end
  return opposingPlayer(observer,target)
 end
 if not target:IsNPC()or target:Health()<=0 then return false end
 if CoDHUD and CoDHUD.Factions and CoDHUD.Factions.Relation then
  return CoDHUD.Factions.Relation(observer,target)=="enemy"
 end
 local a,b=observer:GetNW2String("CoDHUD_Faction",""),target:GetNW2String("CoDHUD_Faction","")
 if a~=""and b~=""then return a~=b end
 return target:Disposition(observer)==D_HT
end
function VO.ClassifyEnemy(target)
 local loadouts=GW4X.Loadouts
 local weapon=target.GetActiveWeapon and target:GetActiveWeapon()
 local family=loadouts and IsValid(weapon)and loadouts.GetWeaponFamily(weapon:GetClass())
 if classEvents[family]then return classEvents[family]end
 local record=target.GW4XAppliedLoadout
 family=loadouts and record and loadouts.GetWeaponFamily(record.primary or "")
 return classEvents[family]or"contact"
end
local function living(observer)
 return IsValid(observer)and observer:IsPlayer()and observer:Alive()and observer:GetObserverMode()==OBS_MODE_NONE
end
local function stateFor(observer)
 local state=observers[observer]
 if not state then
  state={nextSight=0,nextWarning=0,seen=setmetatable({},{__mode="k"}),warned=setmetatable({},{__mode="k"})}
  observers[observer]=state
 end
 return state
end
local function visible(observer,target,range,facing)
 local eye,position=observer:EyePos(),target:WorldSpaceCenter()
 local distance=eye:DistToSqr(position)
 if distance>range*range then return false end
 if facing and distance>1 and observer:GetAimVector():Dot((position-eye):GetNormalized())<math.cos(math.rad((observer.GetFOV and observer:GetFOV() or 90)/2)) then return false end
 local tr=util.TraceLine({start=eye,endpos=position,filter=observer,mask=MASK_VISIBLE})
 return tr and(not tr.Hit or tr.Entity==target)
end
function VO.GrenadeKind(ent)
 if not IsValid(ent)or not grenadeClasses[ent:GetClass()]then return end
 if ent.GW4XExploded then return end
 if ent:GetClass()=="gw4x_equipment_projectile"then
  local kind=ent:GetEquipmentKind()
  if kind=="frag"or kind=="semtex"or kind=="flash"or kind=="stun"then return kind end
  return
 end
 return "frag"
end
local function thrower(ent)
 if IsValid(ent.GW4XThrower)then return ent.GW4XThrower end
 local owner=ent.GetOwnerEntity and ent:GetOwnerEntity()or ent:GetOwner()
 if not IsValid(owner)then owner=ent:GetOwner()end
 for _=1,2 do
  if not IsValid(owner)or owner:IsPlayer()or owner:IsNPC()then return owner end
  owner=owner.GetOwner and owner:GetOwner()
 end
 return owner
end
function VO.CheckGrenades(observer,entities)
 if not living(observer)then return false end
 local state,now=stateFor(observer),CurTime()
 if now<state.nextWarning then return false end
 local nearest={}
 for ent in pairs(entities or grenades)do
  if not VO.GrenadeKind(ent)or state.warned[ent]then continue end
  local owner=thrower(ent)
  if owner==observer then continue end
  if IsValid(owner)then
   if owner:IsPlayer()and not opposingPlayer(observer,owner)then continue end
   if owner:IsNPC()then
    local factions=CoDHUD and CoDHUD.Factions
    if factions and factions.Relation and factions.Relation(observer,owner)~="enemy"then continue end
    if not(factions and factions.Relation)and owner:Disposition(observer)~=D_HT then continue end
   end
  end
  local d=observer:EyePos():DistToSqr(ent:WorldSpaceCenter())
  if d<=600*600 then
   local at=#nearest+1
   for index,item in ipairs(nearest)do if d<item.distance then at=index break end end
   table.insert(nearest,at,{entity=ent,distance=d})
   if #nearest>3 then table.remove(nearest)end
  end
 end
 for _,item in ipairs(nearest)do
  if not visible(observer,item.entity,600,false)then continue end
  -- Semtex has its own "Semtex!" line; frag, flash and stun share "Grenade!".
  local event=VO.GrenadeKind(item.entity)=="semtex" and "grenade_incoming" or "frag_incoming"
  if not VO.Play(observer,event)then return false end
  state.warned[item.entity],state.nextWarning=true,now+5
  hook.Run("GW4XBattlechatterThreat",observer,event,item.entity)
  return true
 end
 return false
end
function VO.CheckEnemies(observer,candidates)
 if not living(observer)then return false end
 local nearby=false
 for _,ally in ipairs(player.GetAll()) do
  if ally~=observer and ally:Alive() and ally:GetPos():DistToSqr(observer:GetPos())<=700^2
   and CoDHUD.Factions.Relation(observer,ally)=="friendly" then nearby=true;break end
 end
 if not nearby then return false end
 local state,now=stateFor(observer),CurTime()
 if now<state.nextSight then return false end
 local nearest={}
 local function consider(target)
  if not VO.IsEnemy(observer,target)then return end
  local delta=target:WorldSpaceCenter()-observer:EyePos()
  local distance=delta:LengthSqr()
  if distance>2200*2200 or distance>1 and observer:GetAimVector():Dot(delta:GetNormalized())<math.cos(math.rad((observer.GetFOV and observer:GetFOV()or 90)/2))then return end
  nearest[#nearest+1]={entity=target,distance=distance}
 end
 for _,target in ipairs(candidates or player.GetAll())do consider(target)end
 if not candidates then for ent in pairs(npcs)do consider(ent)end end
 table.sort(nearest,function(a,b)return a.distance<b.distance end)
 local spotted,target={},nil
 for _,item in ipairs(nearest)do
  if not visible(observer,item.entity,2200,true)then continue end
  spotted[#spotted+1]=item.entity
  if not target and now>=(state.seen[item.entity]or 0)then target=item.entity end
  if #spotted>1 and target then break end
 end
 if #spotted>0 then state.nextFriendly,observer.GW4XChatterCombatAt=now+10,now end
 if target then
  local event=#spotted>1 and "contact_multiple" or VO.ClassifyEnemy(target)
  local played,length
  if event=="contact" then
   -- "Contact, three o'clock!" relative to where the speaker faces.
   local yaw=(target:WorldSpaceCenter()-observer:EyePos()):Angle().y
   local hour=math.Round(-math.AngleDifference(yaw,observer:EyeAngles().y)/30)%12
   played,length=VO.Play(observer,"contact_clock",hour==0 and 12 or hour)
   if played then event="contact_clock" end
  end
  if not played then played,length=VO.Play(observer,event) end
  if played then
   VO.Acknowledge(observer,length)
   for _,enemy in ipairs(spotted)do state.seen[enemy]=now+30 end
   state.nextSight=now+6
   hook.Run("GW4XBattlechatterThreat",observer,event,target)
   return true
  end
 end
 return false
end
function VO.CheckTeammates(observer,candidates)
 if not living(observer)then return false end
 local state,now=stateFor(observer),CurTime()
 if now<(state.nextFriendly or 0)then return false end
 local factions=CoDHUD and CoDHUD.Factions
 if not factions or not factions.Relation then return false end
 for _,target in ipairs(candidates or player.GetAll())do
  if target==observer or not living(target)or factions.Relation(observer,target)~="friendly"then continue end
  local behind=observer:EyePos()-target:EyePos()
  if behind:LengthSqr()<1 or target:GetAimVector():Dot(behind:GetNormalized())>-.35 or not visible(observer,target,300,true)then continue end
  if not VO.Play(observer,"friendly_support")then return false end
  state.nextFriendly=now+35;stateFor(target).nextFriendly=now+10
  hook.Run("GW4XBattlechatterThreat",observer,"friendly_support",target)
  return true
 end
 return false
end
local function track(ent)
 if not IsValid(ent)then return end
 if ent:IsNPC()then npcs[ent]=true end
 if grenadeClasses[ent:GetClass()]then grenades[ent]=true end
end
hook.Add("InitPostEntity","GW4X.Battlechatter.PerceptionInit",function()
 initialized=true
 for _,ent in ipairs(ents.GetAll())do track(ent)end
end)
timer.Simple(0,function()
 initialized=true
 for _,ent in ipairs(ents.GetAll())do track(ent)end
end)
hook.Add("OnEntityCreated","GW4X.Battlechatter.PerceptionTrack",function(ent)
 if initialized then timer.Simple(0,function()track(ent)end)end
end)
hook.Add("EntityRemoved","GW4X.Battlechatter.PerceptionRemove",function(ent)
 grenades[ent],npcs[ent]=nil,nil
end)
for _,event in ipairs({"PlayerSpawn","PlayerDeath","PlayerDisconnected"})do
 hook.Add(event,"GW4X.Battlechatter.PerceptionReset",function(observer)observers[observer]=nil end)
end
timer.Create("GW4X.Battlechatter.Perception",0.2,0,function()
 local enabled=GetConVar("gw4x_battlechatter_server")
 if enabled and not enabled:GetBool()then return end
 local players=player.GetAll()
 if #players==0 then return end
 -- Nearby hazards are checked for everyone. Rotate four observers per tick;
 -- enemy counting stops after two visible targets and an eligible speaker target.
 for _,observer in ipairs(players)do VO.CheckGrenades(observer)end
 for _=1,math.min(4,#players)do
  cursor=cursor%#players+1
  if not VO.CheckEnemies(players[cursor])then VO.CheckTeammates(players[cursor])end
 end
end)
hook.Add("PostCleanupMap","GW4X.Battlechatter.PerceptionCleanup",function()
 grenades,npcs,observers={},{},setmetatable({},{__mode="k"})
 for _,ent in ipairs(ents.GetAll())do track(ent)end
end)
