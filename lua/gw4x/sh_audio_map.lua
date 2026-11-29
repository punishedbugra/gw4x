-- Keys are Source sample paths. Numbered families use * for the trailing sample index.
-- MW2 filenames are relative to sound/gw4x/audio and omit the .wav extension.
-- Variant syntax: filename with *, count, optional first index, optional zero-pad width.
local exact, families, loops = {}, {}, {}

local function add(target, sample, ...)
 for i = 1, select("#", ...) do target[select(i, ...)] = sample end
end
local function path(sample, ...)
 add(exact, sample, ...)
end
local function family(samples, ...)
 add(families, samples, ...)
end
local function loop(sample, ...)
 add(loops, sample .. "_loop", ...)
end

path("mouse_ylover", "buttons/button15", "common/wpn_select",
 "garrysmod/ui_hover", "ui/buttonrollover")
path("mouse_ylselect", "buttons/button9", "buttons/button10", "common/wpn_hudon",
 "garrysmod/ui_click", "ui/buttonclick", "buttons/weapon_confirm")
path("ui_over_v2", "buttons/button19", "ui/buttonclickrelease")
path("ui_screen_out1", "garrysmod/ui_return", "common/wpn_hudoff")
path("ui_text_beep1", "ui/hint", "garrysmod/content_downloaded", "common/talk")
path("ui_so_star_1", "ui/achievement_earned", "items/gift_pickup")
path("ui_screen_in1", "ui/freeze_cam")
path("ui_over_v2", "common/wpn_denyselect", "common/use_deny", "buttons/weapon_cant_buy", "buttons/combine_button_locked")
path("switch_auto_lights_on1", "buttons/lightswitch2", "items/flashlight1")
path("night_vision_on", "items/nvg_on", "items/equip_nvg")
path("night_vision_off", "items/nvg_off")
family("keypad_press0*:6", "buttons/button*", "buttons/blip*", "buttons/combine_button*")
path("elev_bell_ding1", "buttons/bell1", "plats/elevbell1")
family("foly_gear_rattle_walk*:6", "buttons/lever*")
path("mp_scavenger_pack_pickup", "items/ammo_pickup", "items/ammopickup")
path("pu_weapon01", "items/itempickup")
path("mp_defuse", "items/defuser_equip", "weapons/c4/c4_disarm")
path("land_damage01", "player/pl_fallpain1")
path("land_damage02", "player/pl_fallpain3")
family("land_damage0*:2", "player/pl_fallpain*")
family("mrk_breathing0*:3", "player/breathe*")
path("mrk_sprintbreathing4", "player/suit_sprint")
family("mrk_breathing_hurt*:7:10", "player/pl_pain*", "player/pl_burnpain*")
path("mrk_heartbeat_01", "player/heartbeat1")
family("mrk_headshot_*:2:5", "player/headshot*", "player/bhit_helmet-*")
family({"bullet_imp_body_sharp_stereo", "bullet_imp_body_gear_stereo", "bullet_imp_body_big_stereo"}, "player/damage*")
family("bullet_imp_body_armor_stereo", "player/kevlar*")
family("foot_water_shallow*:5", "player/pl_wade*")
family("bodyfall_water0*:3", "ambient/water/water_splash*")
family("shell_bounce_sm0*:8", "player/pl_shell*")
local steps = {
 stone = {"concrete", "tile"}, wood = {"wood", "woodpanel"},
 metal = {"metal", "metalgrate", "chainlink", "duct", "ladder"}, dirt = {"dirt", "gravel"},
 grass = {"grass"}, leaves = {"foliage"}, snow = {"snow"}, carpet = {"carpet"}, mud = {"mud"}
}
for surface, names in pairs(steps) do
 for _, name in ipairs(names) do family("foot_" .. surface .. "0*:4", "player/footsteps/" .. name .. "*") end
