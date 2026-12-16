-- CameraController: câmera aérea (pan, zoom, rotação) e alternância para terceira pessoa.
-- PC: WASD/setas movem, Q/E giram, roda do mouse dá zoom, botão direito gira, botão do meio move.
-- Toque: um dedo arrasta, pinça dá zoom, dois dedos giram.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CameraController = {
	Mode = "aerial",
}

local C = Config.Client.Camera
local HALF = Config.Game.MapSize / 2
local GROUND = Config.Game.GroundTop

local player = Players.LocalPlayer

function CameraController:Init(app)
	self.App = app
	self.Focus = Vector3.new(0, GROUND, -40)
	self.TargetFocus = self.Focus
	self.Yaw = 0
	self.TargetYaw = 0
	self.Pitch = C.Pitch
	self.TargetPitch = C.Pitch
	self.Distance = C.StartDistance
	self.TargetDistance = C.StartDistance
	self._rightDown = false
	self._middleDown = false
	self._pinchStart = nil
	self._rotateStart = nil
	self._panLast = nil
	self._listeners = {}
end

function CameraController:OnModeChanged(callback)
	table.insert(self._listeners, callback)
end

local function getControls()
	local ok, controls = pcall(function()
		local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		return module:GetControls()
	end)
	return ok and controls or nil
end

function CameraController:Start()
	self.Camera = workspace.CurrentCamera
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		self.Camera = workspace.CurrentCamera
		if self.Mode == "aerial" then
			self.Camera.CameraType = Enum.CameraType.Scriptable
		end
	end)
	task.spawn(function()
		self.Controls = getControls()
		if self.Mode == "aerial" and self.Controls then
			self.Controls:Disable()
		end
	end)
	self:SetMode("aerial")
	player.CharacterAdded:Connect(function()
		-- o módulo de controles padrão pode se reativar ao renascer
		task.wait(0.2)
		if self.Mode == "aerial" and self.Controls then
			self.Controls:Disable()
		elseif self.Mode == "third" then
			self:SetMode("third")
		end
	end)

	RunService:BindToRenderStep("CityCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		self:_update(dt)
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			self._rightDown = true
		elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
			self._middleDown = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			self._rightDown = false
		elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
			self._middleDown = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if self.Mode ~= "aerial" then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			self:Zoom(-input.Position.Z)
		elseif input.UserInputType == Enum.UserInputType.MouseMovement then
			if self._rightDown then
				self.TargetYaw -= input.Delta.X * 0.3
				self.TargetPitch = math.clamp(self.TargetPitch + input.Delta.Y * 0.2, C.MinPitch, C.MaxPitch)
			elseif self._middleDown then
				self:PanScreen(input.Delta.X, input.Delta.Y)
			end
		end
	end)

	-- Gestos de toque
	UserInputService.TouchPan:Connect(function(touches, translation, _velocity, state, processed)
		if self.Mode ~= "aerial" or processed or #touches ~= 1 then
			self._panLast = nil
			return
		end
		if state == Enum.UserInputState.Begin or not self._panLast then
			self._panLast = translation
			return
		end
		local delta = translation - self._panLast
		self._panLast = translation
		self:PanScreen(delta.X, delta.Y)
		if state == Enum.UserInputState.End then
			self._panLast = nil
		end
	end)
	UserInputService.TouchPinch:Connect(function(_touches, scale, _velocity, state, processed)
		if self.Mode ~= "aerial" or processed then
			return
		end
		if state == Enum.UserInputState.Begin or not self._pinchStart then
			self._pinchStart = { Scale = scale, Distance = self.TargetDistance }
		end
		if scale > 0 then
			self.TargetDistance = math.clamp(self._pinchStart.Distance / scale * self._pinchStart.Scale, C.MinDistance, C.MaxDistance)
		end
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			self._pinchStart = nil
		end
	end)
	UserInputService.TouchRotate:Connect(function(_touches, rotation, _velocity, state, processed)
		if self.Mode ~= "aerial" or processed then
			return
		end
		if state == Enum.UserInputState.Begin or not self._rotateStart then
			self._rotateStart = { Rotation = rotation, Yaw = self.TargetYaw }
		end
		self.TargetYaw = self._rotateStart.Yaw - (rotation - self._rotateStart.Rotation)
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			self._rotateStart = nil
		end
	end)
