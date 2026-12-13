-- Temporary numbered, touch-friendly stall construction editor.
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("LobbyWoodEdit")
local gui=Instance.new("ScreenGui")
gui.Name="LobbyWoodEditor"
gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")
local function ui(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in pairs(props) do o[k]=v end
 o.Parent=parent
 return o
end
local function btn(parent,text,size,pos)
 local b=ui("TextButton",parent,{Text=text,Size=size,Position=pos,BackgroundColor3=Color3.fromRGB(37,63,88),TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=12})
 ui("UICorner",b,{CornerRadius=UDim.new(0,7)})
 return b
end
local toggle=btn(gui,"EDITAR",UDim2.fromOffset(78,28),UDim2.new(.5,-39,0,5))
local bar=ui("Frame",gui,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,37),Size=UDim2.new(.8,0,0,84),BackgroundColor3=Color3.fromRGB(19,30,43),Visible=false})
ui("UISizeConstraint",bar,{MaxSize=Vector2.new(620,84)})
ui("UICorner",bar,{CornerRadius=UDim.new(0,8)})
local status=ui("TextLabel",bar,{Size=UDim2.new(1,-8,0,17),Position=UDim2.fromOffset(4,2),Text="Selecione um numero. Copie ou oculte.",BackgroundTransparency=1,TextColor3=Color3.fromRGB(225,234,244),TextSize=11,Font=Enum.Font.Gotham,TextTruncate=Enum.TextTruncate.AtEnd})
local scroll=ui("ScrollingFrame",bar,{Position=UDim2.fromOffset(4,20),Size=UDim2.new(1,-8,0,28),BackgroundTransparency=1,ScrollBarThickness=2,ScrollingDirection=Enum.ScrollingDirection.X,CanvasSize=UDim2.fromOffset(0,0)})
local layout=ui("UIListLayout",scroll,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder})
local actions=ui("Frame",bar,{Position=UDim2.fromOffset(4,52),Size=UDim2.new(1,-8,0,28),BackgroundTransparency=1})
local function action(text,index,count)
 return btn(actions,text,UDim2.new(1/count,-4,1,0),UDim2.new((index-1)/count,2,0,0))
end
local copy=action("COPIAR",1,6)
local show=action("TIRAR",2,6)
local build=action("COLOCAR",3,6)
local rotate=action("GIRAR",4,6)
local remove=action("EXCLUIR",5,6)
local fine=action("MOVER",6,6)
local editing=false
local placing=false
local selectedOriginal=nil
local selectedId=nil
local entries={}
local numbered={}
local step=1
local function call(action,id,value)
 local ok,result=pcall(function() return remote:InvokeServer(action,id,value) end)
 if not ok then status.Text="Erro de conexao";return nil end
 if result and result.error then status.Text=result.error end
 return result
end
local function describe(data)
 if data and data.part then
  selectedId=data.part.id
  status.Text=string.format("Copia #%d: X %.1f Y %.1f Z %.1f | Giro %.0f",data.part.id,data.part.x,data.part.y,data.part.z,data.part.ry)
 end
end
local function clearNumbers()
 for _,g in ipairs(numbered) do g:Destroy() end
 table.clear(numbered)
end
local function refresh()
 clearNumbers()
 for _,child in ipairs(scroll:GetChildren()) do
  if child:IsA("TextButton") then child:Destroy() end
 end
 local result=call("list")
 if not result or not result.entries then return end
 entries=result.entries
 for i,entry in ipairs(entries) do
  local b=btn(scroll,tostring(i),UDim2.fromOffset(29,24),UDim2.fromOffset(0,0))
  b.LayoutOrder=i
  b.BackgroundColor3=entry.visible and Color3.fromRGB(48,88,119) or Color3.fromRGB(94,53,54)
  b.Activated:Connect(function()
   selectedOriginal=entry.part
   selectedId=nil
   placing=false
   status.Text="Madeira #"..i..(entry.visible and " selecionada" or " oculta").." | COPIAR ou TIRAR"
  end)
  if entry.visible and entry.part and entry.part:IsA("BasePart") then
   local tag=ui("BillboardGui",gui,{Adornee=entry.part,Size=UDim2.fromOffset(28,28),AlwaysOnTop=true,StudsOffsetWorldSpace=Vector3.new(0,entry.part.Size.Y*.5+.6,0)})
   local label=ui("TextLabel",tag,{Size=UDim2.fromScale(1,1),Text=tostring(i),BackgroundColor3=Color3.fromRGB(24,58,83),TextColor3=Color3.new(1,1,1),TextSize=14,Font=Enum.Font.GothamBold})
   ui("UICorner",label,{CornerRadius=UDim.new(1,0)})
   table.insert(numbered,tag)
  end
 end
 scroll.CanvasSize=UDim2.fromOffset(#entries*33,0)
end
toggle.Activated:Connect(function()
 editing=not editing
 placing=false
 bar.Visible=editing
 toggle.Text=editing and "FECHAR" or "EDITAR"
 if editing then refresh() else clearNumbers() end
end)
copy.Activated:Connect(function()
 if not selectedOriginal then status.Text="Escolha um numero primeiro";return end
 describe(call("copy",selectedOriginal))
end)
show.Activated:Connect(function()
 if not selectedOriginal then status.Text="Escolha um numero primeiro";return end
 local result=call("visibility",selectedOriginal)
 if result and result.visible~=nil then
  status.Text=result.visible and "Madeira restaurada" or "Madeira escondida"
  refresh()
 end
end)
build.Activated:Connect(function()
 if not selectedId then status.Text="COPIAR primeiro";return end
 placing=true
 status.Text="Toque no CHAO ou na barraca para colocar a copia"
end)
rotate.Activated:Connect(function()
 if not selectedId then return end
 describe(call("rotate",selectedId,15))
end)
remove.Activated:Connect(function()
 if not selectedId then return end
 local result=call("delete",selectedId)
 if result and result.deleted then selectedId=nil;placing=false;status.Text="Copia excluida" end
end)
fine.Activated:Connect(function()
 if not selectedId then status.Text="Copie uma madeira primeiro";return end
 -- Small upward correction; subsequent placement is done by touching the world.
 describe(call("move",selectedId,Vector3.new(0,.5,0)))
end)
local function rayAt(pos,includeCopies)
 local camera=workspace.CurrentCamera
 if not camera then return nil end
 local ray=camera:ViewportPointToRay(pos.X,pos.Y)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 local ignore={}
 if player.Character then table.insert(ignore,player.Character) end
 local copies=workspace:FindFirstChild("LobbyWoodCopies")
 if copies then table.insert(ignore,copies) end
 params.FilterDescendantsInstances=ignore
 return workspace:Raycast(ray.Origin,ray.Direction*300,params)
end
UIS.InputEnded:Connect(function(input,processed)
 if not editing or processed then return end
 if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
 local hit=rayAt(input.Position)
 if not hit then return end
 if placing and selectedId then
  local result=call("place",selectedId,hit.Position)
  if result and result.part then
   describe(result)
   placing=false
  end
  return
 end
 for i,entry in ipairs(entries) do
  if entry.part==hit.Instance then
   selectedOriginal=entry.part
   selectedId=nil
   status.Text="Madeira #"..i.." selecionada | COPIAR ou TIRAR"
   return
  end
 end
end)
task.spawn(function()
 local result=call("ping")
 if not result or not result.ok then gui:Destroy() end
end)