end
family("mrk_foot_dirtsand0*:4", "player/footsteps/sand*")
family("foot_water_shallow*:3", "player/footsteps/slosh*", "player/footsteps/wade*")
path("foot_carpet01", "player/footsteps/rubber")
family("foot_glass_dirt0*:4", "physics/glass/glass_sheet_step*", "ambient/materials/footsteps_glass*")
family("foot_metal0*:4", "physics/metal/metal_box_footstep*", "physics/metal/weapon_footstep*")
family("foot_wood0*:4", "physics/wood/wood_box_footstep*")
family("foot_stone0*:4", "physics/plaster/ceiling_tile_step*", "physics/plaster/drywall_footstep*")

family("bodyfall_stone0*:5", "physics/body/body_medium_impact_hard*", "physics/body/body_medium_impact_soft*")
family("bodyfall_dirt0*:5", "physics/flesh/flesh_impact_hard*", "physics/flesh/flesh_bloody_impact_hard*", "physics/flesh/flesh_squishy_impact_hard*")
family({"bullet_imp_body_sharp_stereo", "bullet_imp_body_sharp_bld_stereo", "bullet_imp_body_big_stereo"}, "physics/flesh/flesh_impact_bullet*")
family("bullet_imp_body_armor_stereo", "physics/flesh/flesh_strider_impact_bullet*")
family("impact_masonry_0*:9", "physics/concrete/concrete_impact_bullet*", "physics/plaster/ceiling_tile_impact_bullet*")
family("bullet_glass*:10:1:2", "physics/glass/glass_impact_bullet*")
family("bullet_canvas0*:9", "physics/cardboard/cardboard_box_impact_bullet*")
family("impact_dirt_0*:9", "physics/surfaces/sand_impact_bullet*")
family("impact_masonry_0*:9", "physics/surfaces/tile_impact_bullet*")
family("bullet_water0*:5", "physics/surfaces/underwater_impact_bullet*")
family("bullet_imp_crate0*:4", "physics/wood/wood_box_impact_bullet*")
family("impact_wood_0*:9", "physics/wood/wood_solid_impact_bullet*")
family("blt_imp_paintmetal_a*:10:1:2", "physics/metal/metal_sheet_impact_bullet*")
family("impact_metal_a0*:5", "physics/metal/metal_box_impact_bullet*", "physics/metal/metal_solid_impact_bullet*",
 "physics/metal/metal_computer_impact_bullet*")
family("physics_brick_0*:4", "physics/concrete/concrete_block_impact_hard*", "physics/concrete/concrete_impact_hard*",
 "physics/concrete/concrete_impact_soft*", "physics/concrete/boulder_impact_hard*", "physics/concrete/rock_impact_hard*",
 "physics/concrete/rock_impact_soft*", "physics/plaster/ceiling_tile_impact_hard*", "physics/plaster/ceiling_tile_impact_soft*",
 "physics/plaster/drywall_impact_hard*", "physics/plaster/drywall_impact_soft*")
family("dst_dirt_dbrs_0*_tmp:2", "physics/concrete/concrete_break*")
family("physics_cardboard_0*:3", "physics/cardboard/cardboard_box_impact_hard*", "physics/cardboard/cardboard_box_impact_soft*",
 "physics/cardboard/cardboard_box_shake*", "physics/cardboard/cardboard_cup_impact_hard*")
family("dest_cardboard_lrg0*:3", "physics/cardboard/cardboard_box_break*")
family("physics_bottle_0*:3", "physics/glass/glass_bottle_impact_hard*")
family("physics_glass_0*:4", "physics/glass/glass_impact_hard*", "physics/glass/glass_impact_soft*",
 "physics/glass/glass_sheet_impact_hard*", "physics/glass/glass_sheet_impact_soft*")
