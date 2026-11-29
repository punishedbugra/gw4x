---- [ SHARED ROUND END ] ----

CreateConVar("codhud_enable_roundend", "1", {FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED}, "Enable or disable the MW2 round end screen.")

if SERVER then
    util.AddNetworkString("CoDHUD_RoundEnd")
    util.AddNetworkString("CoDHUD_EndRound")
end
