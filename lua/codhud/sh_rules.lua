-- Game Setup rules, shared by the editor and authoritative round logic.
GW4X.Rules={}
local R=GW4X.Rules
for _,name in ipairs({"Miniscule","Half","Double","Free","Seconds"}) do GW4X.Labels[name]="gw4x.rule."..name:lower() end
local yesno={{"Disabled",0},{"Enabled",1}}
R.Settings={
 lives={"0",{{"Unlimited",0},{"1",1},{"2",2},{"3",3},{"5",5},{"9",9}}},
 respawn={"0",{{"None",0},{"5 Seconds",5},{"10 Seconds",10},{"15 Seconds",15},{"30 Seconds",30}}},
 health={"100",{{"Miniscule",30},{"Half",50},{"Normal",100},{"Double",200}}},
 regen={"1",{{"None",0},{"Normal",1}}},spectating={"0",{{"Team Only",0},{"Free",1},{"Disabled",2}}},
 wave={"0",{{"None",0},{"5 Seconds",5},{"10 Seconds",10},{"15 Seconds",15}}},
 force={"1",yesno},headshots={"0",yesno},perks={"1",yesno},killstreaks={"1",yesno},hardcore={"0",yesno},thirdperson={"0",yesno},
 deathstreaks={"1",yesno},classes={"1",yesno}
}
for key,setting in pairs(R.Settings) do
 CreateConVar("gw4x_rule_"..key,setting[1],{FCVAR_ARCHIVE,FCVAR_REPLICATED},"GW4X match rule: "..key)
end
function R.Value(key) return GetConVar("gw4x_rule_"..key):GetFloat() end
function R.CountdownLocked()
 if SERVER then return CoDHUD_RoundStarting == true end
 return GetGlobalBool("GW4X_CountdownLocked", false)
end

local countdownAngles = setmetatable({}, {__mode = "k"})
local function countdownAngle(ply)
 if not R.CountdownLocked() or not ply:Alive() then
  countdownAngles[ply] = nil
  return
 end
 if not countdownAngles[ply] then countdownAngles[ply] = Angle(0,ply:EyeAngles().y,0) end
 return ply:GetNW2Angle("GW4X_CountdownView", countdownAngles[ply])
end

hook.Add("PlayerSpawn", "GW4X.Countdown.ResetView", function(ply) countdownAngles[ply] = nil end)
hook.Add("StartCommand", "GW4X.Countdown.Lock", function(ply, cmd)
 local angle = countdownAngle(ply)
 if not angle then return end
 cmd:ClearMovement()
 cmd:SetButtons(bit.band(cmd:GetButtons(), IN_SCORE))
 cmd:SetImpulse(0)
 cmd:SetMouseX(0)
 cmd:SetMouseY(0)
 cmd:SetMouseWheel(0)
 cmd:SetViewAngles(angle)
end)
hook.Add("PlayerSwitchWeapon", "GW4X.Countdown.Lock", function(ply, old)
 if IsValid(old) and (CLIENT or ply:IsFrozen()) and R.CountdownLocked() then return true end
end)

if CLIENT then
 hook.Add("InputMouseApply", "GW4X.Countdown.Lock", function(cmd)
  local ply = LocalPlayer()
  local angle = IsValid(ply) and countdownAngle(ply)
  if not angle then return end
  cmd:SetMouseX(0)
  cmd:SetMouseY(0)
  cmd:SetViewAngles(angle)
  return true
 end)
else
 function R.ResetCountdownView(ply)
  if not R.CountdownLocked() or not ply:Alive() then return end
  local angles = Angle(0,ply:EyeAngles().y,0)
  ply:SetNW2Angle("GW4X_CountdownView", angles)
  ply:SetEyeAngles(angles)
  ply:ViewPunchReset()
 end
 hook.Add("PlayerUse", "GW4X.Countdown.Lock", function()
  if R.CountdownLocked() then return false end
 end)
 hook.Add("CanPlayerSuicide", "GW4X.Countdown.Lock", function()
  if R.CountdownLocked() then return false end
 end)
