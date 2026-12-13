-- Altar-style proximity interaction for copying stall wood.
-- No editor overlay, numbered labels or world selection.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("LobbyWoodEdit")
local ASSET="LobbyAssetPreview_100153971169388"
local prompts={}
local function isWood(part)
 if not part:IsA("BasePart") then return false end
 if part.Material==Enum.Material.Wood or part.Material==Enum.Material.WoodPlanks then return true end
 local c=part.Color
 return c.R>c.B*1.28 and c.G>c.B*1.10 and c.R>c.G*1.08
end
local function copy(part)
 local ok,result=pcall(function() return remote:InvokeServer("copy",part) end)
 if not ok or not result or result.error then
  warn("[LobbyWood] Copy failed:",ok and result and result.error or result)
 end
end
local function addPrompt(part)
 if prompts[part] or not isWood(part) then return end
 local prompt=Instance.new("ProximityPrompt")
 prompt.Name="CopiarMadeira"
 prompt.ActionText="Copiar"
 prompt.ObjectText="Madeira da barraca"
 prompt.KeyboardKeyCode=Enum.KeyCode.E
 prompt.MaxActivationDistance=9
 prompt.HoldDuration=0
 prompt.RequiresLineOfSight=true
 prompt.Style=Enum.ProximityPromptStyle.Default
 prompt.Parent=part
 prompt.Triggered:Connect(function() copy(part) end)
 prompts[part]=prompt
end
local function attach(stall)
 for _,part in ipairs(stall:GetDescendants()) do addPrompt(part) end
 stall.DescendantAdded:Connect(function(part)
  if part:IsA("BasePart") then addPrompt(part) end
 end)
end
task.spawn(function()
 local ok,result=pcall(function() return remote:InvokeServer("ping") end)
 if not ok or not result or not result.ok then return end
 local stall=workspace:WaitForChild(ASSET,40)
 if stall then attach(stall) end
end)
-- Compact positioning controls appear only when a copied wood Tool is equipped.
local UIS=game:GetService("UserInputService")
local gui=Instance.new("ScreenGui")
gui.Name="LobbyWoodPlacement";gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")
local function make(class,parent,props)
 local obj=Instance.new(class)
 for key,value in pairs(props) do obj[key]=value end
 obj.Parent=parent
 return obj
end
local panel=make("Frame",gui,{
 Name="PositionControls",AnchorPoint=Vector2.new(.5,0),
 Position=UDim2.new(.5,0,0,40),Size=UDim2.fromOffset(328,106),
 BackgroundColor3=Color3.fromRGB(18,30,44),BackgroundTransparency=.1,Visible=false})
make("UICorner",panel,{CornerRadius=UDim.new(0,9)})
local function button(text,x,y,w,h)
 local b=make("TextButton",panel,{Text=text,Font=Enum.Font.GothamBold,TextSize=12,
  TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(37,64,90),
  Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h)})
 make("UICorner",b,{CornerRadius=UDim.new(0,5)})
 return b
end
local buttons={
 {button("X -",5,5,49,26),Vector3.new(-1,0,0)},
 {button("X +",59,5,49,26),Vector3.new(1,0,0)},
 {button("Y -",113,5,49,26),Vector3.new(0,-1,0)},
 {button("Y +",167,5,49,26),Vector3.new(0,1,0)},
 {button("Z -",221,5,49,26),Vector3.new(0,0,-1)},
 {button("Z +",275,5,48,26),Vector3.new(0,0,1)}
}
local rotate=button("GIRAR",5,36,76,25)
local remove=button("EXCLUIR",86,36,76,25)
local stepButton=button("PASSO 0.5",167,36,156,25)
local coordinates=make("TextBox",panel,{
 Name="Coordinates",Position=UDim2.fromOffset(5,66),Size=UDim2.fromOffset(318,35),
 Text="Coloque a madeira para ver coordenadas",TextWrapped=true,
 TextColor3=Color3.fromRGB(235,245,255),BackgroundColor3=Color3.fromRGB(27,43,59),
 Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,TextEditable=true,
 MultiLine=false})
make("UICorner",coordinates,{CornerRadius=UDim.new(0,5)})
local active=nil
local wired={}
local mouse=player:GetMouse()
local step=.5
local lastCoordinates=""
local function invoke(action,id,data)
 local ok,result=pcall(function() return remote:InvokeServer(action,id,data) end)
 if not ok then
  warn("[LobbyWood] Server error:",action,result)
  return nil
 end
 if result and result.error then
  warn("[LobbyWood] Action failed:",action,result.error)
 end
 return result
end
local function showCoordinates(result)
 if not result or not result.part then return end
 local p=result.part
 lastCoordinates=string.format(
  "Madeira #%s | Pos (%.2f, %.2f, %.2f) | Rot (%.1f, %.1f, %.1f) | Tam (%.2f, %.2f, %.2f)",
  tostring(p.id or "?"),p.x,p.y,p.z,p.rx,p.ry,p.rz,p.sx,p.sy,p.sz)
 coordinates.Text=lastCoordinates
end
local function equipped(tool)
 active=tool
 panel.Visible=tool~=nil
 if tool then
  local result=invoke("getLast")
  if result and result.part then showCoordinates(result) end
 end
end
for _,entry in ipairs(buttons) do
 entry[1].Activated:Connect(function()
  if not active then return end
  showCoordinates(invoke("moveLast",nil,entry[2]*step))
 end)
end
rotate.Activated:Connect(function()
 if active then showCoordinates(invoke("rotateTool")) end
end)
remove.Activated:Connect(function()
 if not active then return end
 local result=invoke("deleteLast")
 if result and result.deleted then
  lastCoordinates=""
  coordinates.Text="Madeira excluida. Toque no mapa para colocar."
 end
end)
stepButton.Activated:Connect(function()
 step=step==.5 and .1 or (step==.1 and 1 or .5)
 stepButton.Text="PASSO "..tostring(step)
end)
-- TextBox is selectable on iOS/Android. Tap and hold, select all, copy.
coordinates.Focused:Connect(function()
 if lastCoordinates~="" then coordinates.Text=lastCoordinates end
end)
coordinates.FocusLost:Connect(function()
 if lastCoordinates~="" then coordinates.Text=lastCoordinates end
end)
local function wire(tool)
 if not tool:IsA("Tool") or not tool:GetAttribute("LobbyWoodTool") or wired[tool] then return end
 wired[tool]=true
 tool.Equipped:Connect(function() equipped(tool) end)
 tool.Unequipped:Connect(function() if active==tool then equipped(nil) end end)
 tool.Activated:Connect(function()
  if active~=tool or UIS:GetFocusedTextBox() then return end
  if not mouse.Target then return end
  showCoordinates(invoke("placeTool",tool:GetAttribute("WoodToolId"),mouse.Hit.Position))
 end)
 tool.Destroying:Connect(function() wired[tool]=nil end)
end
local function watch(container)
 for _,child in ipairs(container:GetChildren()) do wire(child) end
 container.ChildAdded:Connect(wire)
end
watch(player:WaitForChild("Backpack"))
local function onCharacter(char)
 equipped(nil)
 watch(char)
end
if player.Character then onCharacter(player.Character) end
player.CharacterAdded:Connect(onCharacter)