family("glass_window_pane_piece_break*:7", "physics/glass/glass_bottle_break*", "physics/glass/glass_cup_break*")
family({"dst_pot_break_01_tmp","dst_pot_break_02_tmp","dst_pot_break_03_tmp","dst_pot_break_04_tmp"}, "physics/glass/glass_pottery_break*")
family("glass_window_break_med*:3", "physics/glass/glass_largesheet_break*", "physics/glass/glass_sheet_break*")
family("physics_wood_0*:2", "physics/wood/wood_box_impact_hard*", "physics/wood/wood_box_impact_soft*",
 "physics/wood/wood_furniture_impact_soft*", "physics/wood/wood_panel_impact_hard*", "physics/wood/wood_plank_impact_hard*",
 "physics/wood/wood_plank_impact_soft*", "physics/wood/wood_solid_impact_hard*", "physics/wood/wood_solid_impact_soft*")
family("exp_wood_debris_close*:3", "physics/wood/wood_box_break*", "physics/wood/wood_crate_break*",
 "physics/wood/wood_furniture_break*", "physics/wood/wood_panel_break*", "physics/wood/wood_plank_break*")
family("exp_metal_debris_rattle*:3", "physics/metal/metal_large_debris*", "physics/metal/metal_box_break*",
 "physics/metal/metal_barrel_impact_hard*", "physics/metal/metal_barrel_impact_soft*", "physics/metal/metal_canister_impact_hard*",
 "physics/metal/metal_computer_impact_hard*", "physics/metal/metal_computer_impact_soft*", "physics/metal/metal_sheet_impact_hard*",
 "physics/metal/metal_sheet_impact_soft*", "physics/metal/metal_popcan_impact_hard*", "physics/metal/metal_popcan_impact_soft*",
 "physics/metal/paintcan_impact_hard*", "physics/metal/paintcan_impact_soft*", "physics/metal/soda_can_impact_hard*",
 "physics/metal/soda_can_impact_soft*", "weapons/debris*", "weapons/c4/c4_exp_deb*")
family("impact_metal_b0*:3", "physics/metal/metal_solid_impact_hard*", "physics/metal/metal_solid_impact_soft*",
 "physics/metal/metal_box_impact_hard*", "physics/metal/metal_box_impact_soft*", "physics/metal/metal_grate_impact_hard*",
 "physics/metal/metal_grate_impact_soft*", "physics/metal/metal_chainlink_impact_hard*", "physics/metal/metal_chainlink_impact_soft*",
 "physics/metal/chain_impact_hard*", "physics/metal/chain_impact_soft*", "phx/epicmetal_hard*", "phx/epicmetal_soft*", "phx/hmetal*")
family("obj_weapon_clip_0*:3", "physics/metal/weapon_impact_hard*", "physics/metal/weapon_impact_soft*")
family("phy_weapon_container_plastic*:4", "physics/plastic/plastic_box_impact_hard*", "physics/plastic/plastic_box_impact_soft*",
 "physics/plastic/plastic_barrel_impact_hard*", "physics/plastic/plastic_barrel_impact_soft*")

family("grenade_explo0*:2", "weapons/explode*", "weapons/hegrenade/explode*", "ambient/explosions/exp*",
 "ambient/explosions/explode_*", "phx/explode*")
family("explo_detpack_main*:3", "weapons/c4/c4_explode*")
path("explo_detpack_main1", "phx/kaboom")
family("weap_expl_flash_bang*:3", "weapons/flashbang/flashbang_explode*")
path("grenade_smoke_st_2d", "weapons/smokegrenade/sg_explode")
family("grenade_bounce_stone0*:5", "weapons/hegrenade/he_bounce-*", "weapons/flashbang/grenade_hit*",
 "weapons/smokegrenade/grenade_hit*", "physics/metal/metal_grenade_impact_hard*", "physics/metal/metal_grenade_impact_soft*")
