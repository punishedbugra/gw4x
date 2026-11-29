-- GW4X loadout module entry point.

if SERVER then
	resource.AddFile("sound/gw4x/equipment/weap_flashbang_tone.wav")
	resource.AddFile("models/weapons/attachments/tactical/w_iw4_knife.mdl")
	resource.AddFile("sound/gw4x/equipment/pu_throwing_knife1.wav")
	for _, folder in ipairs({"equipment/throwing_knife", "equipment/tac_insert", "grenades/m84", "grenades/smoke", "grenades/gw4x", "grenades/semtex"}) do
		for _, root in ipairs({"models/weapons/" .. folder .. "/", "materials/models/weapons/" .. folder .. "/mc/"}) do
			for _, name in ipairs(file.Find(root .. "*", "GAME")) do resource.AddSingleFile(root .. name) end
		end
	end
	for _,name in ipairs({"knife.vmt","knife.vtf","knife_normal.vtf","knife_spec.vtf"})do resource.AddFile("materials/models/weapons/iw4/attachments/knife/"..name)end
	AddCSLuaFile("gw4x_loadout/cl_feedback.lua")
	for _, name in ipairs(file.Find("materials/gw4x_loadout/particles/*", "GAME")) do
		resource.AddSingleFile("materials/gw4x_loadout/particles/" .. name)
	end
	for _, pattern in ipairs({"grenade_explod_*.wav", "weap_expl_flash_bang*.wav"}) do
		for _, name in ipairs(file.Find("sound/gw4x/equipment/" .. pattern, "GAME")) do
			resource.AddSingleFile("sound/gw4x/equipment/" .. name)
		end
	end
	resource.AddSingleFile("materials/gw4x_loadout/equipment_hud/gasmask_overlay.png")
	resource.AddSingleFile("materials/gw4x_loadout/equipment_hud/hud_blastshield.png")
	for _,name in ipairs({"mp_painkiller_lp01","mp_item_blast_shield_off","mp_item_blast_shield_on","mp_player_join_gate","mp_player_leave_elec","mp_steal_class","scn_mp_tacinsert_flare_lift","scn_mp_tacinsert_flare_ignite","emt_flare_tacinsert_burn"})do resource.AddFile("sound/gw4x/equipment/"..name..".wav")end
	AddCSLuaFile("gw4x_loadout/cl_notifications.lua")
	AddCSLuaFile("gw4x_loadout/cl_controls.lua")
	AddCSLuaFile("gw4x_loadout/cl_class_preview.lua")
	for _, name in ipairs(file.Find("materials/gw4x_loadout/attachments/*.png", "GAME")) do
		resource.AddSingleFile("materials/gw4x_loadout/attachments/" .. name)
	end
	AddCSLuaFile("gw4x_loadout/cl_icon_crops.lua")
	AddCSLuaFile("autorun/client/cl_gw4x_perks_hud.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_loadout.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_equipment.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_flare_audio.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_mines.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_equipment_gameplay.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_actions.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_grenades.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_weapon_swap.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_perks_data.lua")
	AddCSLuaFile("gw4x_loadout/sh_gw4x_deathstreaks_data.lua")
	include("gw4x_loadout/sh_gw4x_loadout.lua")
	include("gw4x_loadout/sh_attachments.lua")
	include("gw4x_loadout/sh_weapon_rules.lua")
	include("gw4x_loadout/sh_gw4x_equipment.lua")
	include("gw4x_loadout/sh_gw4x_flare_audio.lua")
	include("gw4x_loadout/sh_gw4x_mines.lua")
	include("gw4x_loadout/sh_gw4x_equipment_gameplay.lua")
	include("gw4x_loadout/sh_gw4x_actions.lua")
	include("gw4x_loadout/sh_gw4x_grenades.lua")
	include("gw4x_loadout/sh_gw4x_weapon_swap.lua")
	include("gw4x_loadout/sh_gw4x_perks_data.lua")
	include("gw4x_loadout/sh_perk_gameplay.lua")
	include("gw4x_loadout/sh_gw4x_deathstreaks_data.lua")
	include("gw4x_loadout/sv_gw4x_loadout.lua")
	include("gw4x_loadout/sh_gw4x_rewards.lua")
	include("gw4x_loadout/sh_gw4x_last_stand.lua")
else
	include("gw4x_loadout/cl_feedback.lua")
	include("gw4x_loadout/cl_notifications.lua")
	include("gw4x_loadout/cl_controls.lua")
	include("gw4x_loadout/cl_class_preview.lua")
	include("gw4x_loadout/sh_gw4x_loadout.lua")
	include("gw4x_loadout/sh_attachments.lua")
	include("gw4x_loadout/sh_weapon_rules.lua")
	include("gw4x_loadout/sh_gw4x_equipment.lua")
	include("gw4x_loadout/sh_gw4x_flare_audio.lua")
	include("gw4x_loadout/sh_gw4x_mines.lua")
	include("gw4x_loadout/sh_gw4x_equipment_gameplay.lua")
	include("gw4x_loadout/sh_gw4x_actions.lua")
	include("gw4x_loadout/sh_gw4x_grenades.lua")
	include("gw4x_loadout/sh_gw4x_weapon_swap.lua")
	include("gw4x_loadout/sh_gw4x_perks_data.lua")
	include("gw4x_loadout/sh_perk_gameplay.lua")
	include("gw4x_loadout/sh_gw4x_deathstreaks_data.lua")
	include("gw4x_loadout/sh_gw4x_rewards.lua")
	include("gw4x_loadout/sh_gw4x_last_stand.lua")
end
