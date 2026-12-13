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
-- Native Roblox tool: equip from the existing hotbar and tap a surface to place.
local UIS=game:GetService("UserInputService")
local gui=Instance.new("ScreenGui")
gui.Name="LobbyWoodPlacement";gui.ResetOnSpawn=false;gui.Parent=player:WaitForChild("PlayerGui")
local function button(text,x)
 local b=Instance.new("TextButton")
 b.Name=text;b.Text=text;b.Font=Enum.Font.GothamBold;b.TextSize=12
 b.TextColor3=Color3.new(1,1,1)
 b.BackgroundColor3=Color3.fromRGB(32,54,77)
 b.AnchorPoint=Vector2.new(.5,0)
 b.Position=UDim2.new(.5,x,0,42)
 b.Size=UDim2.fromOffset(78,29)
 b.Visible=false;b.Parent=gui
 local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,7);corner.Parent=b
 return b
end
local rotate=button("GIRAR",-84)
local remove=button("EXCLUIR",0)
local up=button("SUBIR",84)
local active=nil
local wired={}
local mouse=player:GetMouse()
local function invoke(action,id,data)
 local ok,result=pcall(function() return remote:InvokeServer(action,id,data) end)
 if not ok or not result or result.error then
  warn("[LobbyWood] Action failed:",action,ok and result and result.error or result)
 end
 return ok and result or nil
end
local function equip(tool)
 active=tool
 rotate.Visible=tool~=nil;remove.Visible=tool~=nil;up.Visible=tool~=nil
end
rotate.Activated:Connect(function() invoke("rotateTool") end)
remove.Activated:Connect(function() invoke("deleteLast") end)
up.Activated:Connect(function() invoke("moveLast",nil,Vector3.new(0,.5,0)) end)
local function wire(tool)
 if not tool:IsA("Tool") or not tool:GetAttribute("LobbyWoodTool") or wired[tool] then return end
 wired[tool]=true
 tool.Equipped:Connect(function() equip(tool) end)
 tool.Unequipped:Connect(function() if active==tool then equip(nil) end end)
 tool.Activated:Connect(function()
  if active~=tool then return end
  local target=mouse.Target
  if not target then return end
  invoke("placeTool",tool:GetAttribute("WoodToolId"),mouse.Hit.Position)
 end)
 tool.Destroying:Connect(function() wired[tool]=nil end)
end
local function watch(container)
 for _,child in ipairs(container:GetChildren()) do wire(child) end
 container.ChildAdded:Connect(wire)
end
watch(player:WaitForChild("Backpack"))
local function onCharacter(char)
 equip(nil);watch(char)
end
if player.Character then onCharacter(player.Character) end
player.CharacterAdded:Connect(onCharacter)
