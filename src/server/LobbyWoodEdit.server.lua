-- Creator-only temporary editor: select existing stall wood, copy to Roblox hotbar,
-- then place actual copies with the equipped tool. No permanent map writes.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local remote=RS:FindFirstChild("LobbyWoodEdit") or Instance.new("RemoteFunction")
remote.Name="LobbyWoodEdit";remote.Parent=RS
local folder=workspace:FindFirstChild("LobbyWoodCopies") or Instance.new("Folder")
folder.Name="LobbyWoodCopies";folder.Parent=workspace
local ASSET="LobbyAssetPreview_100153971169388"
local MAX_COPIES=80
local templates={}
local placed={}
local hidden={}
local serial=0
local function permitted(p)
 return p.Name=="Ghostzinhuuu21" or (game.CreatorType==Enum.CreatorType.User and p.UserId==game.CreatorId)
end
local function isWood(part)
 if not part:IsA("BasePart") then return false end
 if part.Material==Enum.Material.Wood or part.Material==Enum.Material.WoodPlanks then return true end
 local c=part.Color
 return c.R>c.B*1.28 and c.G>c.B*1.10 and c.R>c.G*1.08
end
local function isOriginal(part)
 local stall=workspace:FindFirstChild(ASSET)
 return stall and typeof(part)=="Instance" and part:IsDescendantOf(stall) and isWood(part)
end
local function near(p,position,range)
 local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 return root and (root.Position-position).Magnitude<=range
end
local function list()
 local stall=workspace:FindFirstChild(ASSET)
 local parts={}
 if stall then
  for _,part in ipairs(stall:GetDescendants()) do
   if isWood(part) then table.insert(parts,part) end
  end
 end
 table.sort(parts,function(a,b)
  if a.Name~=b.Name then return a.Name<b.Name end
  if a.Position.X~=b.Position.X then return a.Position.X<b.Position.X end
  if a.Position.Y~=b.Position.Y then return a.Position.Y<b.Position.Y end
  return a.Position.Z<b.Position.Z
 end)
 return parts
end
local function describe(part)
 local rx,ry,rz=part.CFrame:ToOrientation()
 return {x=part.Position.X,y=part.Position.Y,z=part.Position.Z,
  rx=math.deg(rx),ry=math.deg(ry),rz=math.deg(rz),sx=part.Size.X,sy=part.Size.Y,sz=part.Size.Z,id=part:GetAttribute("WoodEditId"),name=part.Name}
end
remote.OnServerInvoke=function(p,action,id,data)
 if not permitted(p) then return {error="Editor reservado ao criador."} end
 if action=="ping" then return {ok=true} end
 if action=="list" then
  local entries={}
  for i,part in ipairs(list()) do entries[i]={part=part,visible=not hidden[part]} end
  return {entries=entries}
 end
 if action=="visibility" then
  if not isOriginal(id) or not near(p,id.Position,25) then return {error="Aproxime-se da madeira."} end
  hidden[id]=not hidden[id]
  id.Transparency=hidden[id] and 1 or 0
  id.CanCollide=not hidden[id]
  id.CanQuery=not hidden[id]
  return {visible=not hidden[id]}
 end
 if action=="copy" then
  if not isOriginal(id) or not near(p,id.Position,25) then return {error="Aproxime-se da madeira original."} end
  serial+=1
  local tool=Instance.new("Tool")
  tool.Name="Madeira "..serial
  tool.ToolTip="Toque no mapa para construir uma copia"
  tool.RequiresHandle=false
  tool.CanBeDropped=false
  tool:SetAttribute("LobbyWoodTool",true)
  tool:SetAttribute("WoodToolId",serial)
  tool.Parent=p:WaitForChild("Backpack")
  templates[serial]={owner=p.UserId,source=id,tool=tool}
  return {tool=tool,number=serial}
 end
 if action=="placeTool" then
  local entry=templates[id]
  if not entry or entry.owner~=p.UserId or not entry.tool or entry.tool.Parent~=p.Character then
   return {error="Equipe a madeira na hotbar."}
  end
  if not isOriginal(entry.source) then return {error="Madeira original indisponivel."} end
  if typeof(data)~="Vector3" or not near(p,data,35) then return {error="Local muito distante."} end
  if math.abs(data.X)>250 or math.abs(data.Y)>150 or math.abs(data.Z)>250 then return {error="Fora do lobby."} end
  if #folder:GetChildren()>=MAX_COPIES then return {error="Limite de construcoes atingido."} end
  local clone=entry.source:Clone()
  for _,desc in ipairs(clone:GetDescendants()) do
   if desc:IsA("LuaSourceContainer") then desc:Destroy() end
  end
  clone.Anchored=true
  clone.CanCollide=true
  clone.CanQuery=true
  clone.Transparency=0
  clone.Name="MadeiraConstruida_"..id
  clone:SetAttribute("WoodEditOwner",p.UserId)
  clone:SetAttribute("WoodEditId",id)
  -- Align the bottom of the copied piece with the selected surface.
  clone.CFrame=CFrame.new(data+Vector3.new(0,clone.Size.Y/2,0))*(entry.source.CFrame-entry.source.Position)
  clone.Parent=folder
  placed[p.UserId]=clone
  return {part=describe(clone)}
 end
 if action=="getLast" then
  local part=placed[p.UserId]
  if not part or part.Parent~=folder then return {error="Coloque uma madeira primeiro."} end
  return {part=describe(part)}
 end
 if action=="rotateTool" then
  local part=placed[p.UserId]
  if not part or part.Parent~=folder then return {error="Coloque uma madeira primeiro."} end
  part.CFrame=part.CFrame*CFrame.Angles(0,math.rad(15),0)
  return {part=describe(part)}
 end
 if action=="deleteLast" then
  local part=placed[p.UserId]
  if not part or part.Parent~=folder then return {error="Nenhuma madeira para excluir."} end
  part:Destroy();placed[p.UserId]=nil
  return {deleted=true}
 end
 if action=="moveLast" then
  local part=placed[p.UserId]
  if not part or part.Parent~=folder then return {error="Coloque uma madeira primeiro."} end
  if typeof(data)~="Vector3" or data.Magnitude>2 or data.Magnitude<0.001 then return {error="Movimento invalido."} end
  if not near(p,part.Position+data,45) then return {error="Aproxime-se da construcao."} end
  part.CFrame=part.CFrame+data
  return {part=describe(part)}
 end
 return {error="Acao desconhecida."}
end
Players.PlayerRemoving:Connect(function(p)
 for id,entry in pairs(templates) do if entry.owner==p.UserId then templates[id]=nil end end
 placed[p.UserId]=nil
 for _,part in ipairs(folder:GetChildren()) do
  if part:GetAttribute("WoodEditOwner")==p.UserId then part:Destroy() end
 end
end)