path("us_grenade_pin", "weapons/pinpull")
path("grenade_toss", "weapons/slam/throw")
path("bomb_tick_digital1", "weapons/c4/c4_beep1")
path("mp_plant", "weapons/c4/c4_plant")
path("weap_detpack_trigger", "weapons/c4/c4_click", "weapons/slam/buttonclick")
path("weap_detpack_safety", "weapons/slam/mine_mode")
path("wpfoly_claymore_plant", "weapons/tripwire/mine_activate")
family("ric*:3", "weapons/fx/rics/ric*")
family("bullet_whizby_*:19:1:2", "weapons/fx/nearmiss/bulletltor*")
family("shell_bounce_sg0*:7", "weapons/fx/tink/shotgun_shell*")
family("melee_swing01", "weapons/iceaxe/iceaxe_swing*", "weapons/stunstick/stunstick_swing*")
family("melee_hit0*:2", "weapons/crowbar/crowbar_impact*", "weapons/stunstick/stunstick_impact*")
family("h2h_melee_punch*:2", "weapons/stunstick/stunstick_fleshhit*")
family("h2h_knife_slice*:2", "weapons/knife/knife_hit*")
family("h2h_knife_impact_other*:3", "weapons/knife/knife_hitwall*")
family("h2h_knife_swing*:2", "weapons/knife/knife_slash*")
path("h2h_knife_stab1", "weapons/knife/knife_stab")
family("exp_105mm_boom*:5", "weapons/mortar/mortar_explode*")
path("flak88_fire02", "weapons/mortar/mortar_fire1")
path("weap_m203_sl_1b", "weapons/grenade_launcher1")
path("weap_rpg_slmn_2", "weapons/rpg/rocketfire1")
path("weap_scope_zoom1", "weapons/sniper/sniper_zoomin", "weapons/sniper/sniper_zoomout", "weapons/zoom")
path("weap_dryfire_pistol", "weapons/pistol/pistol_empty", "weapons/clipempty_pistol")
path("weap_dryfire_rifle", "weapons/shotgun/shotgun_empty", "weapons/ar2/ar2_empty", "weapons/clipempty_rifle")
path("weap_dryfire_smg", "weapons/smg1/smg1_empty")

