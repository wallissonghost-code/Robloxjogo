-- Stall editor phase 1: altar-style Select prompt, grouped pieces and export.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("LobbyWoodEdit")
local gui=Instance.new("ScreenGui")
gui.Name="StallSelection";gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")
local function make(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in pairs(props) do o[k]=v end
 o.Parent=parent
 return o
end
local function button(parent,text,pos,size)
 local b=make("TextButton",parent,{Text=text,Position=pos,Size=size,
  BackgroundColor3=Color3.fromRGB(30,53,75),BackgroundTransparency=.25,
  TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=12})
 make("UICorner",b,{CornerRadius=UDim.new(0,7)})
 return b
end
local function invoke(action,id)
 local ok,r=pcall(function() return remote:InvokeServer(action,id) end)
 if not ok then return {error="Falha na comunicacao."} end
 return r or {error="Sem resposta."}
end
local frame=make("Frame",gui,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,106),
 Size=UDim2.new(.76,0,0,156),BackgroundColor3=Color3.fromRGB(17,30,44),
 BackgroundTransparency=.18,Visible=false})
make("UISizeConstraint",frame,{MaxSize=Vector2.new(570,156)})
make("UICorner",frame,{CornerRadius=UDim.new(0,10)})
local title=make("TextLabel",frame,{Position=UDim2.fromOffset(8,3),
 Size=UDim2.new(1,-80,0,19),BackgroundTransparency=1,
 Text="BARRACA | Selecione uma parte",TextXAlignment=Enum.TextXAlignment.Left,
 TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=12})
local close=button(frame,"X",UDim2.new(1,-32,0,2),UDim2.fromOffset(29,23))
local scroll=make("ScrollingFrame",frame,{Position=UDim2.fromOffset(5,25),
 Size=UDim2.new(1,-10,0,32),BackgroundTransparency=1,
 ScrollBarThickness=3,ScrollingDirection=Enum.ScrollingDirection.X,CanvasSize=UDim2.fromOffset(0,0)})
make("UIListLayout",scroll,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,4),
 SortOrder=Enum.SortOrder.LayoutOrder})
local remove=button(frame,"DELETAR",UDim2.new(0,5,0,64),UDim2.new(.29,-6,0,32))
local copy=button(frame,"COPIAR",UDim2.new(.29,4,0,64),UDim2.new(.39,-6,0,32))
local export=button(frame,"EXPORTAR",UDim2.new(.68,3,0,64),UDim2.new(.32,-8,0,32))
copy.BackgroundTransparency=.25
local step=1
local stepButton=button(frame,"PASSO: 1",UDim2.new(0,5,0,105),UDim2.new(.2,-6,0,32))
local moveButtons={}
local directions={{"X-",{-1,0,0}},{"X+",{1,0,0}},{"Y-",{0,-1,0}},{"Y+",{0,1,0}},{"Z-",{0,0,-1}},{"Z+",{0,0,1}}}
for i,dir in ipairs(directions) do
 moveButtons[i]=button(frame,dir[1],UDim2.new(.2+(i-1)*.133,0,0,105),UDim2.new(.13,-2,0,32))
end
local exportFrame=make("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
 Size=UDim2.new(.85,0,0,145),BackgroundColor3=Color3.fromRGB(15,29,43),Visible=false})
make("UISizeConstraint",exportFrame,{MaxSize=Vector2.new(590,145)})
make("UICorner",exportFrame,{CornerRadius=UDim.new(0,8)})
make("TextLabel",exportFrame,{Position=UDim2.fromOffset(8,2),Size=UDim2.new(1,-16,0,22),
 BackgroundTransparency=1,Text="EXPORTACAO | Selecione tudo e copie",TextColor3=Color3.new(1,1,1),
 Font=Enum.Font.GothamBold,TextSize=12})
local output=make("TextBox",exportFrame,{Position=UDim2.fromOffset(7,26),
 Size=UDim2.new(1,-14,0,77),MultiLine=true,TextWrapped=false,
 ClearTextOnFocus=false,TextEditable=true,Text="",Font=Enum.Font.Code,
 TextSize=11,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(30,47,64)})
