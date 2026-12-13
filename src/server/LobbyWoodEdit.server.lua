-- Stall selection phase 1: original grouped components, hide/restore and export.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local DSS=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local remote=RS:FindFirstChild("LobbyWoodEdit") or Instance.new("RemoteFunction")
remote.Name="LobbyWoodEdit";remote.Parent=RS
local ASSET="LobbyAssetPreview_100153971169388"
local STORE=DSS:GetDataStore("LobbyStallSelectionV1")
local sessions={}
local function permitted(p)
 return p.Name=="Ghostzinhuuu21" or (game.CreatorType==Enum.CreatorType.User and p.UserId==game.CreatorId)
end
local function stall()
 return workspace:FindFirstChild(ASSET)
end
local function grouped()
 local model=stall()
 if not model then return nil end
 local items={}
 -- Keep imported Models intact: a whole roof or stall section is one selectable item.
 -- Individual loose BaseParts are listed separately.
 for _,child in ipairs(model:GetChildren()) do
  if child:IsA("Model") or child:IsA("BasePart") then
   table.insert(items,child)
  elseif child:IsA("Folder") then
   for _,sub in ipairs(child:GetChildren()) do
    if sub:IsA("Model") or sub:IsA("BasePart") then table.insert(items,sub) end
   end
  end
 end
 table.sort(items,function(a,b)
  if a.Name~=b.Name then return a.Name<b.Name end
  local ca=a:IsA("BasePart") and a.Position or a:GetPivot().Position
  local cb=b:IsA("BasePart") and b.Position or b:GetPivot().Position
  if ca.X~=cb.X then return ca.X<cb.X end
  if ca.Y~=cb.Y then return ca.Y<cb.Y end
  return ca.Z<cb.Z
 end)
 return items
end
local function center(obj)
 return obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
end
local function close(p,obj)
 local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 return root and (root.Position-center(obj)).Magnitude<=60
end
local function session(p)
 if sessions[p.UserId] then return sessions[p.UserId] end
 local state={hidden={},loaded=false}
 sessions[p.UserId]=state
 local ok,data=pcall(function() return STORE:GetAsync("u"..p.UserId) end)
 if ok and type(data)=="table" and type(data.hidden)=="table" then
  for _,id in ipairs(data.hidden) do
   if type(id)=="number" then state.hidden[id]=true end
  end
 end
 state.loaded=ok
 return state
end
local function apply(obj,hide)
 for _,part in ipairs(obj:IsA("BasePart") and {obj} or obj:GetDescendants()) do
  if part:IsA("BasePart") then
   if part:GetAttribute("StallOriginalTransparency")==nil then
    part:SetAttribute("StallOriginalTransparency",part.Transparency)
    part:SetAttribute("StallOriginalCollision",part.CanCollide)
    part:SetAttribute("StallOriginalQuery",part.CanQuery)
   end
   part.Transparency=hide and 1 or part:GetAttribute("StallOriginalTransparency")
   part.CanCollide=hide and false or part:GetAttribute("StallOriginalCollision")
   part.CanQuery=hide and false or part:GetAttribute("StallOriginalQuery")
  end
 end
end
local function restore(p)
 local state=session(p)
 local items=grouped()
 if items then
  for i,obj in ipairs(items) do apply(obj,state.hidden[i]==true) end
 end
 return state,items
end
local function exportData(p)
 local state,items=restore(p)
 local entries={}
 for i,obj in ipairs(items or {}) do
  local cf=obj:IsA("BasePart") and obj.CFrame or obj:GetPivot()
  local rx,ry,rz=cf:ToOrientation()
  table.insert(entries,{id=i,name=obj.Name,kind=obj.ClassName,hidden=state.hidden[i]==true,
   pos={cf.Position.X,cf.Position.Y,cf.Position.Z},
   rot={math.deg(rx),math.deg(ry),math.deg(rz)}})
 end
 return {version=1,asset=100153971169388,items=entries}
end
local function save(p)
 local state=session(p)
 if not state.loaded then return false,"Dados anteriores nao carregados; nao sobrescrevi." end
 local ids={}
 for id,hidden in pairs(state.hidden) do if hidden then table.insert(ids,id) end end
 table.sort(ids)
 local ok,err=pcall(function() STORE:SetAsync("u"..p.UserId,{version=1,hidden=ids}) end)
 return ok,err
end
remote.OnServerInvoke=function(p,action,id)
 if not permitted(p) then return {error="Editor reservado ao criador."} end
 if action=="ping" then return {ok=true} end
 local state,items=restore(p)
 if not items then return {error="Barraca ainda nao carregada."} end
 if action=="catalog" then
  local entries={}
  for i,obj in ipairs(items) do
   entries[i]={id=i,name=obj.Name,instance=obj,hidden=state.hidden[i]==true,kind=obj.ClassName}
  end
  return {items=entries,loaded=state.loaded}
 end
 if action=="visibility" then
  if not state.loaded then return {error="Falha ao carregar dados salvos. Tente novamente."} end
  if type(id)~="number" or not items[id] then return {error="Peca invalida."} end
  if not close(p,items[id]) then return {error="Aproxime-se da barraca."} end
  state.hidden[id]=not state.hidden[id]
  apply(items[id],state.hidden[id])
  local ok,err=save(p)
  return {hidden=state.hidden[id],saved=ok,error=not ok and tostring(err) or nil}
 end
 if action=="export" then
  return {json=HttpService:JSONEncode(exportData(p)),count=#items}
 end
 if action=="copy" then
  return {error="Copia e posicionamento serao implementados na segunda etapa."}
 end
 return {error="Acao desconhecida."}
end
Players.PlayerRemoving:Connect(function(p)
 sessions[p.UserId]=nil
end)