-- Match weapon mechanisms and their individual animation events.
family("weap_beretta_sl_3c", "weapons/pistol/pistol_fire*")
path("wpfoly_beretta9mm_reload_clipin_v2", "weapons/pistol/pistol_reload1")
family("wpnfire_revolver_44mag_mn", "weapons/357/357_fire*", "weapons/357_fire*")
family("wpfoly_anaconda_reload_clipin_v1", "weapons/357/357_reload*")
path("wpfoly_anaconda_reload_chamber_v1", "weapons/357/357_spin1")
family("weap_win1200_slmn_2", "weapons/shotgun/shotgun_fire*", "weapons/shotgun/shotgun_dbl_fire*", "weapons/m3/m3-*")
path("weap_win1200_slmn_2", "weapons/shotgun/shotgun_dbl_fire")
family("wpfoly_winchester_reload_loop_v1", "weapons/shotgun/shotgun_reload*")
path("wpfoly_winchester_reload_loop_v1", "weapons/m3/m3_insertshell")
path("wpfoly_winchester_reload_pump_v1", "weapons/shotgun/shotgun_cock", "weapons/m3/m3_pump")
family("weap_m1014_slmn_y1b", "weapons/xm1014/xm1014-*")
path("wpfoly_m4ben_reload_loop_v1", "weapons/xm1014/xm1014_insertshell")
family("weap_mp5_slmn_6m3", "weapons/smg1/smg1_fire*", "weapons/smg1/smg1_fireburst*", "weapons/smg1/npc_smg1_fire*", "weapons/mp5navy/mp5-*")
path("wpfoly_mp5_reload_clipin_v4", "weapons/smg1/smg1_reload", "weapons/mp5navy/mp5_clipin")
path("wpfoly_mp5_reload_clipout_v4", "weapons/mp5navy/mp5_clipout")
path("wpfoly_mp5_reload_chamber_v3", "weapons/mp5navy/mp5_slideback")
path("metal_click", "weapons/smg1/switch_burst", "weapons/smg1/switch_single")
family("weap_m4_slmn_65d", "weapons/ar2/fire*", "weapons/ar1/ar1_dist*", "weapons/m4a1/m4a1_unsil-*")
family("weap_m4_silencer_slmn_2b", "weapons/m4a1/m4a1-*")
path("wpfoly_m4reload_clipin_v10", "weapons/ar2/ar2_reload_push", "weapons/m4a1/m4a1_clipin")
path("wpfoly_m4reload_clipout_v10", "weapons/ar2/ar2_reload_rotate", "weapons/m4a1/m4a1_clipout")
path("weap_m4_reload_empty", "weapons/ar2/ar2_reload", "weapons/ar2/npc_ar2_reload")
path("wpfoly_m4reload_chamber_v10", "weapons/m4a1/m4a1_boltpull")
path("wpfoly_m4reload_lift_v10", "weapons/m4a1/m4a1_deploy")
local rifles = {
 {"ak47","ak47","weap_ak47_slmn_21","wpfoly_ak47_reload_clipin_v4","wpfoly_ak47_reload_clipout_v5","wpfoly_ak47_reload_chamber_v4","boltpull"},
 {"aug","aug","weap_aug_slmn_2b","wpfoly_styaug_reload_clipin_v1","wpfoly_styaug_reload_clipout_v1","wpfoly_styaug_reload_chamber_v1","boltpull","boltslap","forearm"},
 {"famas","famas","weap_famas_slmn_1","wpfoly_famas_reload_clipin_v1","wpfoly_famas_reload_clipout_v1","wpfoly_famas_reload_chamber_v1","forearm"},
 {"deagle","de","weap_deserteagle_slmn_2","wpfoly_de50_reload_clipin_v1","wpfoly_de50_reload_clipout_v1","wpfoly_de50_reload_chamber_v1","slideback"},
 {"glock","glock","weap_glock_slmn_1d2","wpfoly_glock_reload_clipin_v1","wpfoly_glock_reload_clipout_v1","wpfoly_glock_reload_chamber_v1","slideback","sliderelease"},
 {"p90","p90","weap_p90_slmn_1","wpfoly_p90_reload_clipin_v1","wpfoly_p90_reload_clipout_v1","wpfoly_p90_reload_chamber_v1","boltpull"},
 {"ump45","ump45","weap_ump45_slmn_1c3b","wpfoly_ump45_reload_clipin_v1","wpfoly_ump45_reload_clipout_v1","wpfoly_ump45_reload_chamber_v1","boltslap"},
 {"g3sg1","g3sg1","weap_g3_slst_2","wpfoly_g3_reload_clipin_v1","wpfoly_g3_reload_clipout_v2","wpfoly_g3_reload_chamber_v1","slide"},
 {"galil","galil","weap_ak47_slmn_21","wpfoly_ak47_reload_clipin_v4","wpfoly_ak47_reload_clipout_v5","wpfoly_ak47_reload_chamber_v4","boltpull"},
 {"mac10","mac10","weap_miniuzi_slmn_9","wpfoly_miniuzi_reload_clipin_v1","wpfoly_miniuzi_reload_clipout_v2","wpfoly_miniuzi_reload_chamber_v1","boltpull"},
 {"sg550","sg550","weap_m14_slmn_5","wpfoly_m14_reload_clipin_v1","wpfoly_m14_reload_clipout_v1","wpfoly_m14_reload_chamber_v1","boltpull"},
 {"sg552","sg552","weap_aug_slmn_2b","wpfoly_styaug_reload_clipin_v1","wpfoly_styaug_reload_clipout_v1","wpfoly_styaug_reload_chamber_v1","boltpull"},
 {"fiveseven","fiveseven","weap_usp45_slmn_y1b","wpfoly_usp_reload_clipin_v1","wpfoly_usp_reload_clipout_v2","wpfoly_usp_reload_chamber_v1","slideback","slidepull","sliderelease"},
 {"p228","p228","weap_beretta_sl_3c","wpfoly_beretta9mm_reload_clipin_v2","wpfoly_beretta9mm_reload_clipout_v2","wpfoly_beretta9mm_reload_chamber_v2","slideback","slidepull","sliderelease"},
 {"tmp","tmp","weap_pp2000_slmn_01c","wpfoly_mp9_reload_clipin_v1","wpfoly_mp9_reload_clipout_v1","wpfoly_mp9_reload_chamber_v1"},
 {"awp","awp","weap_cheytac_slmn_2d3mp","wpfoly_cheytech_reload_clipin_v1","wpfoly_cheytech_reload_clipout_v1","wpfoly_cheytech_reload_boltclose_v1","bolt"},
 {"usp","usp","weap_usp45sd_slmn_y1","wpfoly_usp_reload_clipin_v1","wpfoly_usp_reload_clipout_v2","wpfoly_usp_reload_chamber_v1","slideback","sliderelease"}
}
for _, gun in ipairs(rifles) do
 local dir = "weapons/" .. gun[1] .. "/"
 local stem = dir .. gun[2]
 local shot = dir .. (gun[1] == "glock" and "glock18" or gun[1])
 family(gun[3], shot .. "-*")
 path(gun[4], stem .. "_clipin")
 path(gun[5], stem .. "_clipout")
 for i = 7, #gun do path(gun[6], stem .. "_" .. gun[i]) end
