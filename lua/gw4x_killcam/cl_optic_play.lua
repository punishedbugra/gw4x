-- Replay optics use recorded cameras, lens geometry and actors only.
local K=GW4X.Killcam
local D=K.Detail
local O={}
D.Optics=O
local targets={}
local white=CreateMaterial("gw4x_replay_heat","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$model"]=1,["$ignorez"]=0,["$translucent"]=1
})
local materials={}
local function heatMaterial(name,warp)
    return CreateMaterial(name,"VertexLitGeneric",{["$basetexture"]="color/white",
        ["$bumpmap"]="mwc/iw7_thermal/flat_normal",["$lightwarptexture"]=warp,
        ["$phong"]=1,["$phongboost"]=0,["$model"]=1,["$translucent"]=1})
end
local thermalFriend=heatMaterial("gw4x_replay_heat_friend","mwc/iw7_thermal/heat_friend")
local thermalEnemy=heatMaterial("gw4x_replay_heat_enemy","mwc/iw7_thermal/heat_enemy")
local thermalNoise=CreateMaterial("gw4x_replay_heat_noise","UnlitGeneric",{
    ["$basetexture"]="mwc/iw7_thermal/noise",["$ignorez"]=1,["$additive"]=1,["$vertexcolor"]=1})
local bodyNoise=CreateMaterial("gw4x_replay_body_noise","UnlitGeneric",{
    ["$basetexture"]="mwc/iw7_thermal/noise_fg",["$ignorez"]=1,["$vertexcolor"]=1})
local function target(kind,divisor)
    divisor=divisor or 2
    local w,h=math.max(1,math.floor(ScrW()/divisor)),math.max(1,math.floor(ScrH()/divisor))
    local key=kind.."_"..w.."_"..h
    if not targets[key] then
        local rt=GetRenderTargetEx("gw4x_replay_"..key,w,h,RT_SIZE_NO_CHANGE,
            MATERIAL_RT_DEPTH_SEPARATE,bit.bor(2,4,8,256),0,IMAGE_FORMAT_RGB888)
        local mat=CreateMaterial("gw4x_replay_copy_"..key,"UnlitGeneric",{
            ["$basetexture"]=rt:GetName(),["$ignorez"]=1,["$vertexcolor"]=1,["$vertexalpha"]=1,["$translucent"]=1
        })
        targets[key]={rt=rt,material=mat,w=w,h=h}
    end
    return targets[key]
end
function O.State(a,b,t)
    local first,last=a[4],b[4]
    return {
        open=first.open==true,thermal=first.thermal==true,thermalStyle=first.thermalStyle,
        dual=first.dual and Lerp(t,first.dual,last.dual or first.dual),
        overlay=Lerp(t,first.overlay or 0,last.overlay or 0),
        outsideFov=Lerp(t,first.outsideFov or a[5][7],last.outsideFov or b[5][7])
    }
