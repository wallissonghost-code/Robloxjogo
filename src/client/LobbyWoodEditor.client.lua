-- Minimal lobby builder: catalog, translucent ghost, face snapping and JSON export.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local RunService=game:GetService("RunService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("LobbyWoodEdit")
local ASSET="LobbyAssetPreview_100153971169388"
local gui=Instance.new("ScreenGui")
gui.Name="LobbyBuilder";gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")
local function make(class,parent,props)
 local o=Instance.new(class)
 for k,v in pairs(props) do o[k]=v end
 o.Parent=parent
 return o
end
local function btn(parent,text,pos,size)
 local b=make("TextButton",parent,{
  Text=text,Position=pos,Size=size,BackgroundColor3=Color3.fromRGB(19,40,60),
  BackgroundTransparency=.48,TextColor3=Color3.new(1,1,1),
  Font=Enum.Font.GothamBold,TextSize=12})
 make("UICorner",b,{CornerRadius=UDim.new(0,7)})
 return b
end
local function invoke(action,id,data)
 local ok,result=pcall(function() return remote:InvokeServer(action,id,data) end)
 if not ok then warn("[Builder] Remote error:",result);return nil end
 if result and result.error then warn("[Builder]",result.error) end
 return result
end
local toggle=btn(gui,"CONSTRUIR",UDim2.new(.5,-49,0,5),UDim2.fromOffset(98,29))
local panel=make("Frame",gui,{
 AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,39),
 Size=UDim2.new(.8,0,0,73),BackgroundTransparency=1,Visible=false})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(590,73)})
local info=make("TextLabel",panel,{
 Position=UDim2.fromOffset(2,0),Size=UDim2.new(1,-4,0,17),
 Text="Escolha uma peca",TextColor3=Color3.new(1,1,1),
 TextStrokeTransparency=.25,Font=Enum.Font.GothamBold,TextSize=12,
 BackgroundTransparency=1,TextTruncate=Enum.TextTruncate.AtEnd})
local catalog=make("ScrollingFrame",panel,{
 Position=UDim2.fromOffset(0,19),Size=UDim2.new(1,0,0,50),
 BackgroundTransparency=1,ScrollBarThickness=3,ScrollingDirection=Enum.ScrollingDirection.X,
 CanvasSize=UDim2.fromOffset(0,0)})
make("UIListLayout",catalog,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
local controls=make("Frame",gui,{
 AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-94),
 Size=UDim2.fromOffset(320,64),BackgroundTransparency=1,Visible=false})
local place=btn(controls,"COLOCAR",UDim2.fromOffset(0,0),UDim2.fromOffset(103,29))
local rotate=btn(controls,"GIRAR 90°",UDim2.fromOffset(108,0),UDim2.fromOffset(103,29))
local undo=btn(controls,"DESFAZER",UDim2.fromOffset(216,0),UDim2.fromOffset(103,29))
local snap=btn(controls,"ENCAIXE: ON",UDim2.fromOffset(0,34),UDim2.fromOffset(103,29))
local step=btn(controls,"AJUSTE 0.5",UDim2.fromOffset(108,34),UDim2.fromOffset(103,29))
local export=btn(controls,"EXPORTAR",UDim2.fromOffset(216,34),UDim2.fromOffset(103,29))
-- Small, translucent nudge pad. World axes remain predictable for exporting.
local nudge=make("Frame",gui,{
 AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-8,.5,0),
 Size=UDim2.fromOffset(108,114),BackgroundTransparency=1,Visible=false})
local nudgeSpecs={
 {"X-",0,0,Vector3.new(-1,0,0)},{"X+",56,0,Vector3.new(1,0,0)},
 {"Y-",0,39,Vector3.new(0,-1,0)},{"Y+",56,39,Vector3.new(0,1,0)},
 {"Z-",0,78,Vector3.new(0,0,-1)},{"Z+",56,78,Vector3.new(0,0,1)}
}
local nudgeButtons={}
for _,spec in ipairs(nudgeSpecs) do
 local b=btn(nudge,spec[1],UDim2.fromOffset(spec[2],spec[3]),UDim2.fromOffset(51,34))
 b.BackgroundTransparency=.65
 table.insert(nudgeButtons,{button=b,vector=spec[4]})
