-- Observe the completed main view without participating in CalcView or prediction.
local K = GW4X.Killcam
local P = K.POV
local queue = {}
local nextSample = 0
local function degrees(a) return math.NormalizeAngle(a) end

local function collect(ply, weapon, vm, view)
    local position = vm:GetRenderOrigin() or vm:GetPos()
    local rotation = vm:GetRenderAngles() or vm:GetAngles()
    local offset, angles = WorldToLocal(position, rotation, view.origin, view.angles)
    if offset:LengthSqr() > 256 * 256 then return end
    local aspect = view.aspect and view.aspect > 0 and view.aspect or ScrW() / ScrH()
    local pose = {}
    for i = 0, math.min(vm:GetNumPoseParameters(), 16) - 1 do
        pose[i+1] = math.Round(math.Clamp(vm:GetPoseParameter(vm:GetPoseParameterName(i)), 0, 1) * 255)
    end
    local groups = {}
    for i = 0, math.min(vm:GetNumBodyGroups(), 31) - 1 do
        local digit = math.Clamp(vm:GetBodygroup(i), 0, 35) + 1
        groups[i+1] = string.sub("0123456789abcdefghijklmnopqrstuvwxyz", digit, digit)
    end
    local hidden = weapon.HidesViewModel and weapon:HidesViewModel()
    if weapon.IsTFAWeapon and weapon.GetHidden then hidden = hidden or weapon:GetHidden() end
    if weapon.ArcCW then hidden = hidden or weapon.HideViewmodel end
    local overlay = 0
    if mwc_scopes and K.IsModernWarfareWeapon(weapon) and weapon.GetSight then
        local sight = weapon:GetSight()
        overlay = mwc_scopes.Overlay2DFraction and mwc_scopes.Overlay2DFraction(weapon) or 0
        hidden = hidden or overlay > 0.01
            or sight and sight.Optic and sight.Optic.HideWeapon and mwc_scopes.IsLensOpen(weapon, sight)
    end
    local sequence = vm:GetSequence()
    if sequence < 0 or sequence > 4095 then return end
    return {
        CurTime(), weapon, view.origin.x, view.origin.y, view.origin.z,
        degrees(view.angles.p), degrees(view.angles.y), degrees(view.angles.r),
        P.FovAtAspect(view.fov, aspect, 4/3), P.FovAtAspect(view.fovviewmodel, aspect, 4/3),
        offset.x, offset.y, offset.z, degrees(angles.p), degrees(angles.y), degrees(angles.r),
        sequence, math.Clamp(vm:GetCycle(), 0, 1), (tonumber(vm.m_Tick) or 0) % 4096,
        pose, math.Clamp(vm:GetSkin(), 0, 255), table.concat(groups), hidden == true, math.Round(math.Clamp(overlay, 0, 1) * 255)
    }
end

hook.Add("PostRender", "GW4X.Killcam.CapturePOV", function()
    local now = CurTime()
    if now < nextSample or render.GetRenderTarget() ~= nil then return end
    nextSample = now + 1 / P.rate
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or GetViewEntity() ~= ply or ply:ShouldDrawLocalPlayer()
        or K.IsActive() or not K.Recording() then
        queue = {}
        return
    end
    local weapon = ply:GetActiveWeapon()
    if not IsValid(weapon) then return end
    local vm = K.IsModernWarfareWeapon(weapon) and weapon.GetViewModel and weapon:GetViewModel()
    if not IsValid(vm) then vm = ply:GetViewModel() end
    if not IsValid(vm) then return end
    local view = render.GetViewSetup()
    if not view or not view.fov or view.fov<=0 or view.ortho then return end
    if not view.fovviewmodel or view.fovviewmodel<=0 then
        view.fovviewmodel=weapon.ViewModelFOV or view.fov
    end
    local frame = collect(ply, weapon, vm, view)
    if not frame then return end
    local detailed = K.DetailedRecording()
    if detailed or K.UsesExternalAttachmentModels(weapon) then K.Detail.Record(ply,weapon,vm,view,frame,detailed) end
    if queue[1] and (queue[1][2] ~= weapon or now - queue[1][1] > 0.18) then queue = {} end
    queue[#queue+1] = frame
    if #queue < 2 then return end
    net.Start(P.message, true)
    for _, item in ipairs(queue) do P.Write(item) end
    net.SendToServer()
    queue = {}
end)