end
local function drawHeat(s,camera,fov,w,h,colour)
    cam.Start3D(camera.origin,camera.angles,fov,0,0,w,h,1,32768)
    render.SuppressEngineLighting(true)
    render.MaterialOverride(white)
    if colour then
        render.ResetModelLighting(0,0,0)
        render.SetLocalModelLights({{type=MATERIAL_LIGHT_DIRECTIONAL,color=Vector(1,1,1),dir=camera.angles:Forward()}})
        render.ClearStencil();render.SetStencilEnable(true)
        render.SetStencilWriteMask(255);render.SetStencilTestMask(255);render.SetStencilReferenceValue(128)
        render.SetStencilCompareFunction(STENCIL_ALWAYS);render.SetStencilPassOperation(STENCIL_REPLACE)
        render.SetStencilFailOperation(STENCIL_KEEP);render.SetStencilZFailOperation(STENCIL_KEEP)
    end
    local ok,err=xpcall(function()
        for id,actor in pairs(s.actors) do
            if id~=s.clip.attacker and not actor.record.projectile and not actor.record.cold then
                local model=actor.died and not actor.recordedCorpse and actor.ragdoll or actor.entity
                if IsValid(model) then
                    if colour then
                        local attacker=s.actors[s.clip.attacker]
                        local friendly=s.clip.mode~="dm" and attacker and actor.record.faction~=""
                            and actor.record.faction==attacker.record.faction
                        render.MaterialOverride(friendly and thermalFriend or thermalEnemy)
                    end
                    local heat=actor.died and math.max(.35,1-math.max(0,s.clock-s.clip.death)/60*.65) or 1
                    render.SetColorModulation(1,1,1)
                    render.SetBlend(heat)
                    model:DrawModel()
                end
            end
        end
    end,debug.traceback)
    render.MaterialOverride()
    render.SetColorModulation(1,1,1)
    render.SetBlend(1)
    if colour then render.SetLocalModelLights() end
    render.SuppressEngineLighting(false)
    cam.End3D()
    if not ok then render.SetStencilEnable(false);error(err) end
    if colour then
        render.SetStencilCompareFunction(STENCIL_EQUAL);render.SetStencilPassOperation(STENCIL_KEEP)
        cam.Start2D()
        ok,err=xpcall(function()
            render.OverrideBlend(true,BLEND_DST_COLOR,BLEND_SRC_COLOR,BLENDFUNC_ADD)
            surface.SetMaterial(bodyNoise);surface.SetDrawColor(255,255,255,255)
            local offset=(math.floor(s.clock*30)*.6180339)%1
            surface.DrawTexturedRectUV(0,0,w,h,offset,offset,offset+w/256,offset+h/256)
        end,debug.traceback)
        render.OverrideBlend(false)
        cam.End2D();render.SetStencilEnable(false);render.ClearStencil()
        if not ok then error(err) end
    end
end
local colourValues={["$pp_colour_addr"]=0,["$pp_colour_addg"]=0,["$pp_colour_addb"]=0,
    ["$pp_colour_mulr"]=0,["$pp_colour_mulg"]=0,["$pp_colour_mulb"]=0,["$pp_colour_colour"]=0}
local function colourPass(name,texture,contrast,brightness)
    local key=name.."_"..texture:GetName()
    if not materials[key] then
        materials[key]=CreateMaterial("gw4x_replay_"..util.CRC(key),"g_colourmodify",{
            ["$fbtexture"]=texture:GetName(),["$ignorez"]=1})
    end
    local mat=materials[key]
    for field,value in pairs(colourValues) do mat:SetFloat(field,value) end
    mat:SetFloat("$pp_colour_contrast",contrast);mat:SetFloat("$pp_colour_brightness",brightness)
    render.SetMaterial(mat);render.DrawScreenQuad()
end
local function greyWorld()
    local copy=target("thermal_scene")
    render.CopyRenderTargetToTexture(copy.rt)
    colourPass("grey",copy.rt,1,0)
    render.OverrideBlend(true,BLEND_ONE_MINUS_DST_COLOR,BLEND_ONE,BLENDFUNC_ADD)
    colourPass("lift",copy.rt,.5,0)
    render.OverrideBlend(false)
end
local function colourWorld(s,w,h)
    local source,linear,square=target("iw7_scene",1),target("iw7_linear",1),target("iw7_square",1)
    render.CopyRenderTargetToTexture(source.rt)
    render.PushRenderTarget(linear.rt)
    local ok,err=xpcall(function()colourPass("iw7_grey",source.rt,1,0)end,debug.traceback)
    render.PopRenderTarget()
    if not ok then error(err) end
    render.PushRenderTarget(square.rt)
    ok,err=xpcall(function()
        render.SetMaterial(linear.material);render.DrawScreenQuad()
        render.OverrideBlend(true,BLEND_DST_COLOR,BLEND_ZERO,BLENDFUNC_ADD)
        render.DrawScreenQuad()
    end,debug.traceback)
    render.OverrideBlend(false);render.PopRenderTarget()
    if not ok then error(err) end
    cam.Start2D()
    ok,err=xpcall(function()
        surface.SetDrawColor(.11*255,.24*255,.34*255,255);surface.DrawRect(0,0,w,h)
        render.OverrideBlend(true,BLEND_ONE,BLEND_ONE,BLENDFUNC_ADD)
        surface.SetMaterial(linear.material)
        surface.SetDrawColor(.14*.37*255,.38*.37*255,.44*.37*255,255);surface.DrawTexturedRect(0,0,w,h)
        surface.SetMaterial(square.material)
        surface.SetDrawColor(.14*.63*255,.38*.63*255,.44*.63*255,255);surface.DrawTexturedRect(0,0,w,h)
        surface.SetMaterial(thermalNoise);surface.SetDrawColor(.14*.091*255,.38*.091*255,.44*.091*255,255)
        local offset=(math.floor(s.clock*30)*.6180339)%1
        surface.DrawTexturedRectUV(0,0,w,h,offset,offset,offset+w/256,offset+h/256)
    end,debug.traceback)
    render.OverrideBlend(false);cam.End2D()
    if not ok then error(err) end