end
local exportBox=make("Frame",gui,{
 AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.48),
 Size=UDim2.new(.85,0,0,135),BackgroundColor3=Color3.fromRGB(15,29,44),
 BackgroundTransparency=.07,Visible=false})
make("UISizeConstraint",exportBox,{MaxSize=Vector2.new(570,135)})
make("UICorner",exportBox,{CornerRadius=UDim.new(0,9)})
local exportLabel=make("TextLabel",exportBox,{
 Position=UDim2.fromOffset(8,3),Size=UDim2.new(1,-16,0,20),
 Text="EXPORTACAO - selecione o texto e copie",BackgroundTransparency=1,
 TextColor3=Color3.new(1,1,1),TextSize=12,Font=Enum.Font.GothamBold})
local output=make("TextBox",exportBox,{
 Position=UDim2.fromOffset(8,25),Size=UDim2.new(1,-16,0,70),
 Text="",TextEditable=true,ClearTextOnFocus=false,MultiLine=true,
 TextWrapped=false,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
 Font=Enum.Font.Code,TextSize=11,TextColor3=Color3.new(1,1,1),
 BackgroundColor3=Color3.fromRGB(30,49,67)})
local closeExport=btn(exportBox,"FECHAR",UDim2.new(.5,-50,1,-34),UDim2.fromOffset(100,29))
local items={}
local selected=nil
local ghost=nil
local currentPos=nil
local yaw=0
local enabled=false
local snapOn=true
local increment=.5
local offset=Vector3.zero
local lastScreen=nil
local sourcePart=nil
local function removeGhost()
 if ghost then ghost:Destroy();ghost=nil end
end
local function choose(item,button)
 selected=item
 sourcePart=item.source
 yaw=0;offset=Vector3.zero
 for _,child in ipairs(catalog:GetChildren()) do
  if child:IsA("TextButton") then child.BackgroundTransparency=.48 end
 end
 button.BackgroundTransparency=.08
 removeGhost()
 if not sourcePart or not sourcePart:IsA("BasePart") then return end
 ghost=sourcePart:Clone()
 for _,desc in ipairs(ghost:GetDescendants()) do
  if desc:IsA("LuaSourceContainer") or desc:IsA("ProximityPrompt") then desc:Destroy() end
 end
 ghost.Name="BuildPreview"
 ghost.Anchored=true;ghost.CanCollide=false;ghost.CanTouch=false;ghost.CanQuery=false
 ghost.Transparency=.55
 ghost.Material=Enum.Material.ForceField
 ghost.Parent=workspace.CurrentCamera
 info.Text="PECA "..item.index.." | "..item.name.." | Toque no chao para mirar"