local exportClose=button(exportFrame,"FECHAR",UDim2.new(.5,-48,1,-35),UDim2.fromOffset(96,28))
local highlight=make("Highlight",workspace.CurrentCamera,{Enabled=false,FillColor=Color3.fromRGB(24,180,245),
 FillTransparency=.73,OutlineColor=Color3.fromRGB(255,255,255),
 OutlineTransparency=0,DepthMode=Enum.HighlightDepthMode.AlwaysOnTop})
local selected=nil
local entries={}
local buttons={}
local function refresh()
 local result=invoke("catalog")
 if not result.items then title.Text=result.error or "Erro no catalogo";return end
 entries=result.items
 for _,b in ipairs(buttons) do b:Destroy() end
 table.clear(buttons)
 for i,item in ipairs(entries) do
  local b=button(scroll,tostring(i),UDim2.fromOffset(0,0),UDim2.fromOffset(45,28))
  b.LayoutOrder=i
  b.BackgroundColor3=Color3.fromRGB(35,74,106)
  b.Activated:Connect(function()
   selected=i
   highlight.Adornee=item.instance
   highlight.Enabled=true
   title.Text="PARTE "..i.." | "..item.name
   remove.Text="DELETAR"
   for j,other in ipairs(buttons) do other.BackgroundTransparency=j==i and 0 or .45 end
  end)
  table.insert(buttons,b)
 end
 scroll.CanvasSize=UDim2.fromOffset(#entries*49,0)
 if selected and entries[selected] then
  local item=entries[selected]
  highlight.Adornee=item.instance;highlight.Enabled=not item.hidden
  remove.Text="DELETAR"
 else
  highlight.Enabled=false
 end
end
local function open()
 frame.Visible=true
 selected=nil;highlight.Enabled=false
 title.Text="BARRACA | Selecione uma parte"
 refresh()
end
local function closeEditor()
 frame.Visible=false;exportFrame.Visible=false;highlight.Enabled=false;selected=nil
end
close.Activated:Connect(closeEditor)
remove.Activated:Connect(function()
 if not selected then title.Text="Selecione uma parte primeiro";return end
 local r=invoke("delete",selected)
 if r.error then title.Text=r.error;return end
 selected=nil
 highlight.Enabled=false
 refresh()
 title.Text="Peca deletada | "..tostring(r.count).." restantes | Numeracao atualizada"
end)
copy.Activated:Connect(function()
 if not selected then title.Text="Selecione uma parte para copiar";return end
 local r=invoke("copy",selected)
 if r.error then title.Text=r.error;return end
 selected=r.id
 refresh()
 title.Text="COPIA CRIADA | Parte "..tostring(selected).." | Use X Y Z para mover"
end)
stepButton.Activated:Connect(function()
 if step==1 then step=.25 elseif step==.25 then step=2 else step=1 end
 stepButton.Text="PASSO: "..tostring(step)
end)
for i,dir in ipairs(directions) do
 moveButtons[i].Activated:Connect(function()
  if not selected then title.Text="Selecione uma copia para mover";return end
  local d=dir[2]
  local r=invoke("move",{index=selected,delta={d[1]*step,d[2]*step,d[3]*step}})
  if r.error then title.Text=r.error;return end
  title.Text="PARTE "..tostring(selected).." | Posicao salva"
 end)
end
export.Activated:Connect(function()
 local r=invoke("export")
 if not r.json then title.Text=r.error or "Erro ao exportar";return end
 output.Text=r.json
 exportFrame.Visible=true
end)
exportClose.Activated:Connect(function() exportFrame.Visible=false end)
task.spawn(function()
 local r=invoke("ping")
 if not r.ok then gui:Destroy();return end
 local stall=workspace:WaitForChild("LobbyAssetPreview_100153971169388",45)
 if not stall then return end
 local anchor=stall:FindFirstChildWhichIsA("BasePart",true)
 if not anchor then return end
 local prompt=make("ProximityPrompt",anchor,{
  Name="SelecionarBarraca",ActionText="Selecionar barraca",ObjectText="Barraca",
  MaxActivationDistance=15,HoldDuration=0,RequiresLineOfSight=false,
  KeyboardKeyCode=Enum.KeyCode.E,Style=Enum.ProximityPromptStyle.Default})
 prompt.Triggered:Connect(open)
end)