end
local function bloomWorld(pass)
    local source,bloom=target("thermal_bloom_source",4),target("thermal_bloom",4)
    render.PushRenderTarget(source.rt)
    local ok,err=xpcall(function()render.SetMaterial(pass.material);render.DrawScreenQuad()end,debug.traceback)
    render.PopRenderTarget()
    if not ok then error(err) end
    render.PushRenderTarget(bloom.rt)
    ok,err=xpcall(function()
        colourPass("threshold",source.rt,20,-.95)
        local radius=7*ScrH()/720/4
        render.BlurRenderTarget(bloom.rt,radius,radius,2)
    end,debug.traceback)
    render.PopRenderTarget()
    if not ok then error(err) end
    render.OverrideBlend(true,BLEND_ONE,BLEND_ONE,BLENDFUNC_ADD)
    bloom.material:SetVector("$color",Vector(.36,.36,.36))
    render.SetMaterial(bloom.material);render.DrawScreenQuad()
    render.SetColorModulation(1,1,1)
    render.OverrideBlend(false)
end
local function renderWorld(s,camera,fov,kind,blend,style)
    local coloured=style=="iw7"
    local pass=target(kind..(coloured and "_iw7" or ""),coloured and 1 or 2)
    D.RenderingWorld=true
    render.PushRenderTarget(pass.rt)
    local ok,err=xpcall(function()
        render.Clear(0,0,0,255,true,true)
        render.RenderView({origin=camera.origin,angles=camera.angles,fov=fov,aspect=ScrW()/ScrH(),
            x=0,y=0,w=pass.w,h=pass.h,drawhud=false,drawviewmodel=false,drawmonitors=false,
            dopostprocess=false,bloomtone=false})
        if kind=="thermal" then
            render.OverrideDepthEnable(true,false)
            if coloured then colourWorld(s,pass.w,pass.h) else greyWorld() end
            render.OverrideDepthEnable(false,false)
            drawHeat(s,camera,fov,pass.w,pass.h,coloured)
            if not coloured then bloomWorld(pass) end
        elseif blend and blend>0 then
            local radius=blend*4*ScrH()/720/2
            render.BlurRenderTarget(pass.rt,radius,radius,1)
        end
    end,debug.traceback)
    render.OverrideBlend(false)
    render.OverrideDepthEnable(false,false)
    render.SetStencilEnable(false)
    render.SetColorModulation(1,1,1)
    render.PopRenderTarget()
    D.RenderingWorld=false
    if not ok then ErrorNoHalt("[GW4X] Replay optics: "..tostring(err).."\n");return end
    return pass
end
hook.Add("RenderScene","GW4X.Killcam.RecordedOptics",function(_,_,drawnFov)
    if K.ProjectileActive and K.ProjectileActive() then return end
    if D.RenderingWorld then return end
    local s=K.GetSession and K.GetSession()
    if not s then return end
    if s.opticClock==s.clock then s.opticFrame=FrameNumber();return end
    s.opticOutside,s.opticThermal=nil,nil
    local a,b,t=D.Sample(s)
    if not a then return end
    local state=O.State(a,b,t)
    local outside=state.dual~=nil and state.overlay<=.01
    local thermal=state.thermal and (state.open or state.overlay>.01)
    local camera
    if outside or thermal then
        camera=D.Camera(s)
        if not camera then return end
    end
    s.opticClock=s.clock
    if outside then
        local wide=math.tan(math.rad(drawnFov*.5))/math.tan(math.rad(camera.fov*.5))
        local fov=math.deg(2*math.atan(math.tan(math.rad(state.outsideFov*.5))*wide))
        s.opticOutside=renderWorld(s,camera,fov,"outside",state.dual)
    end
    if thermal then
        s.opticThermal=renderWorld(s,camera,drawnFov,"thermal",nil,state.thermalStyle)
    end
    s.opticFrame=FrameNumber()
end)
local function screen(pass,alpha)
    cam.Start2D()
    local ok,err=xpcall(function()
        surface.SetMaterial(pass.material)
        surface.SetDrawColor(255,255,255,alpha or 255)
        surface.DrawTexturedRect(0,0,ScrW(),ScrH())
    end,debug.traceback)
    cam.End2D()
    if not ok then error(err) end