end
local function populate()
 local result=invoke("catalog")
 if not result or not result.items then
  info.Text=result and result.error or "Nao foi possivel carregar o catalogo"
  return
 end
 items=result.items
 for _,child in ipairs(catalog:GetChildren()) do
  if child:IsA("TextButton") then child:Destroy() end
 end
 for i,item in ipairs(items) do
  local b=btn(catalog,tostring(i).."  "..item.name,UDim2.fromOffset(0,0),UDim2.fromOffset(114,44))
  b.LayoutOrder=i
  b.TextWrapped=true;b.TextSize=11
  b.Activated:Connect(function() choose(item,b) end)
 end
 catalog.CanvasSize=UDim2.fromOffset(#items*119,0)
 info.Text=#items.." pecas disponiveis | Selecione para visualizar"
end
local function aim(screen)
 local camera=workspace.CurrentCamera
 if not camera or not ghost or not selected then return end
 local ray=camera:ViewportPointToRay(screen.X,screen.Y)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 local exclude={}
 if player.Character then table.insert(exclude,player.Character) end
 if ghost then table.insert(exclude,ghost) end
 params.FilterDescendantsInstances=exclude
 local hit=workspace:Raycast(ray.Origin,ray.Direction*250,params)
 if not hit then return end
 local size=ghost.Size
 local rotated=(CFrame.Angles(0,math.rad(yaw),0)):VectorToWorldSpace(size)
 local sx=math.abs(rotated.X)
 local sz=math.abs(rotated.Z)
 local pos=hit.Position+Vector3.new(0,size.Y/2,0)+offset
 if snapOn then
  local candidates=workspace:GetPartBoundsInRadius(pos,math.max(size.Magnitude*.5+4,6))
  local bestDist=2.5
  local best=nil
  for _,other in ipairs(candidates) do
   if other:IsA("BasePart") and other~=ghost and other.CanCollide
    and not (player.Character and other:IsDescendantOf(player.Character))
    and other.Size.Y<60 then
    local delta=pos-other.Position
    local os=other.Size
    local choices={
     Vector3.new(other.Position.X+(os.X+sx)/2,pos.Y,pos.Z),
     Vector3.new(other.Position.X-(os.X+sx)/2,pos.Y,pos.Z),
     Vector3.new(pos.X,pos.Y,other.Position.Z+(os.Z+sz)/2),
     Vector3.new(pos.X,pos.Y,other.Position.Z-(os.Z+sz)/2),
     Vector3.new(pos.X,other.Position.Y+(os.Y+size.Y)/2,pos.Z)
    }
    for _,candidate in ipairs(choices) do
     local dist=(candidate-pos).Magnitude
     if dist<bestDist then bestDist=dist;best=candidate end
    end
   end
  end
  if best then pos=best end
 end
 currentPos=pos
 ghost.CFrame=CFrame.new(pos)*CFrame.Angles(0,math.rad(yaw),0)
end
local function setEnabled(value)
 enabled=value
 panel.Visible=value;controls.Visible=value;nudge.Visible=value
 toggle.Text=value and "FECHAR" or "CONSTRUIR"
 if not value then removeGhost();selected=nil;currentPos=nil
 else populate() end
end
toggle.Activated:Connect(function() setEnabled(not enabled) end)
rotate.Activated:Connect(function()
 yaw=(yaw+90)%360
 if lastScreen then aim(lastScreen) end
end)
undo.Activated:Connect(function()
 local result=invoke("undo")
 if result and result.ok then info.Text="Ultima peca removida | Total "..result.count end
end)
snap.Activated:Connect(function()
 snapOn=not snapOn
 snap.Text=snapOn and "ENCAIXE: ON" or "ENCAIXE: OFF"
 if lastScreen then aim(lastScreen) end
end)
for _,entry in ipairs(nudgeButtons) do
 entry.button.Activated:Connect(function()
  if not selected then return end
  offset+=entry.vector*increment
  if lastScreen then aim(lastScreen) end
 end)
end
step.Activated:Connect(function()
 increment=increment==.5 and .1 or (increment==.1 and 1 or .5)
 step.Text="AJUSTE "..tostring(increment)
end)
place.Activated:Connect(function()
 if not selected or not currentPos then info.Text="Escolha a peca e toque no mapa";return end
 local result=invoke("place",selected.index,{pos=currentPos,yaw=yaw})
 if result and result.ok then
  info.Text="Peca colocada | Total "..result.count..(result.saved and " | SALVO" or " | NAO SALVO")
 end
end)
export.Activated:Connect(function()
 local result=invoke("export")
 if not result or not result.json then return end
 output.Text=result.json
 exportLabel.Text="EXPORTACAO: "..result.count.." pecas | Selecione tudo e copie"
 exportBox.Visible=true
end)
closeExport.Activated:Connect(function() exportBox.Visible=false end)
UIS.InputEnded:Connect(function(input,processed)
 if not enabled or processed or exportBox.Visible then return end
 if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
 lastScreen=Vector2.new(input.Position.X,input.Position.Y)
 aim(lastScreen)
end)
-- Preview is visible while moving the camera, without a permanent large overlay.
RunService.RenderStepped:Connect(function()
 if not enabled or not ghost then return end
 if not ghost.Parent then removeGhost();return end
 if lastScreen then aim(lastScreen) end
end)
task.spawn(function()
 local result=invoke("ping")
 if not result or not result.ok then gui:Destroy() end
end)
