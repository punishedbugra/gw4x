GW4X=GW4X or {}
GW4X.Killcam=GW4X.Killcam or {}
if SERVER then
 AddCSLuaFile("gw4x_killcam/sh_replay.lua")
 AddCSLuaFile("gw4x_killcam/sh_pov.lua")
 AddCSLuaFile("gw4x_killcam/cl_capture.lua")
 AddCSLuaFile("gw4x_killcam/sh_detail.lua")
 AddCSLuaFile("gw4x_killcam/cl_detail_record.lua")
 AddCSLuaFile("gw4x_killcam/cl_detail_play.lua")
 AddCSLuaFile("gw4x_killcam/cl_optic_record.lua")
 AddCSLuaFile("gw4x_killcam/cl_optic_play.lua")
 AddCSLuaFile("gw4x_killcam/cl_audio.lua")
 AddCSLuaFile("gw4x_killcam/cl_actor_record.lua")
 AddCSLuaFile("gw4x_killcam/cl_actor_play.lua")
 AddCSLuaFile("gw4x_killcam/cl_replay.lua")
 AddCSLuaFile("gw4x_killcam/cl_hud.lua")
end
include("gw4x_killcam/sh_replay.lua")
include("gw4x_killcam/sh_pov.lua")
include("gw4x_killcam/sh_detail.lua")
include(SERVER and "gw4x_killcam/sv_detail.lua" or "gw4x_killcam/cl_detail_play.lua")
if SERVER then include("gw4x_killcam/sv_pov.lua") end
include(SERVER and "gw4x_killcam/sv_replay.lua"or"gw4x_killcam/cl_replay.lua")

if CLIENT then
 include("gw4x_killcam/cl_hud.lua")
 include("gw4x_killcam/cl_actor_play.lua")
 include("gw4x_killcam/cl_actor_record.lua")
 include("gw4x_killcam/cl_optic_play.lua")
 include("gw4x_killcam/cl_optic_record.lua")
 include("gw4x_killcam/cl_detail_record.lua")
 include("gw4x_killcam/cl_audio.lua")
 include("gw4x_killcam/cl_capture.lua")
end
