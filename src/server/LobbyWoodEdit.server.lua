-- Permanent (per server session) stall part deletion with compact numbering.
-- Removed parts are destroyed, not made transparent. Stable original IDs persist in DataStore.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local DSS=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local remote=RS:FindFirstChild("LobbyWoodEdit") or Instance.new("RemoteFunction")
remote.Name="LobbyWoodEdit";remote.Parent=RS
local ASSET="LobbyAssetPreview_100153971169388"
local STORE=DSS:GetDataStore("LobbyStallDeletedPartsV4")
local BASE_DELETED=50
local initial=nil
local state=nil
local function permitted(p)
 return p.Name=="Ghostzinhuuu21" or (game.CreatorType==Enum.CreatorType.User and p.UserId==game.CreatorId)
end
local function originalParts()
 local model=workspace:FindFirstChild(ASSET)
 if not model then return nil end
 local parts={}
 for _,obj in ipairs(model:GetDescendants()) do
  if obj:IsA("BasePart") then table.insert(parts,obj) end
 end
 table.sort(parts,function(a,b)
  local pa,pb=a:GetFullName(),b:GetFullName()
  if pa~=pb then return pa<pb end
  local ca,cb=a.Position,b.Position
  if ca.X~=cb.X then return ca.X<cb.X end
  if ca.Y~=cb.Y then return ca.Y<cb.Y end
  if ca.Z~=cb.Z then return ca.Z<cb.Z end
  return tostring(a.Size)<tostring(b.Size)
 end)
 return parts
end
local function initialize()
 if state then return state end
 local parts=originalParts()
 if not parts then return nil end
 initial=parts
 state={deleted={},loaded=false}
 for i=1,math.min(BASE_DELETED,#parts) do state.deleted[i]=true end
 local ok,data=pcall(function() return STORE:GetAsync("sharedCreatorLayout") end)
 if ok and type(data)=="table" and type(data.deleted)=="table" then
  for _,id in ipairs(data.deleted) do
   if type(id)=="number" and id>=1 and id<=#parts then state.deleted[id]=true end
  end
 end
 state.loaded=ok
 for i,obj in ipairs(initial) do
  if state.deleted[i] and obj.Parent then obj:Destroy() end
 end
 return state
end
local function remaining()
 local items={}
 for originalId,obj in ipairs(initial or {}) do
  if not state.deleted[originalId] and obj.Parent then
   table.insert(items,{originalId=originalId,instance=obj})
  end
 end
 return items
end
local function save()
 if not state or not state.loaded then return false,"DataStore indisponivel; exclusao nao salva." end
 local deleted={}
 for id,yes in pairs(state.deleted) do if yes then table.insert(deleted,id) end end
 table.sort(deleted)
 local ok,err=pcall(function()
  STORE:SetAsync("sharedCreatorLayout",{version=4,asset=100153971169388,deleted=deleted})
 end)
 return ok,err
end
local function near(p,obj)
 local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 return root and (root.Position-obj.Position).Magnitude<=60
end
local function export()
 local entries={}
 for i,entry in ipairs(remaining()) do
  local obj=entry.instance
  local x,y,z=obj.CFrame:ToOrientation()
  entries[i]={id=i,originalId=entry.originalId,name=obj.Name,kind=obj.ClassName,
   pos={obj.Position.X,obj.Position.Y,obj.Position.Z},
   rot={math.deg(x),math.deg(y),math.deg(z)},
   size={obj.Size.X,obj.Size.Y,obj.Size.Z}}
 end
 local deleted={}
 for id,yes in pairs(state.deleted) do if yes then table.insert(deleted,id) end end
 table.sort(deleted)
 return {version=4,asset=100153971169388,deletedOriginalIds=deleted,items=entries}
end
remote.OnServerInvoke=function(p,action,id)
 if not permitted(p) then return {error="Editor reservado ao criador."} end
 if action=="ping" then return {ok=true} end
 if not initialize() then return {error="Barraca ainda nao carregada."} end
 local items=remaining()
 if action=="catalog" then
  local entries={}
  for i,entry in ipairs(items) do
   entries[i]={id=i,name=entry.instance.Name,instance=entry.instance,hidden=false,kind=entry.instance.ClassName}
  end
  return {items=entries,loaded=state.loaded}
 end
 if action=="delete" or action=="visibility" then
  if not state.loaded then return {error="Falha ao carregar salvamento; exclusao bloqueada."} end
  if type(id)~="number" or id%1~=0 or not items[id] then return {error="Peca invalida."} end
  local entry=items[id]
  if not near(p,entry.instance) then return {error="Aproxime-se da barraca."} end
  -- Save first; only destroy after successful persistence.
  state.deleted[entry.originalId]=true
  local ok,err=save()
  if not ok then
   state.deleted[entry.originalId]=nil
   return {error="Nao foi possivel salvar: "..tostring(err)}
  end
  entry.instance:Destroy()
  return {deleted=true,saved=true,count=#remaining()}
 end
 if action=="export" then
  return {json=HttpService:JSONEncode(export()),count=#items}
 end
 if action=="copy" then
  return {error="Copiar sera implementado na segunda etapa."}
 end
 return {error="Acao desconhecida."}
end
-- Ensure the initial 50 parts are actually destroyed even before opening the editor.
task.spawn(function()
 local model=workspace:WaitForChild(ASSET,60)
 if model then initialize() end
end)