end

function R.CanRespawn(ply)
 if ply:Team()==TEAM_SPECTATOR or CoDHUD_RoundEnding or ply.GW4XPostMatch
  or GW4X.Deployment and GW4X.Deployment.IsPending(ply) then return false end
 return not CoDHUD_RoundActive or (R.Value("lives")==0 or (ply.GW4XRoundDeaths or 0)<R.Value("lives"))
  and CurTime()>=(ply.GW4XRespawnAt or 0)
end
if SERVER then
 hook.Add("GW4XRoundStarted","GW4X.Rules.Reset",function()
  for _,ply in ipairs(player.GetAll()) do ply.GW4XRoundDeaths=0;ply.GW4XRespawnAt=0 end
 end)
 hook.Add("PlayerDeath","GW4X.Rules.Death",function(ply)
  if not CoDHUD_RoundActive or CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end
  ply.GW4XRoundDeaths=(ply.GW4XRoundDeaths or 0)+1
  local deadline=CurTime()+math.max(.7,R.Value("respawn"))
  local wave=R.Value("wave")
  if wave>0 then deadline=math.ceil(deadline/wave)*wave end
  ply.GW4XRespawnAt=deadline
 end)
 hook.Add("PlayerSpawn","GW4X.Rules.Health",function(ply)
  timer.Simple(0,function()
   if not IsValid(ply) or not ply:Alive() or not CoDHUD_RoundActive then return end
   local health=R.Value("hardcore")==1 and 30 or R.Value("health")
   ply:SetMaxHealth(health);ply:SetHealth(health)
  end)
 end)
 hook.Add("EntityTakeDamage","GW4X.Rules.Damage",function(ply,damage)
  if not CoDHUD_RoundActive or not ply:IsPlayer() then return end
  local attacker=damage:GetAttacker()
  if R.Value("headshots")==1 and IsValid(attacker) and attacker~=ply and (attacker:IsPlayer() or attacker:IsNPC())
   and (not damage:IsBulletDamage() or ply:LastHitGroup()~=HITGROUP_HEAD) then return true end
  ply.GW4XRegenAt=CurTime()+5
 end)
 hook.Add("PlayerDeathThink","GW4X.Rules.Respawn",function(ply)
  if not CoDHUD_RoundActive then return end
  if not R.CanRespawn(ply) or GW4X.Killcam and GW4X.Killcam.IsActive(ply) then return false end
  if R.Value("force")==1 then ply:Spawn();return false end
 end)
 local perkAliases = {
  coldblooded = {"specialty_coldblooded"},
  sleightofhand = {"specialty_quickdraw"},
  lightweight = {"specialty_fastsprintrecovery"},
  steadyaim = {"specialty_holdbreath"},
  ninja = {"specialty_quieter"},
  sitrep = {"specialty_selectivehearing"}
 }
 local function applyPerkFlags(ply)
  local loadouts = GW4X.Loadouts
  if not loadouts or not loadouts.HasPerk then return end
  for _, slot in ipairs(loadouts.PerkRoster) do
   for _, perk in ipairs(slot.perks) do
    local flag = string.GetFileFromFilename(perk.icon):gsub("%.png$", "")
    ply:SetNW2Bool("IW4Perk_" .. flag, loadouts.HasPerk(ply, perk.id))
    for _, extra in ipairs(perkAliases[perk.id] or {}) do
     ply:SetNW2Bool("IW4Perk_" .. extra, loadouts.HasPerk(ply, perk.id, perk.id ~= "coldblooded"))
    end
   end
  end
  ply:SetNW2Float("IW4MoveSpeedScale", loadouts.HasPerk(ply, "lightweight") and 1.1 or 1)
 end
 hook.Add("GW4XLoadoutApplied", "GW4X.Rules.Perks", applyPerkFlags)
 cvars.AddChangeCallback("gw4x_rule_perks", function()
  for _, ply in ipairs(player.GetAll()) do applyPerkFlags(ply) end
 end, "GW4X.Rules.Perks")
 timer.Create("GW4X.Rules.Players",.25,0,function()
  if not CoDHUD_RoundActive or CoDHUD_RoundEnding then return end
  local regen = not (IW4 and IW4.Enabled() and IW4.Setting("iw4_health_regen"))
   and R.Value("regen")==1 and R.Value("hardcore")==0
  local spectating = R.Value("spectating")
  local now = CurTime()
  for _,ply in player.Iterator() do
   if ply:Team()==TEAM_SPECTATOR and GW4X.Deployment then
    GW4X.Deployment.UpdateSpectator(ply)
    continue
   end
   local alive = ply:Alive()
   if regen and alive and now>=(ply.GW4XRegenAt or 0) and not ply:GetNW2Bool("IW4LastStand",false) then
    local health,maxHealth = ply:Health(),ply:GetMaxHealth()
    if health~=maxHealth then ply:SetHealth(math.min(maxHealth,health+math.max(1,maxHealth*.05))) end
   end
   if not alive and not (GW4X.Deployment and GW4X.Deployment.IsPending(ply)) and not (GW4X.Killcam and GW4X.Killcam.IsActive(ply)) then
    if spectating==2 then ply:Spectate(OBS_MODE_FIXED)
    elseif spectating==1 then
     if ply:GetObserverMode()~=OBS_MODE_ROAMING then ply:Spectate(OBS_MODE_ROAMING) end
    elseif spectating==0 then
     local target=ply:GetObserverTarget()
     if not IsValid(target) or CoDHUD.Factions.Relation(ply,target)~="friendly" then
      ply:Spectate(OBS_MODE_FIXED)
      for _,other in player.Iterator() do
       if other:Alive() and CoDHUD.Factions.Relation(ply,other)=="friendly" then ply:Spectate(OBS_MODE_IN_EYE);ply:SpectateEntity(other);break end
      end
     end
    end
   end
  end
 end)
