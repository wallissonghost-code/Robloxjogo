-- Ajustes de câmera, interface e renderização no cliente.

local Client = {
	Camera = {
		StartDistance = 160,
		MinDistance = 40,
		MaxDistance = 700,
		Pitch = 55, -- graus abaixo do horizonte
		MinPitch = 30,
		MaxPitch = 80,
		PanSpeed = 1.1, -- multiplicado pela distância (studs/s)
		RotateSpeed = 90, -- graus/s no teclado
		ZoomStep = 0.12,
		Smoothing = 12,
	},
	Ui = {
		BaseShortSide = 560, -- lado menor de referência para a escala da interface
		MinScale = 0.85,
		MaxScale = 1.35,
		LogVisibleLines = 6,
	},
	Crowd = {
		ResidentsPerVisual = 20, -- 1 boneco visual a cada N moradores simulados
		MaxVisualDesktop = 40,
		MaxVisualMobile = 18,
		UpdateHz = 12,
		WalkSpeed = 6, -- studs/s
	},
	GridOverlayRadius = 12, -- células ao redor do cursor
}

return Client
