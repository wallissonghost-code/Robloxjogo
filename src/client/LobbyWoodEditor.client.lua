-- Creator-only minimal wood selection. Copied pieces use Roblox's native hotbar.
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("LobbyWoodEdit")
local gui=Instance.new("ScreenGui")
gui.Name="LobbyWoodEditor";gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")
local function make(class,parent,props)
 local o=Instance.new(class)
 for k,v in pairs(props) do o[k]=v end
 o.Parent=parent
 return o
end
local function button(parent,label,pos,size)
 local b=make("TextButton",parent,{Text=label,Position=pos,Size=size,
  BackgroundColor3=Color3.fromRGB(31,57,81),TextColor3=Color3.new(1,1,1),
  Font=Enum.Font.GothamBold,TextSize=12})
 make("UICorner",b,{CornerRadius=UDim.new(0,7)})
 return b
end
local toggle=button(gui,"EDITAR",UDim2.new(.5,-38,0,5),UDim2.fromOffset(76,28))
local panel=make("Frame",gui,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,37),
 Size=UDim2.new(.75,0,0,70),BackgroundColor3=Color3.fromRGB(19,29,42),Visible=false})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(500,70)})
make("UICorner",panel,{CornerRadius=UDim.new(0,8)})
local status=make("TextLabel",panel,{Position=UDim2.fromOffset(5,3),Size=UDim2.new(1,-10,0,18),
 Text="Chegue perto e toque na madeira.",TextColor3=Color3.new(1,1,1),
 TextTruncate=Enum.TextTruncate.AtEnd,TextSize=11,Font=Enum.Font.Gotham,BackgroundTransparency=1})
local copy=button(panel,"COPIAR",UDim2.new(0,5,0,25),UDim2.new(.5,-8,0,38))
local hide=button(panel,"TIRAR",UDim2.new(.5,3,0,25),UDim2.new(.5,-8,0,38))
local selected=nil
local entries={}
local editing=false
local highlight=make("Highlight",workspace.CurrentCamera,{Name="WoodSelection",FillColor=Color3.fromRGB(38,185,255),
 OutlineColor=Color3.fromRGB(255,255,255),FillTransparency=.72,OutlineTransparency=0,Enabled=false,
 DepthMode=Enum.HighlightDepthMode.AlwaysOnTop})
local function invoke(action,id,data)
 local ok,result=pcall(function() return remote:InvokeServer(action,id,data) end)
 if not ok then status.Text="Erro de conexao";return nil end
 if result and result.error then status.Text=result.error end
 return result
end
local function refresh()
 local r=invoke("list")
 if r and r.entries then entries=r.entries end
end
local function selectPart(part)
 if not part or not part:IsA("BasePart") then return end
 local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
 if not root or (root.Position-part.Position).Magnitude>25 then
  status.Text="Aproxime-se da madeira.";return
 end
 for i,entry in ipairs(entries) do
  if entry.part==part and entry.visible then
   selected=part
   highlight.Adornee=part;highlight.Enabled=true
   status.Text="SELECIONADO: Madeira #"..i.." | "..part.Name
   copy.BackgroundColor3=Color3.fromRGB(20,107,136)
   return
  end
 end
 status.Text="Toque numa madeira da barraca."
end
toggle.Activated:Connect(function()
 editing=not editing
 panel.Visible=editing
 toggle.Text=editing and "FECHAR" or "EDITAR"
 if editing then refresh() else selected=nil;highlight.Enabled=false end
end)
copy.Activated:Connect(function()
 if not selected then status.Text="Toque numa madeira primeiro.";return end
 local result=invoke("copy",selected)
 if result and result.tool then
  status.Text="Copiada! Equipe MADEIRA na hotbar para colocar."
  panel.Visible=false;editing=false;toggle.Text="EDITAR"
  highlight.Enabled=false
 end
end)
hide.Activated:Connect(function()
 if not selected then status.Text="Toque numa madeira primeiro.";return end
 local result=invoke("visibility",selected)
 if result and result.visible~=nil then
  status.Text=result.visible and "Madeira restaurada." or "Madeira retirada."
  selected=nil;highlight.Enabled=false;refresh()
 end
end)
local function worldRay(screenPos)
 local camera=workspace.CurrentCamera
 if not camera then return nil end
 local ray=camera:ViewportPointToRay(screenPos.X,screenPos.Y)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 local ignore={}
 if player.Character then table.insert(ignore,player.Character) end
 params.FilterDescendantsInstances=ignore
 return workspace:Raycast(ray.Origin,ray.Direction*150,params)
