-- MW2 challenges (sh_challenge_data.lua): per-player progress, tier rewards and each challenge's condition,
-- following MW2's _missions.gsc. Weapon Marksman/Expert tiers stay in sv_logic, perk Pro in sh_perk_gameplay.
local CH=GW4X.Challenges
util.AddNetworkString("GW4X_ChallengeProgress")
local byRef={}
for _,category in ipairs(CH.Categories) do for _,row in ipairs(category) do byRef[row[1]]={row=row,category=category} end end

-- [[ PROGRESS ]] data/gw4x_challenges/<SteamID64 or "local">.json: {ref = count}
local folder,dirty="gw4x_challenges",{}
file.CreateDir(folder)
local function pathOf(ply)
 local id=ply:SteamID64()
 if not id or not id:match("^%d+$") or id=="0" then id="local" end
 return folder.."/"..id..".json"
end
local function progressOf(ply)
 if ply:IsBot() then return end
 ply.GW4XChallenges=ply.GW4XChallenges or util.JSONToTable(file.Read(pathOf(ply),"DATA") or "{}") or {}
 return ply.GW4XChallenges
end
local function save(ply) if dirty[ply] then dirty[ply]=nil;file.Write(pathOf(ply),util.TableToJSON(ply.GW4XChallenges)) end end
local function flush() for ply in pairs(dirty) do if IsValid(ply) then save(ply) end end;dirty={} end
timer.Create("GW4X.Challenges.Save",5,0,flush)
hook.Add("ShutDown","GW4X.Challenges.Save",flush)
hook.Add("PlayerDisconnected","GW4X.Challenges.Save",save)

