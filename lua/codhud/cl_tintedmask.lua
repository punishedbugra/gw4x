function CoDHUD.CreateTintedMask(name, width, height)
 local target = GetRenderTargetEx(name, width, height, RT_SIZE_NO_CHANGE,
  MATERIAL_RT_DEPTH_NONE, bit.bor(4, 8), 0, IMAGE_FORMAT_RGBA8888)
 local material = CreateMaterial(name, "UnlitGeneric", {
  ["$basetexture"] = target:GetName(), ["$translucent"] = "1", ["$vertexalpha"] = "1", ["$vertexcolor"] = "1"
 })
 local function paint(color, drawMask)
  render.PushRenderTarget(target, 0, 0, width, height)
  render.OverrideAlphaWriteEnable(true, true)
  render.Clear(color.r, color.g, color.b, 0, false, false)
  render.OverrideColorWriteEnable(true, false)
  render.OverrideBlend(true, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD)
  cam.Start2D()
  local ok, err = xpcall(drawMask, debug.traceback)
  cam.End2D()
  render.OverrideBlend(false)
  render.OverrideAlphaWriteEnable(false, false)
  render.OverrideColorWriteEnable(false, false)
  render.PopRenderTarget()
  if not ok then ErrorNoHalt(err .. "\n") end
 end
 return material, paint
end
