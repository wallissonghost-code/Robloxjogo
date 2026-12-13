-- Temporary in-game wooden-part editor for the lobby stall.
-- Copies ONLY the original stall's wooden BaseParts; originals are never modified.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local remote = Instance.new("RemoteFunction")
remote.Name = "LobbyWoodEdit"
remote.Parent = RS
local folder = Instance.new("Folder")
folder.Name = "LobbyWoodCopies"
folder.Parent = workspace
local ASSET = "LobbyAssetPreview_100153971169388"
local MAX_COPIES = 80
local copies = {}
local function permitted(player)
    return player.Name == "Ghostzinhuuu21" or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end
local function isWood(part)
    if not part:IsA("BasePart") then return false end
    if part.Material == Enum.Material.Wood or part.Material == Enum.Material.WoodPlanks then return true end
    -- Some imported stall beams use Plastic with a brown color.
    local c = part.Color
    return c.R > c.B * 1.28 and c.G > c.B * 1.10 and c.R > c.G * 1.08
end
local function isOriginal(part)
    local stall = workspace:FindFirstChild(ASSET)
    return stall and part:IsDescendantOf(stall) and isWood(part)
end
local function describe(part)
    local x,y,z = part.CFrame:ToOrientation()
    return {id = part:GetAttribute("WoodEditId"), name = part.Name,
        x=part.Position.X,y=part.Position.Y,z=part.Position.Z,
        rx=math.deg(x),ry=math.deg(y),rz=math.deg(z)}
end
local function safePart(player, id)
    if type(id) ~= "number" then return nil end
    local part = copies[id]
    if part and part.Parent == folder and part:GetAttribute("WoodEditOwner") == player.UserId then
        return part
    end
end
local hidden = {}
local function originals()
 local stall=workspace:FindFirstChild(ASSET)
 local parts={}
 if stall then
  for _,p in ipairs(stall:GetDescendants()) do
   if isWood(p) then table.insert(parts,p) end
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
local serial = 0
remote.OnServerInvoke = function(player, action, id, data)
    if not permitted(player) then return {error="Editor reservado ao criador."} end
    if action == "ping" then return {ok=true} end
    if action == "list" then
        local entries={}
        for i,p in ipairs(originals()) do entries[i]={part=p,visible=not hidden[p]} end
        return {entries=entries}
    end
    if action == "visibility" then
        local part=id
        if typeof(part)~="Instance" or not isOriginal(part) then return {error="Peca invalida."} end
        hidden[part]=not hidden[part]
        part.Transparency=hidden[part] and 1 or 0
        part.CanCollide=not hidden[part]
        part.CanQuery=not hidden[part]
        return {visible=not hidden[part]}
    end
    if action == "copy" then
        local original = id
        if typeof(original) ~= "Instance" or not isOriginal(original) then
            return {error="Toque em uma madeira original da barraca."}
        end
        if #folder:GetChildren() >= MAX_COPIES then return {error="Limite de copias atingido."} end
        local clone = original:Clone()
        for _, d in ipairs(clone:GetDescendants()) do
            if d:IsA("LuaSourceContainer") then d:Destroy() end
        end
        clone.Anchored = true
        clone.CanCollide = false
        clone.CFrame = original.CFrame + Vector3.new(0, 0, 3)
        serial += 1
        clone.Name = "MadeiraCopia_" .. serial
        clone:SetAttribute("WoodEditId", serial)
        clone:SetAttribute("WoodEditOwner", player.UserId)
        clone.Parent = folder
        copies[serial] = clone
        return {part=describe(clone)}
    end
    local part = safePart(player, id)
    if not part then return {error="Selecione uma madeira copiada."} end
    if action == "delete" then
        part:Destroy()
        copies[id] = nil
        return {deleted=true}
    elseif action == "get" then
        return {part=describe(part)}
    elseif action == "place" then
        if typeof(data)~="Vector3" then return {error="Local invalido."} end
        if math.abs(data.X)>250 or math.abs(data.Y)>150 or math.abs(data.Z)>250 then return {error="Fora da area."} end
        local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if not root or (root.Position-data).Magnitude>110 then return {error="Local muito distante."} end
        part.CFrame=part.CFrame + (data-part.Position)
        return {part=describe(part)}
    elseif action == "move" then
        if typeof(data) ~= "Vector3" or data.Magnitude > 5 or data.Magnitude < 0.001 then
            return {error="Movimento invalido."}
        end
        local nextPos = part.Position + data
        if math.abs(nextPos.X)>250 or math.abs(nextPos.Y)>150 or math.abs(nextPos.Z)>250 then
            return {error="Fora da area de edicao."}
        end
        part.CFrame = part.CFrame + data
        return {part=describe(part)}
    elseif action == "rotate" then
        if type(data) ~= "number" or math.abs(data)>90 then return {error="Rotacao invalida."} end
        part.CFrame = part.CFrame * CFrame.Angles(0, math.rad(data), 0)
        return {part=describe(part)}
    end
    return {error="Acao desconhecida."}
end
Players.PlayerRemoving:Connect(function(player)
    -- Temporary edits reset with the server. No DataStore writes.
    for id,part in pairs(copies) do
        if part:GetAttribute("WoodEditOwner")==player.UserId then part:Destroy(); copies[id]=nil end
    end
end)
