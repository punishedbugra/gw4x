-- Faction-owned player models and standard GMod viewmodel hands.
if SERVER then
    AddCSLuaFile("gw4x_factionmodels/sh_assets.lua")
    AddCSLuaFile("gw4x_factionmodels/sh_config.lua")
    AddCSLuaFile("gw4x_factionmodels/sh_appearance.lua")
    AddCSLuaFile("gw4x_factionmodels/sh_models.lua")
    AddCSLuaFile("gw4x_factionmodels/cl_models.lua")
end
include("gw4x_factionmodels/sh_assets.lua")
include("gw4x_factionmodels/sh_config.lua")
include("gw4x_factionmodels/sh_appearance.lua")
include("gw4x_factionmodels/sh_models.lua")
if SERVER then
    include("gw4x_factionmodels/sv_models.lua")
else
    include("gw4x_factionmodels/cl_models.lua")
end
