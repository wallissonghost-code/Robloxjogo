-- Compact mobile-friendly temporary stall wood editor.
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("LobbyWoodEdit")
local gui=Instance.new("ScreenGui")
gui.Name="LobbyWoodEditor"
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=false
gui.Parent=player:WaitForChild("PlayerGui")
local function make(class,parent,props)
 local obj=Instance.new(class)
 for k,v in pairs(props) do obj[k]=v end
 obj.Parent=parent
 return obj
end
local toggle=make("TextButton",gui,{Name="EditToggle",AnchorPoint=Vector2.new(0.5,0),Position=UDim2.fromScale(.52,.015),Size=UDim2.fromOffset(104,34),Text="EDITAR",TextSize=15,Font=Enum.Font.GothamBold,BackgroundColor3=Color3.fromRGB(27,42,58),TextColor3=Color3.new(1,1,1)})
make("UICorner",toggle,{CornerRadius=UDim.new(0,9)})
local panel=make("Frame",gui,{Name="EditorPanel",AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.48),Size=UDim2.new(.82,0,0,274),BackgroundColor3=Color3.fromRGB(19,29,41),Visible=false})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(420,310),MinSize=Vector2.new(270,274)})
make("UICorner",panel,{CornerRadius=UDim.new(0,12)})
local title=make("TextLabel",panel,{Size=UDim2.new(1,-20,0,30),Position=UDim2.fromOffset(10,6),BackgroundTransparency=1,Text="EDITOR DE MADEIRAS",TextColor3=Color3.new(1,1,1),TextSize=16,Font=Enum.Font.GothamBold})
local status=make("TextLabel",panel,{Size=UDim2.new(1,-20,0,40),Position=UDim2.fromOffset(10,34),BackgroundTransparency=1,Text="Toque em uma madeira original da barraca.",TextWrapped=true,TextColor3=Color3.fromRGB(190,212,231),TextSize=12,Font=Enum.Font.Gotham})
local coord=make("TextBox",panel,{Size=UDim2.new(1,-20,0,42),Position=UDim2.fromOffset(10,76),BackgroundColor3=Color3.fromRGB(35,49,65),Text="Coordenadas aparecem aqui",TextColor3=Color3.new(1,1,1),TextSize=12,TextWrapped=true,TextEditable=false,ClearTextOnFocus=false,Font=Enum.Font.Code})
make("UICorner",coord,{CornerRadius=UDim.new(0,7)})
local buttons={}
local function button(label,x,y,w,h)
 local b=make("TextButton",panel,{Text=label,Position=UDim2.new(x,0,0,y),Size=UDim2.new(w,-6,0,h),BackgroundColor3=Color3.fromRGB(43,73,102),TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=13})
 make("UICorner",b,{CornerRadius=UDim.new(0,7)})
 return b
end
local copy=button("COPIAR",.025,125,.32,32)
local remove=button("EXCLUIR",.355,125,.32,32)
local build=button("CONSTRUIR",.685,125,.29,32)
local directions={
 {"X -",Vector3.new(-1,0,0)},{"X +",Vector3.new(1,0,0)},
 {"Y -",Vector3.new(0,-1,0)},{"Y +",Vector3.new(0,1,0)},
 {"Z -",Vector3.new(0,0,-1)},{"Z +",Vector3.new(0,0,1)}
}
local moveButtons={}
for i,item in ipairs(directions) do
 local col=(i-1)%3
 local row=math.floor((i-1)/3)
 moveButtons[i]=button(item[1],.025+col*.33,165+row*35,.32,30)
end
local rotateLeft=button("GIRAR -15°",.025,237,.47,30)
local rotateRight=button("GIRAR +15°",.505,237,.47,30)
local selectedOriginal=nil
local selectedId=nil
local selectedPart=nil
local editing=false
local step=1
local busy=false
local function format(n) return string.format("%.2f",n) end
local function update(data)
 if data and data.part then
  selectedId=data.part.id
  coord.Text=string.format("X %s  Y %s  Z %s  |  RX %s  RY %s  RZ %s",
   format(data.part.x),format(data.part.y),format(data.part.z),
   format(data.part.rx),format(data.part.ry),format(data.part.rz))
  status.Text="Copia selecionada. Use X/Y/Z e GIRAR para posicionar."
 elseif data and data.error then
  status.Text=data.error
 end
end
local function call(action,id,value)
 if busy then return end
 busy=true
 local ok,result=pcall(function() return remote:InvokeServer(action,id,value) end)
 busy=false
 if ok then update(result);return result end
 status.Text="Falha na comunicacao com o servidor."
end
toggle.Activated:Connect(function()
 editing=not editing
 panel.Visible=editing
 toggle.Text=editing and "FECHAR" or "EDITAR"
end)
copy.Activated:Connect(function()
 if not selectedOriginal then status.Text="Toque primeiro numa madeira ORIGINAL da barraca.";return end
 local result=call("copy",selectedOriginal)
 if result and result.part then
  selectedPart=nil
  status.Text="Copia criada! Toque na copia ou ajuste pelos botoes."
 end
end)
remove.Activated:Connect(function()
 if not selectedId then status.Text="Selecione uma copia para excluir.";return end
 local result=call("delete",selectedId)
 if result and result.deleted then
  selectedId=nil;selectedPart=nil;coord.Text="Copia excluida"
  status.Text="Excluida. A madeira original permanece intacta."
 end
end)
build.Activated:Connect(function()
 if not selectedId then status.Text="Copie uma madeira antes de construir.";return end
 local result=call("get",selectedId)
 if result and result.part then
  status.Text="Posicao pronta! Toque e segure o campo de coordenadas para copiar e me enviar."
 end
end)
for i,item in ipairs(directions) do
 moveButtons[i].Activated:Connect(function()
  if selectedId then call("move",selectedId,item[2]*step) else status.Text="Copie uma madeira primeiro." end
 end)
end
rotateLeft.Activated:Connect(function() if selectedId then call("rotate",selectedId,-15) end end)
rotateRight.Activated:Connect(function() if selectedId then call("rotate",selectedId,15) end end)
-- Select a piece by tapping it in the world while the editor is open.
local function selectAt(screenPos)
 if not editing then return end
 local camera=workspace.CurrentCamera
 if not camera then return end
 local ray=camera:ViewportPointToRay(screenPos.X,screenPos.Y)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Include
 local stall=workspace:FindFirstChild("LobbyAssetPreview_100153971169388")
 local clones=workspace:FindFirstChild("LobbyWoodCopies")
 local targets={}
 if stall then table.insert(targets,stall) end
 if clones then table.insert(targets,clones) end
 if #targets==0 then return end
 params.FilterDescendantsInstances=targets
 local hit=workspace:Raycast(ray.Origin,ray.Direction*400,params)
 if not hit then return end
 local part=hit.Instance
 if clones and part:IsDescendantOf(clones) then
  local id=part:GetAttribute("WoodEditId")
  if id then selectedOriginal=nil;selectedId=id;selectedPart=part;call("get",id) end
 elseif stall and part:IsDescendantOf(stall) then
  selectedOriginal=part;selectedId=nil;selectedPart=nil
  coord.Text="Original: "..part.Name
  status.Text="Madeira selecionada. Aperte COPIAR."
 end
end
UIS.InputEnded:Connect(function(input,processed)
 if not editing or processed then return end
 if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then
  selectAt(input.Position)
 end
end)
-- Hide the editor for other players; the server separately validates permissions.
task.spawn(function()
 local ok,result=pcall(function() return remote:InvokeServer("ping") end)
 if not ok or not result or not result.ok then gui:Destroy() end
end)