end
UIS.InputEnded:Connect(function(input,processed)
 if not editing or processed then return end
 if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
 local hit=worldRay(input.Position)
 if hit then selectPart(hit.Instance) end
end)
-- Native Tool.Activated supports both the mobile tool button and mouse click.
local wired={}
local toolStatus=make("TextLabel",gui,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,112),
 Size=UDim2.fromOffset(290,24),Text="",Visible=false,BackgroundColor3=Color3.fromRGB(19,29,42),
 TextColor3=Color3.new(1,1,1),TextSize=11,Font=Enum.Font.GothamBold})
make("UICorner",toolStatus,{CornerRadius=UDim.new(0,6)})
local controls=make("Frame",gui,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,140),
 Size=UDim2.fromOffset(290,30),BackgroundTransparency=1,Visible=false})
local rotate=button(controls,"GIRAR",UDim2.fromScale(0,0),UDim2.new(.33,-3,1,0))
local move=button(controls,"SUBIR",UDim2.fromScale(.33,0),UDim2.new(.33,-3,1,0))
local remove=button(controls,"EXCLUIR",UDim2.fromScale(.66,0),UDim2.new(.34,-3,1,0))
local equipped=nil
local mouse=player:GetMouse()
local function setEquipped(tool)
 equipped=tool
 controls.Visible=tool~=nil
 toolStatus.Visible=tool~=nil
 toolStatus.Text=tool and "Toque no mapa para colocar a madeira" or ""
end
rotate.Activated:Connect(function()
 local r=invoke("rotateTool")
 if r and r.part then toolStatus.Text=string.format("Giro: X %.1f Y %.1f Z %.1f",r.part.x,r.part.y,r.part.z) end
end)
move.Activated:Connect(function()
 local r=invoke("moveLast",nil,Vector3.new(0,.5,0))
 if r and r.part then toolStatus.Text="Madeira elevada 0,5 stud" end
end)
remove.Activated:Connect(function()
 local r=invoke("deleteLast")
 if r and r.deleted then toolStatus.Text="Ultima madeira excluida" end
end)
local function wireTool(tool)
 if not tool:IsA("Tool") or not tool:GetAttribute("LobbyWoodTool") or wired[tool] then return end
 wired[tool]=true
 tool.Equipped:Connect(function() setEquipped(tool) end)
 tool.Unequipped:Connect(function() if equipped==tool then setEquipped(nil) end end)
 tool.Activated:Connect(function()
  if equipped~=tool then return end
  local camera=workspace.CurrentCamera
  if not camera then return end
  local hit=worldRay(UIS:GetMouseLocation())
  -- Mouse.Hit is also populated by Roblox on touch Tool.Activated.
  local target=hit and hit.Position or (mouse.Target and mouse.Hit.Position)
  if not target then toolStatus.Text="Aponte para o mapa.";return end
  local r=invoke("placeTool",tool:GetAttribute("WoodToolId"),target)
  if r and r.part then
   toolStatus.Text=string.format("Colocada: X %.1f Y %.1f Z %.1f",r.part.x,r.part.y,r.part.z)
  end
 end)
 tool.Destroying:Connect(function() wired[tool]=nil end)
end
local function watch(container)
 for _,child in ipairs(container:GetChildren()) do wireTool(child) end
 container.ChildAdded:Connect(wireTool)
end
watch(player:WaitForChild("Backpack"))
local function characterAdded(char)
 setEquipped(nil)
 watch(char)
end
if player.Character then characterAdded(player.Character) end
player.CharacterAdded:Connect(characterAdded)
task.spawn(function()
 local r=invoke("ping")
 if not r or not r.ok then gui:Destroy() end
end)
