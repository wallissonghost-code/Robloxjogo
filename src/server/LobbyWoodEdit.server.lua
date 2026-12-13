-- Private lobby building sandbox. Catalog is sourced from the imported stall itself.
-- All placement, persistence and export are server-authoritative.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local DSS=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local remote=RS:FindFirstChild("LobbyWoodEdit") or Instance.new("RemoteFunction")
remote.Name="LobbyWoodEdit";remote.Parent=RS
local folder=workspace:FindFirstChild("LobbyWoodCopies") or Instance.new("Folder")
folder.Name="LobbyWoodCopies";folder.Parent=workspace
local ASSET="LobbyAssetPreview_100153971169388"
local STORE=DSS:GetDataStore("LobbyBuildSandboxV1")
local MAX_PARTS=160
local catalogs={}
local layouts={}
local function permitted(p)
 return p.Name=="Ghostzinhuuu21" or (game.CreatorType==Enum.CreatorType.User and p.UserId==game.CreatorId)
end
local function catalog()
 local stall=workspace:FindFirstChild(ASSET)
 if not stall then return nil end
 local parts={}
 for _,obj in ipairs(stall:GetDescendants()) do
  if obj:IsA("BasePart") then table.insert(parts,obj) end
 end
 table.sort(parts,function(a,b)
  if a.Name~=b.Name then return a.Name<b.Name end
  return a:GetFullName()<b:GetFullName()
 end)
 return parts
end
local function near(p,pos)
 local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 return root and (root.Position-pos).Magnitude<=65
end
local function valid(pos)
 return typeof(pos)=="Vector3" and pos.X==pos.X and pos.Y==pos.Y and pos.Z==pos.Z
  and math.abs(pos.X)<250 and pos.Y>-50 and pos.Y<150 and math.abs(pos.Z)<250
end
local function vec(v)
 return {math.round(v.X*100)/100,math.round(v.Y*100)/100,math.round(v.Z*100)/100}
end
local function record(item)
 local p=item.part
 local x,y,z=p.CFrame:ToOrientation()
 return {source=item.source,pos=vec(p.Position),rot={math.round(math.deg(x)*10)/10,math.round(math.deg(y)*10)/10,math.round(math.deg(z)*10)/10},size=vec(p.Size)}
end
local function snapshot(p)
 local data={}
 for _,item in ipairs(layouts[p.UserId] or {}) do
  if item.part.Parent==folder then table.insert(data,record(item)) end
 end
 return {version=1,asset=100153971169388,parts=data}
end
local function save(p)
 local data=snapshot(p)
 local ok,err=pcall(function() STORE:SetAsync("u"..p.UserId,data) end)
 return ok,err
end
local function buildPart(p,source,pos,ry,rx,rz)
 local parts=catalog()
 if not parts or not parts[source] or not valid(pos) then return nil end
 local original=parts[source]
 local clone=original:Clone()
 for _,d in ipairs(clone:GetDescendants()) do
  if d:IsA("LuaSourceContainer") then d:Destroy() end
 end
 clone.Anchored=true;clone.CanCollide=true;clone.CanQuery=true
 clone.Transparency=math.min(original.Transparency,.2)
 clone.CFrame=CFrame.new(pos)*CFrame.fromOrientation(math.rad(rx or 0),math.rad(ry or 0),math.rad(rz or 0))
 clone.Name="Build_"..source
 clone:SetAttribute("BuildOwner",p.UserId)
 clone.Parent=folder
 return {source=source,part=clone}
end
local function restore(p)
 if layouts[p.UserId] then return end
 layouts[p.UserId]={}
 local ok,data=pcall(function() return STORE:GetAsync("u"..p.UserId) end)
 if not ok or type(data)~="table" or type(data.parts)~="table" then return end
 for _,rec in ipairs(data.parts) do
  if #layouts[p.UserId]>=MAX_PARTS then break end
  if type(rec.source)=="number" and type(rec.pos)=="table" and type(rec.rot)=="table" then
   local pos=Vector3.new(tonumber(rec.pos[1]) or 0,tonumber(rec.pos[2]) or 0,tonumber(rec.pos[3]) or 0)
   local item=buildPart(p,rec.source,pos,tonumber(rec.rot[2]) or 0,tonumber(rec.rot[1]) or 0,tonumber(rec.rot[3]) or 0)
   if item then table.insert(layouts[p.UserId],item) end
  end
 end
end
remote.OnServerInvoke=function(p,action,id,data)
 if not permitted(p) then return {error="Acesso restrito ao criador."} end
 if action=="ping" then return {ok=true} end
 if action=="catalog" then
  local parts=catalog()
  if not parts then return {error="Barraca ainda nao carregou."} end
  local items={}
  for i,part in ipairs(parts) do
   items[i]={index=i,name=part.Name,source=part,size=vec(part.Size)}
  end
  restore(p)
  return {items=items,count=#(layouts[p.UserId] or {})}
 end
 restore(p)
 local list=layouts[p.UserId]
 if action=="place" then
  if type(id)~="number" or type(data)~="table" or not valid(data.pos) or not near(p,data.pos) then return {error="Posicao invalida ou distante."} end
  if #list>=MAX_PARTS then return {error="Limite de pecas atingido."} end
  local yaw=tonumber(data.yaw)
  if not yaw or yaw~=yaw or math.abs(yaw)>360 then return {error="Rotacao invalida."} end
  local item=buildPart(p,id,data.pos,yaw)
  if not item then return {error="Peca indisponivel."} end
  table.insert(list,item)
  local ok=save(p)
  return {ok=true,count=#list,saved=ok}
 end
 if action=="undo" then
  local item=table.remove(list)
  if not item then return {error="Nao ha pecas para excluir."} end
  item.part:Destroy()
  local ok=save(p)
  return {ok=true,count=#list,saved=ok}
 end
 if action=="export" then
  local payload=HttpService:JSONEncode(snapshot(p))
  return {json=payload,count=#list}
 end
 if action=="save" then
  local ok,err=save(p)
  return {ok=ok,error=not ok and tostring(err) or nil,count=#list}
 end
 return {error="Acao desconhecida."}
end
Players.PlayerRemoving:Connect(function(p)
 if layouts[p.UserId] then save(p) end
 layouts[p.UserId]=nil
 for _,part in ipairs(folder:GetChildren()) do
  if part:GetAttribute("BuildOwner")==p.UserId then part:Destroy() end
 end
end)
