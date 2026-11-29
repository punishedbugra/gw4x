GW4X = GW4X or {}
local D = GW4X.Deployment or {}
GW4X.Deployment = D
D.Phase, D.Factions = D.Phase or 0, D.Factions or {}
local needsOpen = D.Phase ~= 0

function D.IsPending() return D.Phase ~= 0 end
function D.Open()
    local menu = GW4X.CODPauseMenu
    if not menu or not menu.OpenDeployment or not D.IsPending() then return false end
    menu.OpenDeployment(D.Phase, D.Factions)
    return true
end
function D.ChooseTeam(id)
    if D.Phase ~= 1 then return end
    net.Start("GW4X_DeployTeam")
    net.WriteUInt(D.Generation or 0, 16)
    net.WriteString(id)
    net.SendToServer()
end
function D.BackToTeam()
    if D.Phase ~= 2 then return end
    net.Start("GW4X_DeployBack")
    net.WriteUInt(D.Generation or 0, 16)
    net.SendToServer()
end
net.Receive("GW4X_DeployState", function()
    D.Phase, D.Generation = net.ReadUInt(2), net.ReadUInt(16)
    D.Factions = {}
    for _ = 1, net.ReadUInt(3) do D.Factions[#D.Factions + 1] = net.ReadString() end
    needsOpen = D.IsPending()
    if not needsOpen and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsDeploymentOpen
        and GW4X.CODPauseMenu.IsDeploymentOpen() then GW4X.CODPauseMenu.Close() end
end)
hook.Add("Think", "GW4X.Deployment.Open", function()
    if needsOpen and IsValid(LocalPlayer()) and D.Open() then needsOpen = false end
end)
local function requestState()
    net.Start("GW4X_DeployRequest")
    net.SendToServer()
end
hook.Add("InitPostEntity", "GW4X.Deployment.State", requestState)
hook.Add("OnReloaded", "GW4X.Deployment.ReloadState", requestState)
