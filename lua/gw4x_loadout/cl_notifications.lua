GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- MW2's centered gameplay notice, shared by class changes and empty reserves.
GW4X = GW4X or {}
GW4X.Notices = GW4X.Notices or {}
local notice
local function fonts()
 GW4X.CreateFont("GW4XGameplayNotice", {font="Conduit ITC", size=math.max(18, math.Round(ScrH()*37/1080)), weight=200, antialias=true})
end
fonts()
hook.Add("OnScreenSizeChanged", "GW4X.Notices.Font", fonts)
function GW4X.Notices.Show(message,flash)
 if not isstring(message) or message == "" then return end
 notice = {text=message,flash=flash}
end
hook.Add("HUDPaint", "GW4X.Notices.Draw", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
 if not notice then return end
 if GW4X.Killcam and GW4X.Killcam.IsActive() then return end
 if GW4X.MenuScene and GW4X.MenuScene.IsActive() then return end
 if GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen() then return end
 if GW4X.LoadoutMenu and GW4X.LoadoutMenu.IsOpen() then return end
 notice.started = notice.started or RealTime()
 local elapsed = RealTime()-notice.started
 local hold,fade=notice.flash and 1.6 or 3,notice.flash and .35 or .45
 if elapsed >= hold then notice=nil return end
 local alpha = math.floor(255*math.Clamp((hold-elapsed)/fade,0,1)*(notice.flash and(.78+.22*math.cos(elapsed*math.pi*4)^2)or 1))
 local x,y=ScrW()*0.5,ScrH()*0.322
 local message=GW4X.Text(notice.text)
 draw.SimpleText(message,"GW4XGameplayNotice",x+1,y+2,Color(0,0,0,math.floor(alpha*0.75)),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
 draw.SimpleText(message,"GW4XGameplayNotice",x,y,Color(245,245,239,alpha),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
end)
net.Receive("GW4X_EmptyReserve", function()
 GW4X.Notices.Show(net.ReadBool() and "No Special Grenades Remaining" or "No Equipment Available",true)
end)