end

function CameraController:Zoom(steps)
	local factor = 1 + C.ZoomStep * math.abs(steps)
	if steps > 0 then
		self.TargetDistance = math.min(C.MaxDistance, self.TargetDistance * factor)
	else
		self.TargetDistance = math.max(C.MinDistance, self.TargetDistance / factor)
	end
end

-- Move o foco proporcional ao arraste na tela (o chão acompanha o dedo/mouse).
function CameraController:PanScreen(dx, dy)
	local viewport = self.Camera and self.Camera.ViewportSize or Vector2.new(1000, 1000)
	local worldPerPixel = (self.Distance * 1.6) / math.max(viewport.Y, 1)
	local yaw = math.rad(self.TargetYaw)
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	self:_moveFocus((-right * dx + forward * dy) * worldPerPixel)
end

function CameraController:_moveFocus(delta)
	local f = self.TargetFocus + delta
	self.TargetFocus = Vector3.new(math.clamp(f.X, -HALF, HALF), GROUND, math.clamp(f.Z, -HALF, HALF))
end

function CameraController:FocusOn(position)
	self.TargetFocus = Vector3.new(math.clamp(position.X, -HALF, HALF), GROUND, math.clamp(position.Z, -HALF, HALF))
end

function CameraController:_keyboard(dt)
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local x, z, r = 0, 0, 0
	if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
		z += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
		z -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		x += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		x -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
		r += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.E) then
		r -= 1
	end
	if x ~= 0 or z ~= 0 then
		local yaw = math.rad(self.TargetYaw)
		local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
		local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local speed = C.PanSpeed * self.Distance * dt
		self:_moveFocus((right * x + forward * z).Unit * speed)
	end
	if r ~= 0 then
		self.TargetYaw += r * C.RotateSpeed * dt
	end
end

function CameraController:_update(dt)
	if self.Mode ~= "aerial" or not self.Camera then
		return
	end
	self:_keyboard(dt)
	local k = 1 - math.exp(-C.Smoothing * dt)
	self.Focus = self.Focus:Lerp(self.TargetFocus, k)
	self.Yaw += (self.TargetYaw - self.Yaw) * k
	self.Pitch += (self.TargetPitch - self.Pitch) * k
	self.Distance += (self.TargetDistance - self.Distance) * k

	local rotation = CFrame.Angles(0, math.rad(self.Yaw), 0) * CFrame.Angles(-math.rad(self.Pitch), 0, 0)
	local position = self.Focus + rotation:VectorToWorldSpace(Vector3.new(0, 0, self.Distance))
	self.Camera.CameraType = Enum.CameraType.Scriptable
	self.Camera.CFrame = CFrame.lookAt(position, self.Focus)
end

function CameraController:SetMode(mode)
	self.Mode = mode
	local camera = self.Camera or workspace.CurrentCamera
	if mode == "aerial" then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			self:FocusOn(root.Position)
		end
		camera.CameraType = Enum.CameraType.Scriptable
		if self.Controls then
			self.Controls:Disable()
		end
	else
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		camera.CameraType = Enum.CameraType.Custom
		if humanoid then
			camera.CameraSubject = humanoid
		end
		if self.Controls then
			self.Controls:Enable()
		end
	end
	for _, callback in ipairs(self._listeners) do
		task.spawn(callback, mode)
	end
end

function CameraController:Toggle()
	self:SetMode(self.Mode == "aerial" and "third" or "aerial")
end

-- Converte uma posição de tela (InputObject.Position) no ponto do chão correspondente.
function CameraController:ScreenToGround(screenPos)
	local camera = self.Camera or workspace.CurrentCamera
	local ray = camera:ScreenPointToRay(screenPos.X, screenPos.Y)
	if ray.Direction.Y >= -1e-4 then
		return nil
	end
	local t = (GROUND - ray.Origin.Y) / ray.Direction.Y
	return ray.Origin + ray.Direction * t
end

return CameraController
