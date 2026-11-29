-- Shared, server-validated equipment choices. IDs are stable saved-profile values.
local LOADOUTS = GW4X.Loadouts
LOADOUTS.EquipmentRoster = {
	{ id = "frag", name = "Frag", description = "Cookable frag grenades.", icon = "gw4x_loadout/equipment/cardicon_frag_grenade.png", count = 1, class = "gw4x_equipment_frag" },
	{ id = "semtex", name = "Semtex", description = "Timed sticky explosives.", icon = "gw4x_loadout/equipment/cardicon_semtex.png", count = 1, class = "gw4x_equipment_semtex" },
	{ id = "throwing_knife", name = "Throwing Knife", description = "Throw it and pick it back up.", icon = "gw4x_loadout/equipment/cardicon_throwing_knive.png", hudIcon = "gw4x/deaths/death_impale.png", count = 1, class = "gw4x_equipment_throwing_knife" },
	{ id = "tactical_insertion", name = "Tactical Insertion", description = "Choose where to respawn.", icon = "gw4x_loadout/equipment/cardicon_flare.png", count = 1, class = "gw4x_equipment_tactical_insertion" },
	{ id = "blast_shield", name = "Blast Shield", description = "Increased explosive resistance.", icon = "gw4x_loadout/equipment/cardicon_blast_shield.png", count = 1, class = "gw4x_equipment_blast_shield" },
	{ id = "claymore", name = "Claymore", description = "Proximity activated explosive mine.", icon = "gw4x_loadout/equipment/cardicon_claymore.png", count = 1, class = "gw4x_equipment_claymore" },
	{ id = "c4", name = "C4", description = "Remote detonation explosive.", icon = "gw4x_loadout/equipment/cardicon_c4.png", count = 1, class = "gw4x_equipment_c4" },
}
LOADOUTS.TacticalRoster = {
	{ id = "flash", name = "Flash Grenade x2", description = "Blinds and deafens target.", icon = "gw4x_loadout/equipment/weapon_flashbang.png", count = 2, class = "gw4x_equipment_flash" },
	{ id = "stun", name = "Stun Grenade x2", description = "Disorients and slows targets.", icon = "gw4x_loadout/equipment/weapon_concgrenade.png", count = 2, class = "gw4x_equipment_stun" },
	{ id = "smoke", name = "Smoke Grenade x1", description = "Smoke screen.", icon = "gw4x_loadout/equipment/weapon_smokegrenade.png", count = 1, class = "gw4x_equipment_smoke" },
}

-- Use the game's dedicated HUD silhouettes where supplied; menu cards remain
-- separate so their artwork is not substituted into the grenade counters.
local hudIcons = {
 frag = "mw2/hud/hud_us_grenade.png",
 throwing_knife = "gw4x/deaths/death_impale.png",
 tactical_insertion = "gw4x_loadout/equipment_hud/dpad_tacticalinsert.png",
 semtex = "gw4x_loadout/equipment_hud/hud_us_semtex.png",
 flash = "gw4x_loadout/equipment_hud/hud_us_flashgrenade.png",
 stun = "gw4x_loadout/equipment_hud/hud_us_stungrenade.png",
 smoke = "gw4x_loadout/equipment_hud/hud_us_smokegrenade.png",
 c4 = "gw4x_loadout/equipment_hud/hud_c4.png",
 blast_shield = "gw4x_loadout/equipment_hud/hud_blastshield.png",
 claymore = "gw4x_loadout/equipment_hud/hud_claymore.png"
}
for _, roster in ipairs({ LOADOUTS.EquipmentRoster, LOADOUTS.TacticalRoster }) do
 for _, entry in ipairs(roster) do entry.hudIcon = hudIcons[entry.id] or entry.icon end
end

function LOADOUTS.GetEquipmentEntry(slot, id)
 local roster = slot == "equipment" and LOADOUTS.EquipmentRoster or slot == "tactical" and LOADOUTS.TacticalRoster
 for _, entry in ipairs(roster or {}) do
  if entry.id == id or entry.name == id then return entry end
 end
end

function LOADOUTS.GetClassEquipment(classID, record, slot)
 local definition = LOADOUTS.Classes[classID] or {}
 local value = istable(record) and record[slot] or nil
 local entry = LOADOUTS.GetEquipmentEntry(slot, value)
 if entry or (classID or ""):StartWith("custom_") then return entry end
 value = slot == "equipment" and (definition.equipment or definition.lethal) or (definition.specialGrenade or definition.tactical)
 return LOADOUTS.GetEquipmentEntry(slot, value) or LOADOUTS.GetEquipmentEntry(slot, slot == "equipment" and "frag" or "stun")
end