else
 function R.HideHUD() return CoDHUD_RoundActiveCL and R.Value("hardcore")==1 and not (GW4X.Killcam and GW4X.Killcam.IsActive()) end
 hook.Add("Think","GW4X.Rules.Crosshair",function()
  local ply=LocalPlayer()
  local w=IsValid(ply) and ply:GetActiveWeapon()
  if not IsValid(w) or not w.CanDrawCrosshair or w.GW4XRuleCrosshair then return end
  w.GW4XRuleCrosshair=true
  local previous=w.CanDrawCrosshair
  w.CanDrawCrosshair=function(self)return not GW4X.Rules.HideHUD() and previous(self) end
 end)
 hook.Add("ShouldDrawLocalPlayer","GW4X.Rules.ThirdPerson",function()
  if CoDHUD_RoundActiveCL and R.Value("thirdperson")==1 and not (GW4X.Killcam and GW4X.Killcam.IsActive()) then return true end
 end)
 hook.Add("CalcView","GW4X.Rules.ThirdPerson",function(ply,pos,ang,fov)
  if IsValid(ply:GetNW2Entity("GW4X_StreakView")) then return end
  if not CoDHUD_RoundActiveCL or R.Value("thirdperson")~=1 or not ply:Alive() or GW4X.Killcam and GW4X.Killcam.IsActive() then return end
  local tr=util.TraceHull({start=pos,endpos=pos-ang:Forward()*100+ang:Right()*16,
   mins=Vector(-4,-4,-4),maxs=Vector(4,4,4),filter=ply,mask=MASK_SOLID})
  return {origin=tr.HitPos,angles=ang,fov=fov,drawviewer=true}
 end)
 hook.Add("HUDShouldDraw","GW4X.Rules.Hardcore",function(name)
  if CoDHUD_RoundActiveCL and R.Value("hardcore")==1 and name=="CHudCrosshair" then return false end
 end)
end
