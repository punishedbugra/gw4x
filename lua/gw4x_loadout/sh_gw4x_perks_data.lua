-- Static MW2 perk roster and artwork references for the GW4X loadout addon.
-- This file only defines data; it does not add perk selection or gameplay.

GW4X = GW4X or {}
GW4X.Loadouts = GW4X.Loadouts or {}

local LOADOUTS = GW4X.Loadouts
local ICON_ROOT = "gw4x_loadout/perks/"
local unlockLevels = {
	scavenger=13, bling=21, oma=45, hardline=9, coldblooded=25,
	dangerclose=33, scrambler=17, ninja=29, sitrep=37, laststand=41
}

-- Barracks easter egg: Unlock All bypasses every killstreak lock and perk requirement.
if CLIENT then
	CreateClientConVar("gw4x_unlock_all","0",true,true,"Bypass killstreak locks and perk requirements.")
	CreateClientConVar("gw4x_unlock_all_revealed","0",true,false)
end
function LOADOUTS.UnlockAll(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return false end
	if SERVER then return ply:GetInfoNum("gw4x_unlock_all",0)==1 end
	return ply==LocalPlayer() and GetConVar("gw4x_unlock_all"):GetBool()
end

function LOADOUTS.LockedPerkRank(ply,id)
	if LOADOUTS.UnlockAll(ply) then return end
	local level = unlockLevels[id]
	if not level then return end
	local rank = CoDHUD.mw2.Levels[level]
	if ply:GetNW2Float("CoDHUD_XP",0) < rank[2] then return level,rank end
end

local function perk(id, name, description, proDescription, icon)
	return {
		id = id,
		name = name,
		namePhrase = "gw4x.loadout.perk." .. id .. ".name",
		description = description,
		descriptionPhrase = "gw4x.loadout.perk." .. id .. ".description",
		proDescription = proDescription,
		proDescriptionPhrase = "gw4x.loadout.perk." .. id .. ".pro.description",
		icon = ICON_ROOT .. icon .. ".png",
		proIcon = ICON_ROOT .. icon .. "_upgrade.png"
	}
end

LOADOUTS.PerkRoster = {
	{
		id = "perk1",
		name = "Perk Slot 1",
		namePhrase = "gw4x.loadout.perk.slot.1",
		perks = {
			perk("marathon", "Marathon", "Unlimited sprint.", "Climb obstacles faster.", "specialty_marathon"),
			perk("sleightofhand", "Sleight of Hand", "Faster reloading.", "Aim down the sights faster.", "specialty_fastreload"),
			perk("scavenger", "Scavenger", "Full resupply from dead enemies.", "Start with extra magazines.", "specialty_scavenger"),
			perk("bling", "Bling", "2 primary weapon attachments.", "2 secondary weapon attachments.", "specialty_bling"),
			perk("oma", "One Man Army", "Swap classes at any time during a match.", "Change classes faster.", "specialty_one_man_army")
		}
	},
	{
		id = "perk2",
		name = "Perk Slot 2",
		namePhrase = "gw4x.loadout.perk.slot.2",
		perks = {
			perk("stoppingpower", "Stopping Power", "Increased bullet damage.", "Extra damage to vehicles.", "specialty_bulletdamage"),
			perk("lightweight", "Lightweight", "Move faster.", "Quick aim after sprinting.", "specialty_lightweight"),
			perk("hardline", "Hardline", "Killstreaks require 1 less kill.", "Deathstreaks require 1 less death.", "specialty_hardline"),
			perk("coldblooded", "Cold-Blooded", "Undetectable by UAV, air support, Sentry Guns, and thermal.", "No red name or crosshair when targeted.", "specialty_cold_blooded"),
			perk("dangerclose", "Danger Close", "Increases explosive weapons damage.", "Increased air support damage.", "specialty_danger_close")
		}
	},
	{
		id = "perk3",
		name = "Perk Slot 3",
		namePhrase = "gw4x.loadout.perk.slot.3",
		perks = {
			perk("commando", "Commando", "Increased melee distance.", "No falling damage.", "specialty_commando"),
			perk("steadyaim", "Steady Aim", "Increased hip-fire accuracy.", "Longer hold breath duration.", "specialty_bulletaccuracy"),
			perk("scrambler", "Scrambler", "Scrambles the enemy radar in a small radius.", "Delay enemy claymore explosions.", "specialty_scrambler"),
			perk("ninja", "Ninja", "Invisible to heartbeat sensors.", "Silent footsteps.", "specialty_ninja"),
			perk("sitrep", "SitRep", "Reveals enemy explosives and Tactical Insertions.", "Louder enemy footsteps.", "specialty_sitrep"),
			perk("laststand", "Last Stand", "Survive a normal death and pull out your pistol.", "Use equipment in Last Stand.", "specialty_pistoldeath")
		}
	}
}
function LOADOUTS.ClassPerks(classID,record)
 local result={}
 local preset=LOADOUTS.Classes[classID] or {}
 for index,slot in ipairs(LOADOUTS.PerkRoster) do
  local id=record and record.perks and record.perks[slot.id]
  if id==nil then
   local name=preset.perks and preset.perks[index] and preset.perks[index].name:gsub(" Pro$","")
   for _,perk in ipairs(slot.perks) do if perk.name==name then id=perk.id;break end end
  end
  result[slot.id]=id or ""
 end
 return result
end


LOADOUTS.ProChallenges = {
 marathon={26,"RUN_N_MILES",true},
 sleightofhand={120,"GET_N_SOH_KILLS"},
 scavenger={100,"PICKUP_N_SCAVENGER_PACKS"},
 bling={200,"GET_N_BLING_KILLS"},
 oma={120,"GET_N_KILLS_OMA"},
 stoppingpower={300,"GET_N_SP_KILLS"},
 lightweight={30,"SPRINT_N_MILES",true},
 hardline={40,"GET_N_KILLSTREAKS"},
 coldblooded={40,"KILL_N_KILLSTREAKS"},
 dangerclose={100,"GET_N_KS_EXPLOSIVE_KILLS"},
 commando={20,"GET_N_MELEE_KILLS"},
 steadyaim={80,"GET_N_HIPFIRE_KILLS"},
 scrambler={50,"GET_N_CLOSE_SC_KILLS"},
 ninja={50,"GET_N_CLOSE_DS_KILLS"},
 sitrep={120,"GET_N_DE_KILLS"},
 laststand={20,"GET_N_LASTSTAND_KILLS"}
}
LOADOUTS.ProRewardXP = 5000

function LOADOUTS.ProProgress(ply,id)
 return IsValid(ply) and ply:GetNW2Float("GW4X_ProProgress_"..id,0) or 0
end

function LOADOUTS.HasUnlockedPro(ply,id)
 local challenge=LOADOUTS.ProChallenges[id]
 return challenge~=nil and (LOADOUTS.UnlockAll(ply) or LOADOUTS.ProProgress(ply,id)>=challenge[1])
end
