if SERVER then
 for _,name in ipairs({"sh_killstreaks","sh_voice_assets","sh_entities","cl_killstreaks","cl_air_support"})do AddCSLuaFile("gw4x_killstreaks/"..name..".lua")end
 include("gw4x_killstreaks/sv_resources.lua")
end
include("gw4x_killstreaks/sh_killstreaks.lua")
include("gw4x_killstreaks/sh_voice_assets.lua")
include("gw4x_killstreaks/sh_entities.lua")
if SERVER then
 include("gw4x_killstreaks/sv_killstreaks.lua")
else
 include("gw4x_killstreaks/cl_killstreaks.lua")
 include("gw4x_killstreaks/cl_air_support.lua")
end
