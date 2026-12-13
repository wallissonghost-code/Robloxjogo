-- Permanent (per server session) stall part deletion with compact numbering.
-- Removed parts are destroyed, not made transparent. Stable original IDs persist in DataStore.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local DSS=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local remote=RS:FindFirstChild("LobbyWoodEdit") or Instance.new("RemoteFunction")
remote.Name="LobbyWoodEdit";remote.Parent=RS
local ASSET="LobbyAssetPreview_100153971169388"
local STORE=DSS:GetDataStore("LobbyStallFinal33PartsV5")
local BASE_DELETED=0
local initial=nil
local copies={}
local nextCopyId=0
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
 if ok and type(data)=="table" and type(data.copies)=="table" then
  for _,record in ipairs(data.copies) do
   local source=initial[record.source]
   if source and type(record.cf)=="table" and #record.cf==12 and type(record.id)=="number" then
    local valid=true
    for _,n in ipairs(record.cf) do if type(n)~="number" or n~=n or math.abs(n)>100000 then valid=false end end
    if valid then
     local clone=source:Clone()
     clone.Name=source.Name
     clone.CFrame=source.CFrame*CFrame.new(unpack(record.cf))
     clone.Parent=workspace:FindFirstChild(ASSET)
     copies[record.id]={instance=clone,source=record.source,id=record.id}
     nextCopyId=math.max(nextCopyId,record.id)
    end
   end
  end
 end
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
 for _,entry in pairs(copies) do
  if entry.instance.Parent then table.insert(items,{copyId=entry.id,instance=entry.instance,source=entry.source}) end
 end
 table.sort(items,function(a,b)
  if a.originalId and b.originalId then return a.originalId<b.originalId end
  if a.originalId then return true end
  if b.originalId then return false end
  return a.copyId<b.copyId
 end)
 return items
end
local function save()
 if not state or not state.loaded then return false,"DataStore indisponivel; exclusao nao salva." end
 local deleted={}
 for id,yes in pairs(state.deleted) do if yes then table.insert(deleted,id) end end
 table.sort(deleted)
 local savedCopies={}
 for _,entry in pairs(copies) do
  if entry.instance.Parent then
   local source=initial[entry.source]
   local relative=source.CFrame:ToObjectSpace(entry.instance.CFrame)
   savedCopies[#savedCopies+1]={id=entry.id,source=entry.source,cf={relative:GetComponents()}}
  end
 end
 local ok,err=pcall(function()
  STORE:SetAsync("sharedCreatorLayout",{version=5,asset=100153971169388,deleted=deleted,copies=savedCopies})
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
  entries[i]={id=i,originalId=entry.originalId,copyId=entry.copyId,name=obj.Name,kind=obj.ClassName,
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
  if entry.copyId then copies[entry.copyId]=nil else state.deleted[entry.originalId]=true end
  local ok,err=save()
  if not ok then
   if entry.copyId then copies[entry.copyId]=entry else state.deleted[entry.originalId]=nil end
   return {error="Nao foi possivel salvar: "..tostring(err)}
  end
  entry.instance:Destroy()
  return {deleted=true,saved=true,count=#remaining()}
 end
 if action=="export" then
  return {json=HttpService:JSONEncode(export()),count=#items}
 end
 if action=="copy" then
  if not state.loaded then return {error="Salvamento indisponivel."} end
  if type(id)~="number" or not items[id] then return {error="Selecione uma peca."} end
  local entry=items[id]
  if not near(p,entry.instance) then return {error="Aproxime-se da barraca."} end
  local source=entry.originalId or entry.source
  nextCopyId=nextCopyId+1
  local clone=entry.instance:Clone()
  clone.CFrame=entry.instance.CFrame*CFrame.new(2,0,0)
  clone.Parent=workspace:FindFirstChild(ASSET)
  copies[nextCopyId]={instance=clone,source=source,id=nextCopyId}
  local ok,err=save()
  if not ok then clone:Destroy();copies[nextCopyId]=nil;return {error="Erro ao salvar copia: "..tostring(err)} end
  return {ok=true,id=#remaining(),count=#remaining()}
 end
 if action=="move" then
  if not state.loaded then return {error="Salvamento indisponivel."} end
  if type(id)~="table" or type(id.index)~="number" or not items[id.index] then return {error="Selecione uma peca."} end
  local entry=items[id.index]
  if not near(p,entry.instance) then return {error="Aproxime-se da barraca."} end
  local delta=id.delta
  if type(delta)~="table" or #delta~=3 then return {error="Deslocamento invalido."} end
  for _,v in ipairs(delta) do if type(v)~="number" or math.abs(v)>4 or v~=v then return {error="Passo invalido."} end end
  -- Original pieces are preserved. Move requires a copy.
  if not entry.copyId then return {error="Copie a peca antes de mover."} end
  local old=entry.instance.CFrame
  entry.instance.CFrame=old+CFrame.new(delta[1],delta[2],delta[3]).Position
  local ok,err=save()
  if not ok then entry.instance.CFrame=old;return {error="Erro ao salvar: "..tostring(err)} end
  return {ok=true}
 end
 return {error="Acao desconhecida."}
end
-- Initialize only the remaining 33 baked-in pieces before opening the editor.
task.spawn(function()
 local model=workspace:WaitForChild(ASSET,60)
 if model then initialize() end
end)
