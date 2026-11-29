-- GW4X soldier VO. Independent implementation; no TFA VOX runtime is included.
if SERVER then
    AddCSLuaFile("gw4x_battlechatter/sh_voice_data.lua")
    AddCSLuaFile("gw4x_battlechatter/sh_voice_sp.lua")
    AddCSLuaFile("gw4x_battlechatter/cl_voice.lua")
end

include("gw4x_battlechatter/sh_voice_data.lua")
include("gw4x_battlechatter/sh_voice_sp.lua")
if SERVER then
    include("gw4x_battlechatter/sv_voice.lua")
    include("gw4x_battlechatter/sv_threats.lua")
else
    include("gw4x_battlechatter/cl_voice.lua")
end