end
family("weap_cheytac_slmn_2d3mp", "weapons/awp/awp*")
family("weap_usp45sd_slmn_y1", "weapons/usp/usp*")
family("weap_usp45_slmn_y1b", "weapons/usp/usp_unsil-*")
family("weap_beretta_sl_3c", "weapons/elite/elite-*")
path("wpfoly_beretta9mm_reload_clipout_v2", "weapons/elite/elite_clipout")
path("wpfoly_beretta9mm_reload_clipin_v2", "weapons/elite/elite_leftclipin", "weapons/elite/elite_rightclipin")
path("wpfoly_beretta9mm_reload_chamber_v2", "weapons/elite/elite_sliderelease")
family("weap_m249_mono5", "weapons/m249/m249-*")
path("wpfoly_m249_reload_clipin_v1", "weapons/m249/m249_boxin")
path("wpfoly_m249_reload_clipout_v1", "weapons/m249/m249_boxout")
path("wpfoly_m249_reload_open_v1", "weapons/m249/m249_coverup")
path("wpfoly_m249_reload_close_v2", "weapons/m249/m249_coverdown")
path("wpfoly_m249_reload_chamber_v1", "weapons/m249/m249_chain")
family("weap_762mm_sniper_slmn_4", "weapons/scout/scout_fire-*")
path("wpfoly_m40a3_rechamber_v1", "weapons/scout/scout_bolt")
path("mrk_clipin_1", "weapons/scout/scout_clipin")
path("mrk_clipout_1", "weapons/scout/scout_clipout")
path("wpfoly_glock_reload_lift_v1", "weapons/elite/elite_deploy")
path("wpfoly_beretta9mm_reload_clipout_v2", "weapons/elite/elite_reloadstart")
path("wpfoly_glock_reload_lift_v1", "weapons/deagle/de_deploy")
path("wpfoly_p90_reload_hit_v1", "weapons/p90/p90_cliprelease")