end
-- STENCIL_NEVER writes only the failed stencil; no invisible lens depth or colour.
function O.Mask(entity)
    render.ClearStencil()
    render.SetStencilWriteMask(255);render.SetStencilTestMask(255)
    render.SetStencilReferenceValue(93)
    render.SetStencilEnable(true)
    render.SetStencilCompareFunction(STENCIL_NEVER)
    render.SetStencilPassOperation(STENCIL_KEEP)
    render.SetStencilZFailOperation(STENCIL_KEEP)
    render.SetStencilFailOperation(STENCIL_REPLACE)
    entity:DrawModel()
    render.SetStencilFailOperation(STENCIL_KEEP)
end
function O.Clear()
    render.SetStencilEnable(false)
    render.ClearStencil()
end
function O.Outside(s,state,lens)
    O.Clear()
    if lens and state.open then
        O.Mask(lens)
        render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
    end
    if s.opticFrame==FrameNumber() and s.opticOutside then
        render.OverrideDepthEnable(true,false)
        screen(s.opticOutside)
        render.OverrideDepthEnable(false,false)
    end
    -- Leave the lens exclusion in place while drawing the gun and hands.
end
function O.Inside(s,state,lens,a,b,t)
    O.Clear()
    if state.overlay>.01 then
        if s.opticFrame==FrameNumber() and s.opticThermal then
            render.OverrideDepthEnable(true,false)
            screen(s.opticThermal,math.Clamp(state.overlay*255,0,255))
            render.OverrideDepthEnable(false,false)
        end
        return
    end
    if not IsValid(lens) then return end
    O.Mask(lens)
    render.SetStencilCompareFunction(STENCIL_EQUAL)
    render.OverrideDepthEnable(true,false)
    if state.open and s.opticFrame==FrameNumber() and s.opticThermal then screen(s.opticThermal) end
    cam.Start2D()
    local ok,err=xpcall(function()
        local quads,nextQuads=a[4].quads or {},b[4].quads or {}
        for _,spec in ipairs(a[4].materials or {}) do
            local key=table.concat({spec[1],spec[2],tostring(spec[3]),tostring(spec[4])},":")
            if not materials[key] then
                materials[key]=CreateMaterial("gw4x_replay_reticle_"..util.CRC(key),"UnlitGeneric",{
                    ["$basetexture"]=spec[2],["$ignorez"]=1,["$vertexalpha"]=1,["$vertexcolor"]=1,
                    ["$additive"]=spec[3] and 1 or 0,["$translucent"]=spec[3] and 0 or 1,
                    ["$alphatest"]=spec[4] and 1 or 0})
            end
            materials[spec[1]]=materials[key]
        end
        for index,quad in ipairs(quads) do
            local nextQuad=nextQuads[index]
            if not nextQuad or nextQuad[1]~=quad[1] then nextQuad=quad end
            local material
            if quad[1]~="" then
                material=materials[quad[1]]
                if material==nil then material=Material(quad[1]);materials[quad[1]]=material end
            end
            if not material or not material:IsError() then
                if material then surface.SetMaterial(material) else draw.NoTexture() end
                surface.SetDrawColor(Lerp(t,quad[7],nextQuad[7]),Lerp(t,quad[8],nextQuad[8]),
                    Lerp(t,quad[9],nextQuad[9]),Lerp(t,quad[10],nextQuad[10]))
                surface.DrawTexturedRectRotated(Lerp(t,quad[2],nextQuad[2])*ScrW(),
                    Lerp(t,quad[3],nextQuad[3])*ScrH(),Lerp(t,quad[4],nextQuad[4])*ScrW(),
                    Lerp(t,quad[5],nextQuad[5])*ScrH(),Lerp(t,quad[6],nextQuad[6]))
            end
        end
    end,debug.traceback)
    cam.End2D()
    render.OverrideDepthEnable(false,false)
    O.Clear()
    if not ok then error(err) end
end