local function send(ply,ref)
 local progress=progressOf(ply)
 if not progress then return end
 local refs={}
 if ref then refs[1]=ref else for key,value in pairs(progress) do if byRef[key] and value>0 then refs[#refs+1]=key end end end
 net.Start("GW4X_ChallengeProgress")
 net.WriteBool(ref==nil) -- a full list replaces what the client had
 net.WriteUInt(#refs,9)
 for _,key in ipairs(refs) do net.WriteString(key);net.WriteUInt(math.floor(progress[key] or 0),32) end
 net.Send(ply)
end
net.Receive("GW4X_ChallengeProgress",function(_,ply)
 if (ply.GW4XChallengeSyncAt or 0)>CurTime() then return end
 ply.GW4XChallengeSyncAt=CurTime()+2
 send(ply)
end)

local function level(ply)
 local xp,found=ply:GetNW2Float("CoDHUD_XP",0),1
 for index,data in ipairs(CoDHUD.mw2.Levels) do if xp>=data[2] then found=index end end
 return found
end
-- A category counts only once it is unlocked: its rank, or the first prestige for Prestige.
local function unlocked(ply,category)
 if GW4X.Loadouts and GW4X.Loadouts.UnlockAll and GW4X.Loadouts.UnlockAll(ply) then return true end
 if category.level<0 then return ply:GetNW2Int("CoDHUD_Prestige",0)>0 end
 return level(ply)>=category.level
end

-- Adds to a challenge. Every tier crossed shows MW2's challenge popup and gives its XP (cl_challenge.lua).
function CH.Add(ply,ref,amount,matchEnd)
 local entry=byRef[ref]
 if not IsValid(ply) or not ply:IsPlayer() or not entry or entry.row[6] then return end
 if not CoDHUD_RoundActive or CoDHUD_RoundStarting or CoDHUD_RoundEnding and not matchEnd then return end
 if not unlocked(ply,entry.category) then return end
 local progress=progressOf(ply)
 if not progress then return end
 local row,old=entry.row,progress[ref] or 0
 local tiers=row[5]
 if old>=tiers[#tiers-1] then return end
 local new=math.min(old+(amount or 1),tiers[#tiers-1])
 progress[ref],dirty[ply]=new,true
 for index=1,#tiers,2 do
  if old<tiers[index] and new>=tiers[index] then
   local tier=(index+1)/2
   net.Start("CoDHUD_Challenge_Generic")
   net.WriteString(ref.."_"..tier);net.WriteString(row[2]);net.WriteInt(row[4] and tier or 0,5)
   net.WriteString(row[3]);net.WriteInt(tiers[index],32);net.WriteInt(tiers[index+1],32)
   net.Send(ply)
  end
 end
 send(ply,ref)
end
local add=CH.Add

-- Reset All wipes everything; entering a prestige keeps the Prestige challenges.
hook.Add("GW4XResetAll","GW4X.Challenges.Reset",function(ply)
 local progress=progressOf(ply)
 if not progress then return end
 local keep=ply:GetNW2Int("CoDHUD_Prestige",0)>0
 for ref in pairs(progress) do
  if not (keep and byRef[ref] and byRef[ref].category.id=="prestige") then progress[ref]=nil end
 end
 dirty[ply]=true;save(ply);send(ply)
end)

-- [[ HELPERS ]]
local function enemy(a,b) return IsValid(a) and IsValid(b) and a~=b and CoDHUD.Factions.Relation(a,b)=="enemy" end
local function family(class) return class and GW4X.Loadouts and GW4X.Loadouts.GetWeaponFamily(class) end
local function flashed(ply) return ply:GetNW2Float("GW4X_FlashUntil",0)>CurTime() end
local function stunned(ply) return ply:GetNW2Float("GW4X_StunnedUntil",0)>CurTime() end
local function airborne(ent) return ent:IsPlayer() and not ent:IsOnGround() and ent:GetMoveType()==MOVETYPE_WALK and ent:WaterLevel()<2 end
local function kindOf(ent)
 if not IsValid(ent) then return end
 if ent:GetClass()=="npc_grenade_frag" then return "frag" end
 return ent.GetEquipmentKind and ent:GetEquipmentKind() or nil
end
local function score(ply) return CoDHUD.MatchStats.Score(ply) end
local function enemiesOf(ply)
 local list={}
 for _,other in player.Iterator() do if enemy(ply,other) and other:Team()~=TEAM_SPECTATOR then list[#list+1]=other end end
 return list
end
-- Suppressed weapons across the common bases (TFA, ArcCW/ARC9, plain SWEP fields).
local function silenced(weapon)
 if not IsValid(weapon) then return false end
 if weapon.GetSilenced and weapon:GetSilenced() then return true end
 if weapon.Silenced or weapon.Suppressed then return true end
 if weapon.GetBuff_Override and weapon:GetBuff_Override("Silencer") then return true end
 if weapon.GetProcessedValue then local ok,value=pcall(weapon.GetProcessedValue,weapon,"Silencer");if ok and value then return true end end
 return false
end
local carModel={"car","truck","van","vehicle","bus","taxi","jeep","hatchback","sedan"}
local function isCar(ent)
 if not IsValid(ent) then return false end
 local model=string.lower(ent:GetModel() or "")
 for _,word in ipairs(carModel) do if model:find(word,1,true) and not model:find("card",1,true) then return true end end
 return false
end
local streakKills={sentry_gun="ch_looknohands",predator_missile="ch_predator",precision_airstrike="ch_carpetbomber",
 harrier_strike="ch_yourefired",pave_low="ch_jollygreengiant",stealth_bomber="ch_thespirit",chopper_gunner="ch_cobracommander",ac130="ch_spectre"}
local helicopters={attack_helicopter=true,pave_low=true,chopper_gunner=true}
local finalKills={sentry_gun="ch_absentee",precision_airstrike="ch_finishingtouch",harrier_strike="ch_truelies",
 attack_helicopter="ch_og",pave_low="ch_transformer",stealth_bomber="ch_technokiller",chopper_gunner="ch_hidef",
 ac130="ch_deathfromabove",predator_missile="ch_dronekiller"}
local experts={assault_rifles="ch_expert_assault",submachine_guns="ch_expert_smg",light_machine_guns="ch_expert_lmg"}
local surgical={assault_rifles="ch_surgical_assault",submachine_guns="ch_surgical_smg",light_machine_guns="ch_surgical_lmg",sniper_rifles="ch_surgical_sniper"}
local multi={frag="ch_multifrag",claymore="ch_multiclaymore",c4="ch_multic4"}
local paybacks={frag="ch_bangforbuck",semtex="ch_timeismoney",throwing_knife="ch_atm",c4="ch_iamrich",claymore="ch_breakbank"}

-- [[ MATCH AND LIFE STATE ]]
local roundStartedAt,lastKill=0,nil
hook.Add("GW4XRoundStarted","GW4X.Challenges.Match",function()
 roundStartedAt,lastKill=CurTime(),nil
 for _,ply in player.Iterator() do ply.GW4XCHMatch={victims={},tango={},top=0,topRun=0,calls={}} end
end)
local function match(ply) ply.GW4XCHMatch=ply.GW4XCHMatch or {victims={},tango={},top=0,topRun=0,calls={}};return ply.GW4XCHMatch end
hook.Add("PlayerInitialSpawn","GW4X.Challenges.Join",function(ply) ply.GW4XCHJoinedAt=CurTime();progressOf(ply);timer.Simple(5,function() if IsValid(ply) then send(ply) end end) end)
hook.Add("PlayerSpawn","GW4X.Challenges.Life",function(ply)
 ply.GW4XCHBy,ply.GW4XCHHit=nil,nil
 ply.GW4XCHLife={spawned=CurTime(),longshots=0,air=0,brink=0,regens=0,melee=0,alone=0,victims={},shield=0,secondary=0,weapons={}}
end)
local function life(ply) ply.GW4XCHLife=ply.GW4XCHLife or {spawned=CurTime(),longshots=0,air=0,brink=0,regens=0,melee=0,alone=0,victims={},shield=0,secondary=0,weapons={}};return ply.GW4XCHLife end

-- [[ DAMAGE ]] what the last hit on a character was, for the kill that follows.
hook.Add("EntityTakeDamage","GW4X.Challenges.Hit",function(target,damage)
 local attacker,inflictor=damage:GetAttacker(),damage:GetInflictor()
 -- An explosive set off by someone else (shot, or caught in another blast) credits whoever set it off.
 local kind=kindOf(target)
 if (kind=="claymore" or kind=="c4" or kind=="semtex") and IsValid(attacker) and attacker:IsPlayer() then
  target.GW4XDetonatedBy=target.GW4XDetonatedBy or attacker
  if damage:IsExplosionDamage() then target.GW4XChainedBy=target.GW4XChainedBy or attacker end
  if damage:IsBulletDamage() then
   local trace=util.TraceLine({start=attacker:GetShootPos(),endpos=target:WorldSpaceCenter(),filter={attacker,target},mask=MASK_SOLID_BRUSHONLY})
   if trace.Hit then target.GW4XPenetratedBy=attacker end
  end
  return
 end
 if not (target:IsPlayer() or target:IsNPC() or target:IsNextBot()) then return end
 if target:IsPlayer() and damage:IsExplosionDamage() and target:GetNW2Bool("GW4X_BlastShield",false) then target.GW4XCHShieldHit=CurTime() end
 if not IsValid(attacker) or not attacker:IsPlayer() then return end
 local weapon=IsValid(inflictor) and inflictor:IsWeapon() and inflictor or (inflictor==attacker or damage:IsBulletDamage()) and attacker:GetActiveWeapon() or nil
 local bullet=damage:IsBulletDamage()
 local penetrated=false
 if bullet then
  local trace=util.TraceLine({start=attacker:GetShootPos(),endpos=damage:GetDamagePosition(),filter={attacker,target},mask=MASK_SOLID_BRUSHONLY})
  penetrated=trace.Hit and trace.Fraction<.98
 end
 -- What this attacker has hit the target with lately (It's Personal!, Fast Swap).
 local key=kindOf(inflictor) and "kind:"..kindOf(inflictor) or IsValid(weapon) and weapon:GetClass() or "other"
 target.GW4XCHBy=target.GW4XCHBy or setmetatable({},{__mode="k"})
 local before=target.GW4XCHBy[attacker] or {}
 target.GW4XCHBy[attacker]=before
 local melee=damage:IsDamageType(DMG_SLASH) or damage:IsDamageType(DMG_CLUB) or IsValid(inflictor) and inflictor:GetClass()=="weapon_gw4x_quickknife"
 target.GW4XCHHit={attacker=attacker,inflictor=inflictor,weapon=IsValid(weapon) and weapon or nil,bullet=bullet,melee=melee,
  explosive=damage:IsExplosionDamage(),impact=damage:IsDamageType(DMG_CRUSH) or damage:IsDamageType(DMG_CLUB),
  full=target:Health()>=target:GetMaxHealth(),penetrated=penetrated,time=CurTime(),before=table.Copy(before)}
 before[key]=CurTime()
 if target:IsPlayer() and enemy(attacker,target) then life(target).hurt=true end
 if bullet and IsValid(weapon) and enemy(attacker,target) then weapon.GW4XCHHits=(weapon.GW4XCHHits or 0)+1 end
end)
hook.Add("PostEntityTakeDamage","GW4X.Challenges.Shield",function(target,damage,took)
 -- The Numb: Painkiller soaked up a hit that would have killed (sh_perk_gameplay.lua).
 if target.GW4XNumbAt==CurTime() and target:IsPlayer() and target:Alive() then target.GW4XNumbAt=nil;add(target,"ch_thenumb") end
 -- Solid Steel: an explosion survived while the Blast Shield is up.
 if took and target.GW4XCHShieldHit==CurTime() and target:Alive() and enemy(damage:GetAttacker(),target) then add(target,"ch_masterblaster") end
end)

-- The Surgical / Mach 5 / Dictator / Perfectionist: a whole magazine fired with every round hitting an enemy.
hook.Add("EntityFireBullets","GW4X.Challenges.Magazine",function(ent,data)
 if not ent:IsPlayer() then return end
 local weapon=ent:GetActiveWeapon()
 if not IsValid(weapon) then return end
 local clip=weapon:Clip1()
 if clip>(weapon.GW4XCHClip or -1) then weapon.GW4XCHShots,weapon.GW4XCHHits=0,0 end
 weapon.GW4XCHShots=(weapon.GW4XCHShots or 0)+1
 timer.Simple(0,function()
  if not IsValid(weapon) or not IsValid(ent) then return end
  weapon.GW4XCHClip=weapon:Clip1()
  local ref=surgical[family(weapon:GetClass())]
  if ref and weapon:Clip1()==0 and weapon.GW4XCHShots>=math.max(1,weapon:GetMaxClip1()) and (weapon.GW4XCHHits or 0)>=weapon.GW4XCHShots then
   weapon.GW4XCHShots=-1000
   add(ent,ref)
  end
 end)
end)

-- [[ KILLS ]]
local function onKill(victim,inflictor,attacker)
 local hit=victim.GW4XCHHit
 victim.GW4XCHHit=nil
 local now=CurTime()
 local kind=kindOf(inflictor)
 -- Explosives someone else set off: Return to Sender, Counter-Claymore/C4, How the ?, Dominos.
 local setter=IsValid(inflictor) and inflictor.GW4XDetonatedBy
 if IsValid(setter) and setter:IsPlayer() then
  if victim==inflictor.GW4XThrower and enemy(setter,victim) then add(setter,"ch_returntosender") end
  if enemy(setter,victim) and victim~=setter then
   if kind=="claymore" then add(setter,"ch_counterclaymore") elseif kind=="c4" then add(setter,"ch_counterc4") end
   if inflictor.GW4XPenetratedBy==setter then add(setter,"ch_howthe") end
   if IsValid(inflictor.GW4XChainedBy) and inflictor.GW4XChainedBy==setter then add(setter,"ch_dominos") end
  end
 end
 -- A falling crate belongs to whoever called it in.
 if IsValid(inflictor) and inflictor:GetClass()=="gw4x_streak_crate" and GW4X.Killstreaks then attacker=GW4X.Killstreaks.OwnerOf(inflictor) end
 -- Radiation Sickness: nuked by an enemy (the round is already ending by then).
 if IsValid(inflictor) and inflictor.Definition and inflictor.Definition.kind=="nuke" and victim:IsPlayer() and enemy(attacker,victim) then add(victim,"ch_radiationsickness",1,true) end
 if not IsValid(attacker) or not attacker:IsPlayer() or not enemy(attacker,victim) then return end
 local L,M=life(attacker),match(attacker)
 local streak=IsValid(inflictor) and inflictor.GW4XKillstreak and inflictor.Definition and inflictor.Definition.id
 local crate=IsValid(inflictor) and inflictor:GetClass()=="gw4x_streak_crate"
 local weapon=hit and hit.weapon or IsValid(inflictor) and inflictor:IsWeapon() and inflictor or nil
 local class=IsValid(weapon) and weapon:GetClass() or nil
 local group=family(class)
 local bullet=hit and hit.bullet and not streak
 local headshot=bullet and victim.LastHitGroup and victim:LastHitGroup()==HITGROUP_HEAD
 local knife=IsValid(inflictor) and inflictor:GetClass()=="weapon_gw4x_quickknife"
 local melee=knife or hit and hit.melee and not kind and not streak
 local down=attacker:GetNW2Bool("IW4LastStand",false)
 local semtexOn=kind=="semtex" and inflictor.GW4XCarrier
 local payback=attacker.GW4XCHLastKiller==victim
 local distance=attacker:GetPos():Distance(victim:GetPos())

 -- Equipment
 if kind=="frag" then add(attacker,"ch_grenadekill") end
 if kind=="throwing_knife" then
  add(attacker,"ch_carnie")
  for used,at in pairs(hit and hit.before or {}) do
   if used~="kind:throwing_knife" and now-at<=10 then add(attacker,"ch_its_personal") break end
  end
  if flashed(attacker) or stunned(attacker) then add(attacker,"ch_didyouseethat") end
 end
 if kind=="claymore" then add(attacker,"ch_claymoreshot") elseif kind=="c4" then add(attacker,"ch_c4shot");if down then add(attacker,"ch_clickclickboom") end end
 if kind=="frag" and inflictor.GW4XMartyrdom and not inflictor.GW4XThrownBack then add(attacker,"ch_martyr") end
 -- Martyrdoh!: the victim was still holding a cooked frag.
 local held=victim:IsPlayer() and victim:GetActiveWeapon()
 if IsValid(held) and held.EquipmentID=="frag" and held:GetNW2Float("GW4X_PrimedAt",0)>0 and not held:GetNW2Bool("GW4X_Released",false) then add(attacker,"ch_no") end
 -- Sidekick and Renaissance Man, per life.
 if class and class==(attacker.GW4XAppliedLoadout or {}).secondary then L.secondary=L.secondary+1;if L.secondary==3 then add(attacker,"ch_sidekick") end end
 local used=streak or kind or class
 if used and not L.weapons[used] then L.weapons[used]=true;if table.Count(L.weapons)==3 then add(attacker,"ch_renaissance") end end
 -- Avenger: killed whoever just killed a teammate.
 local mate=victim.GW4XCHMateKill
 if mate and IsValid(mate.victim) and mate.victim~=attacker and now-mate.time<=5 and CoDHUD.Factions.Relation(attacker,mate.victim)=="friendly" then add(attacker,"ch_avenger") end
 if victim:IsPlayer() then attacker.GW4XCHMateKill={victim=victim,time=now} end
 -- Riot Shield melee: Shield Veteran, Smasher (3 in one life) and Back-Smasher (from behind, as MW2: facing within 30 degrees).
 if melee and group=="riot_shield" then
  add(attacker,"ch_shieldvet")
  L.shield=L.shield+1;if L.shield==3 then add(attacker,"ch_smasher") end
  if math.abs(math.AngleDifference(victim:EyeAngles().y,attacker:EyeAngles().y))<30 then add(attacker,"ch_backsmasher") end
 end
 -- Infected spreads by knife from anyone wearing its title; STD goes to whoever knifes someone wearing that one.
 if knife and attacker:GetNW2String("GW4X_CallsignBanner","")=="cardtitle_infected" then add(victim,"ch_infected") end
 if knife and victim:GetNW2String("GW4X_CallsignBanner","")=="cardtitle_plague" then add(attacker,"ch_plague") end
 if attacker.GW4XInsertedAt and attacker.GW4XInsertedAt>=L.spawned-.1 and now-attacker.GW4XInsertedAt<=5 then add(attacker,"ch_jackinthebox") end
 if victim:IsPlayer() and victim.GW4XInsertedAt and victim.GW4XCHLife and victim.GW4XInsertedAt>=victim.GW4XCHLife.spawned-.1 then add(attacker,"ch_tacticaldeletion") end
 -- Basic Training
 if bullet and group=="sniper_rifles" and hit.full then add(attacker,"ch_ghillie") end
 if IW4 and IW4.IsProne and IW4.IsProne(attacker) then add(attacker,"ch_proneshot") elseif attacker:Crouching() then add(attacker,"ch_crouchshot") end
 if bullet and hit.penetrated then add(attacker,"ch_xrayvision") end
 -- Precision
 if headshot and experts[group] then add(attacker,experts[group]) end
 if IsValid(inflictor) and not inflictor:IsPlayer() then
  inflictor.GW4XCHKills=(inflictor.GW4XCHKills or 0)+1
  if victim==semtexOn then inflictor.GW4XCHCarrierKilled=true end
  if inflictor.GW4XCHKills==2 then
   if multi[kind] then add(attacker,multi[kind]) end
   if not kind and not streak and not inflictor:IsWeapon() and group=="launchers" then add(attacker,"ch_multirpg") end
  end
  if kind=="semtex" and inflictor.GW4XCHKills>=2 and inflictor.GW4XCHCarrierKilled and not inflictor.GW4XCHHug then
   inflictor.GW4XCHHug=true;add(attacker,"ch_grouphug")
  end
 end
 local tick=engine.TickCount()
 if bullet then
  if attacker.GW4XCHTick==tick then
   attacker.GW4XCHTickKills=attacker.GW4XCHTickKills+1
   attacker.GW4XCHTickHeads=attacker.GW4XCHTickHeads+(headshot and 1 or 0)
  else attacker.GW4XCHTick,attacker.GW4XCHTickKills,attacker.GW4XCHTickHeads=tick,1,headshot and 1 or 0 end
  if attacker.GW4XCHTickKills==2 and group=="sniper_rifles" then add(attacker,"ch_collateraldamage") end
  if attacker.GW4XCHTickHeads==2 then add(attacker,"ch_allpro") end
 end
 if CoDHUD.MatchStats.Deaths(attacker)==0 and CoDHUD.MatchStats.Kills(attacker)>=10 then add(attacker,"ch_fearless") end
 if bullet and distance>1200 then L.longshots=L.longshots+1;if L.longshots==3 then add(attacker,"ch_nbk") end end
 if bullet and airborne(attacker) then L.air=L.air+1;if L.air==2 then add(attacker,"ch_airborne") end end
 -- Humiliation
 if kind=="frag" and inflictor.GW4XThrownBack then add(attacker,"ch_hotpotato") end
 if isCar(inflictor) then add(attacker,"ch_carbomb") end
 if knife and inflictor.GW4XBackstabTarget==victim then add(attacker,"ch_backstabber") end
 if stunned(attacker) then add(attacker,"ch_slowbutsure") end
 if kind=="frag" and inflictor.GW4XHeldBy==attacker then add(attacker,"ch_miserylovescompany") end
 if hit and hit.impact and not hit.explosive and IsValid(inflictor) then
  local projectile=string.lower(inflictor:GetClass())
  if kind=="frag" then add(attacker,"ch_thinkfast") elseif kind=="stun" then add(attacker,"ch_thinkfastconcussion")
  elseif kind=="flash" then add(attacker,"ch_thinkfastflash")
  elseif projectile:find("40mm",1,true) or projectile:find("m203",1,true) or projectile:find("gp25",1,true) or projectile:find("grenade_launcher",1,true) then add(attacker,"ch_ouch") end
 end
 M.victims[victim]=(M.victims[victim] or 0)+1
 if M.victims[victim]==5 then add(attacker,"ch_rival") end
 local cruelty=attacker.GW4XCHCruelty and attacker.GW4XCHCruelty[victim]
 local own=attacker.GW4XAppliedLoadout or {}
 if class and cruelty==class and own.primary~=class and own.secondary~=class then add(attacker,"ch_cruelty") end
 if victim:IsPlayer() then
  attacker.GW4XCHCruelty=attacker.GW4XCHCruelty or setmetatable({},{__mode="k"})
  local held=victim:GetActiveWeapon()
  attacker.GW4XCHCruelty[victim]=IsValid(held) and held:GetClass() or nil
 end
 if flashed(attacker) then add(attacker,"ch_blindfire") end
 if airborne(victim) then add(attacker,"ch_hardlanding") end
 local enemies=enemiesOf(attacker)
 if victim:IsPlayer() then
  M.tango[victim],L.victims[victim]=true,true
  local all,allLife=#enemies>=4,#enemies>=4
  for _,other in ipairs(enemies) do
   if not M.tango[other] then all=false end
   if not L.victims[other] then allLife=false end
  end
  if all then add(attacker,"ch_tangodown") end
  if allLife then add(attacker,"ch_extremecruelty") end
  -- Counter-MVP: the #1 player on the victim's side.
  local best=true
  for _,other in player.Iterator() do
   if other~=victim and other~=attacker and enemy(attacker,other) and score(other)>score(victim) then best=false break end
  end
  if best then M.top=M.top+1;if M.top==10 then add(attacker,"ch_countermvp") end end
 end
 -- Payback
 if payback then
  attacker.GW4XCHLastKiller=nil
  if headshot then add(attacker,"ch_colorofmoney") end
  if paybacks[kind] then add(attacker,paybacks[kind]) end
  if semtexOn==victim then add(attacker,"ch_overdraft") end
  if attacker.GW4XCopycatLife then add(attacker,"ch_identitytheft") end
  if down then add(attacker,"ch_robinhood") end
 end
 if victim:IsPlayer() then victim.GW4XCHLastKiller=attacker end
 -- Elite
 if attacker:Health()<=attacker:GetMaxHealth()*.35 then L.brink=L.brink+1;if L.brink==3 then add(attacker,"ch_thebrink") end end
 if group=="handguns" then
  for used,at in pairs(hit and hit.before or {}) do
   local usedGroup=not used:find("^kind:") and family(used)
   if usedGroup and usedGroup~="handguns" and now-at<=10 then add(attacker,"ch_fastswap") break end
  end
 end
 if kind=="frag" and inflictor.GW4XPrimedAt and (inflictor.GW4XReleasedAt or now)-inflictor.GW4XPrimedAt>=1 then add(attacker,"ch_masterchef") end
 if semtexOn and semtexOn~=attacker and IsValid(semtexOn) and semtexOn:IsPlayer() and CoDHUD.Factions.Relation(attacker,semtexOn)=="friendly" then add(attacker,"ch_resourceful") end
 if knife then
  local empty=true
  for _,owned in ipairs(attacker:GetWeapons()) do
   local ownedClass=owned:GetClass()
   if ownedClass~="weapon_gw4x_quickknife" and not ownedClass:find("gw4x_equipment",1,true) and owned:GetPrimaryAmmoType()>=0
    and (owned:Clip1()>0 or attacker:GetAmmoCount(owned:GetPrimaryAmmoType())>0) then empty=false break end
  end
  if empty then add(attacker,"ch_survivor") end
 end
 if CoDHUD_ActiveGamemode~="dm" then
  local alone,mates=true,0
  for _,other in player.Iterator() do
   if other~=attacker and other:Team()~=TEAM_SPECTATOR and CoDHUD.Factions.Relation(attacker,other)=="friendly" then
    mates=mates+1;if other:Alive() then alone=false break end
   end
  end
  if alone and mates>0 then L.alone=L.alone+1;if L.alone==3 then add(attacker,"ch_enemyofthestate") end end
 end
 -- Intimidation
 if victim:IsPlayer() then
  M.omni=M.omni or {}
  M.omni[victim]=now
  local all=#enemies>=4
  for _,other in ipairs(enemies) do if now-(M.omni[other] or -100)>10 then all=false break end end
  if all then add(attacker,"ch_omnicide") end
  local top=true
  for _,other in player.Iterator() do if other~=victim and other~=attacker and score(other)>score(victim) then top=false break end end
  M.topRun=top and M.topRun+1 or 0
  if M.topRun==3 then add(attacker,"ch_thebiggertheyare") elseif M.topRun==5 then add(attacker,"ch_thehardertheyfall") end
  local K=GW4X.Killstreaks
  if K and K.NearReward and victim:GetNW2Int("GW4X_Killstreak",0)+1>=10 and K.NearReward(victim) then add(attacker,"ch_thedenier") end
 end
 if streak and IsValid(inflictor) then
  local source=inflictor.GW4XCall or IsValid(inflictor.Launcher) and inflictor.Launcher.GW4XCall or inflictor
  attacker.GW4XCHStreakKills=attacker.GW4XCHStreakKills or setmetatable({},{__mode="k"})
  local count=(attacker.GW4XCHStreakKills[source] or 0)+1
  attacker.GW4XCHStreakKills[source]=count
  if count==10 then add(attacker,"ch_crabmeat") end
  if count==5 and streak=="precision_airstrike" then add(attacker,"ch_carpetbomb") end
  if count==6 and streak=="stealth_bomber" then add(attacker,"ch_redcarpet") end
  if count==5 and streak=="predator_missile" then add(attacker,"ch_reaper") end
 end
 if melee then L.melee=L.melee+1;if L.melee==3 then add(attacker,"ch_slasher") end else L.melee=0 end
 -- Prestige
 if crate then add(attacker,"ch_heads_up") end
 if streakKills[streak] then add(attacker,streakKills[streak]) end
 if helicopters[streak] then add(attacker,"ch_choppervet") end
 if knife then add(attacker,"ch_knifevet") end
 if down then add(attacker,"ch_laststandvet") end
 if bullet and silenced(weapon) then add(attacker,"ch_stealth") end
 if victim:IsPlayer() and stunned(victim) then add(attacker,"ch_concussionvet") end
 if victim:IsPlayer() and flashed(victim) then add(attacker,"ch_flashbangvet") end
 -- Finishing Moves: kept until the match ends; the last enemy kill is the game-winning killcam.
 lastKill={attacker=attacker,streak=streak,crate=crate,knife=kind=="throwing_knife",
  shield=melee and group=="riot_shield",stick=semtexOn==victim,down=down or attacker:GetNW2String("GW4X_Deathstreak","")=="final_stand",payback=payback}
end
hook.Add("PlayerDeath","GW4X.Challenges.Kill",function(victim,inflictor,attacker) onKill(victim,inflictor,attacker) end)
hook.Add("OnNPCKilled","GW4X.Challenges.Kill",function(victim,attacker,inflictor) onKill(victim,inflictor,attacker) end)

-- Goodbye (fatal fall of 30 ft or more) and Base Jump (survive 15 ft or more); 1 ft = 12 units.
local function fallSpeed(feet) return math.sqrt(2*GetConVar("sv_gravity"):GetFloat()*feet*12) end
hook.Add("OnPlayerHitGround","GW4X.Challenges.Fall",function(ply,_,_,speed)
 ply.GW4XCHFall=speed
 life(ply).air=0
 if speed>=fallSpeed(15) then timer.Simple(.2,function() if IsValid(ply) and ply:Alive() then add(ply,"ch_basejump") end end) end
end)
hook.Add("DoPlayerDeath","GW4X.Challenges.Goodbye",function(ply,_,damage)
 if damage:IsFallDamage() and (ply.GW4XCHFall or 0)>=fallSpeed(30) then add(ply,"ch_goodbye") end
end)
hook.Add("PropBreak","GW4X.Challenges.Vandalism",function(attacker,prop) if IsValid(attacker) and attacker:IsPlayer() and isCar(prop) then add(attacker,"ch_vandalism") end end)
hook.Add("GW4XAssist","GW4X.Challenges.Assist",function(ply) add(ply,"ch_assists") end)
hook.Add("GW4XFinalStandSurvived","GW4X.Challenges.LivingDead",function(ply) add(ply,"ch_livingdead") end)
hook.Add("GW4XCrateHijacked","GW4X.Challenges.Hijacker",function(ply) add(ply,"ch_hijacker") end)
-- The Loner (10 kills with no rewards selected) and 6 Fears 7 (rewards selected at 7, 8 and 9 kills, all earned).
hook.Add("GW4XKillstreakCount","GW4X.Challenges.Streak",function(ply,kills,selected)
 local costs={}
 for _,id in ipairs(selected) do local reward=GW4X.Killstreaks.ByID[id];if reward then costs[reward.cost]=true end end
 if kills==10 and #selected==0 then add(ply,"ch_theloner") end
 if kills==9 and costs[7] and costs[8] and costs[9] then add(ply,"ch_6fears7") end
end)
hook.Add("GW4XSemtexStuck","GW4X.Challenges.Semtex",function(owner,target) if IsValid(target) and target:IsPlayer() and enemy(owner,target) then add(owner,"ch_bullseye") end end)
-- Flyswatter: an enemy helicopter shot down.
hook.Add("GW4XKillstreakDestroyed","GW4X.Challenges.Flyswatter",function(attacker,aircraft)
 if helicopters[aircraft.Definition and aircraft.Definition.id] and IsValid(attacker) and attacker:IsPlayer() and enemy(attacker,aircraft:GetStreakOwner()) then add(attacker,"ch_flyswatter") end
end)
-- Darkbringer (Tactical Insertions) and Backdraft (any enemy equipment).
hook.Add("Initialize","GW4X.Challenges.Equipment",function()
 local L=GW4X.Loadouts
 local destroyed=L and L.EquipmentDestroyed
 if not destroyed then return end
 L.EquipmentDestroyed=function(ply,equipment)
  destroyed(ply,equipment)
  local owner=equipment.GW4XThrower or equipment:GetOwner()
  if not IsValid(ply) or not ply:IsPlayer() or not enemy(ply,owner) then return end
  add(ply,"ch_backdraft")
  if kindOf(equipment)=="tactical_insertion" then add(ply,"ch_darkbringer") end
 end
end)

-- Killstreak calls
local calls={uav={"ch_uav","ch_uavs"},counter_uav={"ch_counter_uav","ch_uavs"},care_package={"ch_airdrop",{"ch_airdrops",1}},
 sentry_gun={"ch_sentry",{"ch_airdrops",1}},predator_missile={"ch_predator_missile"},precision_airstrike={"ch_precision_airstrike","ch_airstrikes"},
 harrier_strike={"ch_harrier_strike","ch_airstrikes"},attack_helicopter={"ch_helicopter","ch_helicopters"},emergency_airdrop={"ch_airdrop_mega",{"ch_airdrops",4}},
 pave_low={"ch_helicopter_flares","ch_helicopters"},stealth_bomber={"ch_stealth_airstrike","ch_airstrikes"},
 chopper_gunner={"ch_helicopter_minigun","ch_helicopters"},ac130={"ch_ac130"},emp={"ch_emp"},tactical_nuke={"ch_nuke"}}
local perMatch={uav={"uav",3,"ch_nosecrets"},counter_uav={"cuav",3,"ch_sunblock"},precision_airstrike={"air",2,"ch_afterburner"},
 stealth_bomber={"air",2,"ch_afterburner"},harrier_strike={"air",2,"ch_afterburner"},attack_helicopter={"heli",2,"ch_airsuperiority"},
 pave_low={"heli",2,"ch_airsuperiority"},chopper_gunner={"heli",2,"ch_airsuperiority"}}
local function teamScore(ply,own)
 local total=0
 for _,other in player.Iterator() do
  local relation=other==ply and "friendly" or CoDHUD.Factions.Relation(ply,other)
  if (own and relation=="friendly") or (not own and relation=="enemy") then total=total+CoDHUD.MatchStats.Kills(other) end
 end
 return total
end
hook.Add("GW4XKillstreakUsed","GW4X.Challenges.Calls",function(ply,id)
 for _,entry in ipairs(calls[id] or {}) do
  if istable(entry) then add(ply,entry[1],entry[2]) else add(ply,entry) end
 end
 local limit=perMatch[id]
 if limit then
  local M=match(ply)
  M.calls[limit[1]]=(M.calls[limit[1]] or 0)+1
  if M.calls[limit[1]]==limit[2] then add(ply,limit[3]) end
 end
 if id=="tactical_nuke" and CoDHUD_ActiveGamemode~="dm" and teamScore(ply,true)<teamScore(ply,false) then add(ply,"ch_wopr") end
end)
-- Wargasm: all three selected rewards earned within 20 seconds.
hook.Add("GW4XKillstreakEarned","GW4X.Challenges.Wargasm",function(ply,id)
 local earned=ply.GW4XCHEarned or {}
 ply.GW4XCHEarned=earned
 earned[id]=CurTime()
 local count=0
 for _,at in pairs(earned) do if CurTime()-at<=20 then count=count+1 end end
 if count>=3 then add(ply,"ch_wargasm") end
end)

-- Survivalist (5 minutes alive), Invincible (5 health regenerations after enemy damage), The Brink reset.
timer.Create("GW4X.Challenges.Life",.5,0,function()
 if not CoDHUD_RoundActive or CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end
 for _,ply in player.Iterator() do
  if ply:Alive() and ply.GW4XCHLife then
   local L=ply.GW4XCHLife
   if not L.survived and CurTime()-L.spawned>=300 then L.survived=true;add(ply,"ch_survivalist") end
   if ply:Health()>=ply:GetMaxHealth() then
    if L.hurt then L.hurt=false;L.regens=L.regens+1;if L.regens==5 then add(ply,"ch_invincible") end end
   end
   if ply:Health()>ply:GetMaxHealth()*.35 then L.brink=0 end
  end
 end
end)

-- [[ MATCH END ]] Operations, Flawless, Star Player and the game-winning killcam.
hook.Add("GW4XRoundEnded","GW4X.Challenges.MatchEnd",function(winner)
 local players={}
 for _,ply in player.Iterator() do
  if ply:Team()~=TEAM_SPECTATOR and not ply:IsBot() then players[#players+1]=ply end
 end
 table.sort(players,function(a,b) return score(a)>score(b) end)
 local ffa=CoDHUD_ActiveGamemode=="dm"
 local hardcore=GW4X.Rules and GW4X.Rules.Value("hardcore")==1
 for place,ply in ipairs(players) do
  local won=winner and winner~="" and (ffa and place==1 or not ffa and ply:GetNW2String("CoDHUD_Faction","")==winner)
  local full=(ply.GW4XCHJoinedAt or 0)<=roundStartedAt+1
  if ffa and place<=3 then add(ply,"ch_victor_dm",1,true) end
  if not ffa and won then add(ply,"ch_teamplayer",1,true);if hardcore then add(ply,"ch_teamplayer_hc",1,true) end end
  if not ffa and place==1 then add(ply,"ch_mvp_tdm",1,true);if hardcore and won then add(ply,"ch_mvp_thc",1,true) end end
  local kills,deaths=CoDHUD.MatchStats.Kills(ply),CoDHUD.MatchStats.Deaths(ply)
  if full and deaths==0 then add(ply,"ch_flawless",1,true) end
  if full and kills>=5 and kills>=deaths*5 then add(ply,"ch_starplayer",1,true) end
 end
 local final=lastKill
 lastKill=nil
 if not final or not IsValid(final.attacker) then return end
 local ply=final.attacker
 local won=ffa and players[1]==ply or not ffa and winner==ply:GetNW2String("CoDHUD_Faction","")
 if not won then return end
 add(ply,"ch_theedge",1,true)
 if final.crate then add(ply,"ch_droppincrates",1,true) end
 if finalKills[final.streak] then add(ply,finalKills[final.streak],1,true) end
 if final.knife then add(ply,"ch_unbelievable",1,true) end
 if final.shield then add(ply,"ch_owned",1,true) end
 if final.stick then add(ply,"ch_stickman",1,true) end
 if final.down then add(ply,"ch_lastresort",1,true) end
 if final.payback then add(ply,"ch_moneyshot",1,true) end
end)