path("door_wd_kick", "doors/wood_move1")
family("door_bounce", "doors/door_wood_close*", "doors/wood_stop*", "doors/door_latch*")
family("dest_trash_lid_mtl_tmp", "doors/door_metal_thin_close*", "doors/door_metal_medium_close*", "doors/door_metal_large_close*")
family("steam_pipe_burst*:3", "ambient/machines/steam_release_*")
path("steam_pipe_burst1", "ambient/gas/steam2")
path("fire_metal_med1v2res", "ambient/fire/firebig")
path("fire_woodtrash_small1v2res", "ambient/fire/fire_small1")
path("flame_fall01", "ambient/fire/gascan_ignite1", "ambient/fire/ignite")
family("veh_mig29_flyby_short0*_mp:3", "ambient/machines/jet_pass*")
path("veh_helicopter_hit1", "npc/combine_gunship/gunship_pain")
path("expl_heli_crash_big1", "npc/combine_gunship/gunship_explode2", "npc/combine_gunship/dropship_death")
family("veh_littlebird_move_loop_v1res", "ambient/machines/heli_pass*", "ambient/machines/heli_pass_quick*")
family("veh_littlebird_idle_loop_v1res", "ambient/machines/heli_pass_distant*")
path("alarm_missile_incoming_01", "npc/attack_helicopter/aheli_crash_alert2", "npc/attack_helicopter/aheli_megabomb_siren1")
family("mtl_hydrant_impact*c:4", "vehicles/v8/vehicle_impact_heavy*", "vehicles/v8/vehicle_impact_medium*")
path("mrk_turret_end01_22k", "vehicles/tank_turret_stop1")
family("weap_m249_mono5", "npc/turret_floor/shoot*")
path("metal_click", "npc/turret_floor/click1")
path("ui_motiontracker_ping1", "npc/turret_floor/ping")
path("explo_detpack_main1", "npc/turret_floor/detonate")
path("elev_door_open1", "plats/hall_elev_door")
path("elev_door_close1", "plats/elevator_stop", "plats/elevator_large_stop1")
family("elev_door_close1", "plats/elevator_stop*")

-- These WAVs have a Source loop cue in the packaged copy.
loop("fire_sm_loop01", "ambient/fire/fire_small_loop1", "ambient/fire/fire_small_loop2")
loop("fire_woodtrash_small1v2res", "ambient/fire/fire_med_loop1")
loop("fire_metal_med1v2res", "ambient/fire/fire_big_loop1")
loop("veh_cobra_move_loop_v3res", "npc/attack_helicopter/aheli_rotor_loop1", "npc/attack_helicopter/aheli_wash_loop3",
 "npc/combine_gunship/engine_rotor_loop1")
loop("veh_littlebird_move_loop_v1res", "npc/combine_gunship/dropship_engine_near_loop1")
loop("veh_littlebird_idle_loop_v1res", "npc/combine_gunship/dropship_engine_distant_loop1")
loop("weap_rpg7loop_sl_1", "weapons/rpg/rocket1")
loop("mrk_turret_turn04_22k", "vehicles/tank_turret_loop1")
loop("weap_30cal_loop_1", "npc/attack_helicopter/aheli_weapon_fire_loop3")

local equipment = {
 "explo_detpack_main1", "grenade_explo01", "grenade_smoke_st_2d", "weap_expl_flash_bang2",
 "us_grenade_pin", "grenade_toss", "weap_detpack_safety", "weap_detpack_trigger",
 "c4_drop_dirt1", "wpfoly_claymore_plant", "mp_scavenger_pack_pickup"
}

-- Stereo world samples need the Source spatial prefix even when the replaced
-- sample was mono. Interface sounds keep their original stereo routing.
local spatial = {}
for _, stem in ipairs({"bullet_imp_body_armor_stereo", "bullet_imp_body_big_stereo", "bullet_imp_body_gear_stereo",
 "bullet_imp_body_sharp_bld_stereo", "bullet_imp_body_sharp_stereo", "weap_g3_slst_2"}) do spatial[stem] = true end
for i=1,10 do spatial[string.format("blt_imp_paintmetal_a%02d", i)] = true end
for i=1,19 do spatial[string.format("bullet_whizby_%02d", i)] = true end
for i=1,5 do spatial["exp_105mm_boom" .. i] = true end

return {exact=exact, families=families, loops=loops, equipment=equipment, spatial=spatial}
