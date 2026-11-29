local IW4 = IW4

local Debug = {}
IW4.Debug = Debug

local FOLDER = "iw4_debug"
local FLUSH_INTERVAL = 0.5

local cvar = CreateConVar("iw4_debug", "", FCVAR_REPLICATED, "IW4 debug logs to data/iw4_debug (categories: mantle, ladder)")
local buffers = {}
file.CreateDir(FOLDER)
local nextFlush = 0

function Debug.On(category)
    local value = cvar:GetString()
    return value ~= "" and (value == "all" or value:find(category, 1, true) ~= nil)
end

function Debug.Log(category, text)
    local buffer = buffers[category]
    if buffer == nil then
        buffer = {}
        buffers[category] = buffer
    end
    buffer[#buffer + 1] = string.format("%.3f %s", CurTime(), text)
end

local function FileName(category)
    return FOLDER .. "/" .. (SERVER and "server_" or "client_") .. category .. ".txt"
end

local function Flush()
    for category, buffer in pairs(buffers) do
        if #buffer > 0 then
            file.Append(FileName(category), table.concat(buffer, "\n") .. "\n")
            buffers[category] = {}
        end
    end
end

cvars.AddChangeCallback("iw4_debug", function(_, _, value)
    if value == "" then return end
    file.CreateDir(FOLDER)
    for category in value:gmatch("%a+") do
        file.Write(FileName(category), "")
    end
end, "IW4_Debug")

hook.Add("Think", "IW4_DebugFlush", function()
    if RealTime() < nextFlush then return end
    nextFlush = RealTime() + FLUSH_INTERVAL
    Flush()
end)

function Debug.Vec(v)
    return string.format("(%.2f %.2f %.2f)", v.x, v.y, v.z)
end

if CLIENT then
    hook.Add("RenderScene", "IW4_DebugMantleView", function(origin)
        if not Debug.On("mantle") then return end
        local ply = LocalPlayer()
        if not IsValid(ply) or not IW4.IsMantling(ply) then return end
        Debug.Log("mantle", string.format("view %s pos %s vel %s", Debug.Vec(origin), Debug.Vec(ply:GetPos()),
            Debug.Vec(ply:GetVelocity())))
    end)
end
