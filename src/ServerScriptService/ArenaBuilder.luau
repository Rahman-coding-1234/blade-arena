--!strict
-- ArenaBuilder.luau
-- Procedurally constructs the Blade Arena sky stadium, jump pads, cover pillars,
-- spawn pads, lighting, and containment barrier. Idempotent on startup.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local ArenaBuilder = {}

local function makeAnchored(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Transparency = transparency or 0
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function ArenaBuilder.SetupLighting()
	Lighting.ClockTime = 18.8
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(58, 70, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(80, 96, 130)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.75
	Lighting.ShadowSoftness = 0.25

	-- Avoid duplicating effects if already added
	if not Lighting:FindFirstChild("BladeArenaAtmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Name = "BladeArenaAtmosphere"
		atmo.Density = 0.28
		atmo.Offset = 0.12
		atmo.Color = Color3.fromRGB(115, 145, 200)
		atmo.Decay = Color3.fromRGB(48, 56, 88)
		atmo.Glare = 0.2
		atmo.Haze = 1.1
		atmo.Parent = Lighting
	end

	if not Lighting:FindFirstChild("BladeArenaBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "BladeArenaBloom"
		bloom.Intensity = 0.55
		bloom.Size = 24
		bloom.Threshold = 1.05
		bloom.Parent = Lighting
	end

	if not Lighting:FindFirstChild("BladeArenaColorCorrection") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "BladeArenaColorCorrection"
		cc.Brightness = 0.03
		cc.Contrast = 0.14
		cc.Saturation = 0.16
		cc.TintColor = Color3.fromRGB(240, 246, 255)
		cc.Parent = Lighting
	end
end

function ArenaBuilder.Build(): { Spawns: { BasePart }, JumpPads: { BasePart }, OrbAnchors: { Vector3 } }
	ArenaBuilder.SetupLighting()

	local arenaCfg = GameConfig.Arena
	local existing = workspace:FindFirstChild(arenaCfg.FolderName)
	if existing then
		existing:Destroy()
	end

	-- Hide the default Baseplate if present so the floating stadium looks clean
	local defaultBaseplate = workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") then
		defaultBaseplate.Transparency = 1
		defaultBaseplate.CanCollide = false
	end

	local folder = Instance.new("Folder")
	folder.Name = arenaCfg.FolderName
	folder.Parent = workspace

	local radius = arenaCfg.Radius
	local floorY = arenaCfg.FloorY

	-- Main circular floor (cylinder rotated upright)
	local mainFloor = Instance.new("Part")
	mainFloor.Name = "MainFloor"
	mainFloor.Shape = Enum.PartType.Cylinder
	mainFloor.Size = Vector3.new(6, radius * 2, radius * 2)
	mainFloor.CFrame = CFrame.new(0, floorY - 3, 0) * CFrame.Angles(0, 0, math.rad(90))
	mainFloor.Color = Color3.fromRGB(24, 29, 42)
	mainFloor.Material = Enum.Material.SmoothPlastic
	mainFloor.Anchored = true
	mainFloor.Parent = folder

	-- Inner combat ring plate
	local innerFloor = Instance.new("Part")
	innerFloor.Name = "InnerRing"
	innerFloor.Shape = Enum.PartType.Cylinder
	innerFloor.Size = Vector3.new(0.25, radius * 1.18, radius * 1.18)
	innerFloor.CFrame = CFrame.new(0, floorY + 0.05, 0) * CFrame.Angles(0, 0, math.rad(90))
	innerFloor.Color = Color3.fromRGB(32, 39, 58)
	innerFloor.Material = Enum.Material.Concrete
	innerFloor.Anchored = true
	innerFloor.CanCollide = false
	innerFloor.Parent = folder

	-- Under-platform floating core
	local underCore = Instance.new("Part")
	underCore.Name = "FloatingCore"
	underCore.Shape = Enum.PartType.Cylinder
	underCore.Size = Vector3.new(10, radius * 1.4, radius * 1.4)
	underCore.CFrame = CFrame.new(0, floorY - 11, 0) * CFrame.Angles(0, 0, math.rad(90))
	underCore.Color = Color3.fromRGB(16, 20, 30)
	underCore.Material = Enum.Material.Metal
	underCore.Anchored = true
	underCore.CanCollide = false
	underCore.Parent = folder

	local underGlow = Instance.new("Part")
	underGlow.Name = "CoreGlow"
	underGlow.Shape = Enum.PartType.Cylinder
	underGlow.Size = Vector3.new(1.5, radius * 1.46, radius * 1.46)
	underGlow.CFrame = CFrame.new(0, floorY - 6.4, 0) * CFrame.Angles(0, 0, math.rad(90))
	underGlow.Color = Color3.fromRGB(0, 210, 255)
	underGlow.Material = Enum.Material.Neon
	underGlow.Anchored = true
	underGlow.CanCollide = false
	underGlow.Parent = folder

	-- Crosshair floor stripes
	for i = 0, 3 do
		local angle = i * math.pi / 4
		makeAnchored(
			folder,
			"FloorStripe_" .. i,
			Vector3.new(1.2, 0.08, radius * 1.88),
			CFrame.new(0, floorY + 0.06, 0) * CFrame.Angles(0, angle, 0),
			if i % 2 == 0 then Color3.fromRGB(0, 212, 255) else Color3.fromRGB(168, 85, 247),
			Enum.Material.Neon,
			0.45
		).CanCollide = false
	end

	-- Raised center duel dais
	local dais = Instance.new("Part")
	dais.Name = "CenterDais"
	dais.Shape = Enum.PartType.Cylinder
	dais.Size = Vector3.new(2.2, 34, 34)
	dais.CFrame = CFrame.new(0, floorY + 1.1, 0) * CFrame.Angles(0, 0, math.rad(90))
	dais.Color = Color3.fromRGB(36, 44, 66)
	dais.Material = Enum.Material.Metal
	dais.Anchored = true
	dais.Parent = folder

	local daisGlow = Instance.new("Part")
	daisGlow.Name = "CenterDaisGlow"
	daisGlow.Shape = Enum.PartType.Cylinder
	daisGlow.Size = Vector3.new(0.4, 35.2, 35.2)
	daisGlow.CFrame = CFrame.new(0, floorY + 1.9, 0) * CFrame.Angles(0, 0, math.rad(90))
	daisGlow.Color = Color3.fromRGB(0, 225, 255)
	daisGlow.Material = Enum.Material.Neon
	daisGlow.Anchored = true
	daisGlow.CanCollide = false
	daisGlow.Parent = folder

	-- 4 gentle ramps onto the center dais (exact point-to-point pitch)
	for i = 0, 3 do
		local angle = i * math.pi / 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local outerEdge = dir * 25.4 + Vector3.new(0, floorY + 0.05, 0)
		local innerEdge = dir * 16.2 + Vector3.new(0, floorY + 1.95, 0)
		local mid = (outerEdge + innerEdge) * 0.5
		local length = (innerEdge - outerEdge).Magnitude + 0.8
		local cf = CFrame.lookAt(mid, innerEdge)
		makeAnchored(
			folder,
			"CenterRamp_" .. i,
			Vector3.new(10.5, 0.75, length),
			cf,
			Color3.fromRGB(48, 58, 82),
			Enum.Material.SmoothPlastic
		)
	end

	-- 4 tactical cover pillars with neon accent strips
	for i = 0, 3 do
		local angle = i * math.pi / 2
		local dist = 42
		local pos = Vector3.new(math.cos(angle) * dist, floorY + 7.5, math.sin(angle) * dist)
		local pillarCF = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
		makeAnchored(
			folder,
			"CoverPillar_" .. i,
			Vector3.new(7.5, 15, 7.5),
			pillarCF,
			Color3.fromRGB(34, 42, 62),
			Enum.Material.Metal
		)
		makeAnchored(
			folder,
			"CoverCap_" .. i,
			Vector3.new(8.2, 0.8, 8.2),
			pillarCF * CFrame.new(0, 7.7, 0),
			Color3.fromRGB(0, 220, 255),
			Enum.Material.Neon
		)
		makeAnchored(
			folder,
			"CoverBase_" .. i,
			Vector3.new(8.2, 0.8, 8.2),
			pillarCF * CFrame.new(0, -7.1, 0),
			Color3.fromRGB(168, 85, 247),
			Enum.Material.Neon
		)
	end

	-- 16 perimeter segments: glowing rim, angled pylons, and invisible high containment wall
	local segments = 16
	local segWidth = (2 * math.pi * radius / segments) + 2.2
	for i = 0, segments - 1 do
		local angle = i * (2 * math.pi / segments)
		local x = math.cos(angle) * (radius - 1)
		local z = math.sin(angle) * (radius - 1)
		local outward = CFrame.lookAt(Vector3.new(x, floorY, z), Vector3.new(0, floorY, 0))

		-- Glowing edge curb
		local trimColor = if i % 2 == 0 then Color3.fromRGB(0, 215, 255) else Color3.fromRGB(236, 72, 153)
		makeAnchored(
			folder,
			"RimCurb_" .. i,
			Vector3.new(segWidth, 2.2, 2.8),
			outward * CFrame.new(0, 1.1, 0),
			Color3.fromRGB(28, 34, 52),
			Enum.Material.Metal
		)
		makeAnchored(
			folder,
			"RimGlow_" .. i,
			Vector3.new(segWidth, 0.45, 3.0),
			outward * CFrame.new(0, 2.35, 0),
			trimColor,
			Enum.Material.Neon
		).CanCollide = false

		-- Invisible arena containment wall (stops unfair void deaths during knockbacks)
		local wall = makeAnchored(
			folder,
			"Barrier_" .. i,
			Vector3.new(segWidth, arenaCfg.WallHeight, 1.5),
			outward * CFrame.new(0, arenaCfg.WallHeight * 0.5, -1),
			Color3.fromRGB(0, 200, 255),
			Enum.Material.ForceField,
			0.93
		)
		wall.CanQuery = false

		-- Tall stadium light pylon every 2nd segment
		if i % 2 == 0 then
			local pylon = makeAnchored(
				folder,
				"Pylon_" .. i,
				Vector3.new(2.8, 34, 2.8),
				outward * CFrame.new(0, 17, -2.5) * CFrame.Angles(math.rad(-10), 0, 0),
				Color3.fromRGB(26, 32, 48),
				Enum.Material.Metal
			)
			pylon.CanCollide = false
			local beacon = makeAnchored(
				folder,
				"PylonLight_" .. i,
				Vector3.new(3.2, 1.4, 3.2),
				outward * CFrame.new(0, 34.2, -5.5),
				trimColor,
				Enum.Material.Neon
			)
			beacon.CanCollide = false
		end
	end

	-- 4 glowing diagonal Jump Pads
	local jumpPads: { BasePart } = {}
	for i = 0, 3 do
		local angle = i * math.pi / 2 + math.pi / 4
		local dist = 54
		local pos = Vector3.new(math.cos(angle) * dist, floorY + 0.45, math.sin(angle) * dist)

		local base = Instance.new("Part")
		base.Name = "JumpPadBase_" .. i
		base.Shape = Enum.PartType.Cylinder
		base.Size = Vector3.new(0.8, 11.5, 11.5)
		base.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		base.Color = Color3.fromRGB(28, 36, 54)
		base.Material = Enum.Material.Metal
		base.Anchored = true
		base.Parent = folder

		local pad = Instance.new("Part")
		pad.Name = "JumpPad_" .. i
		pad.Shape = Enum.PartType.Cylinder
		pad.Size = Vector3.new(0.55, 8.8, 8.8)
		pad.CFrame = CFrame.new(pos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90))
		pad.Color = Color3.fromRGB(0, 255, 200)
		pad.Material = Enum.Material.Neon
		pad.Anchored = true
		pad.CanCollide = false
		pad:SetAttribute("IsJumpPad", true)
		pad.Parent = folder

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(0, 255, 200)
		light.Brightness = 2
		light.Range = 16
		light.Parent = pad

		table.insert(jumpPads, pad)
	end

	-- 8 SpawnLocation pads evenly spaced around the arena ring
	local spawns: { BasePart } = {}
	local spawnFolder = Instance.new("Folder")
	spawnFolder.Name = "Spawns"
	spawnFolder.Parent = folder

	for i = 0, arenaCfg.SpawnCount - 1 do
		local angle = i * (2 * math.pi / arenaCfg.SpawnCount) + (math.pi / arenaCfg.SpawnCount)
		local x = math.cos(angle) * arenaCfg.SpawnRingRadius
		local z = math.sin(angle) * arenaCfg.SpawnRingRadius

		local sp = Instance.new("SpawnLocation")
		sp.Name = "ArenaSpawn_" .. (i + 1)
		sp.Size = Vector3.new(8, 0.5, 8)
		sp.CFrame = CFrame.lookAt(Vector3.new(x, floorY + 0.3, z), Vector3.new(0, floorY + 0.3, 0))
		sp.Anchored = true
		sp.Neutral = true
		sp.AllowTeamChangeOnTouch = false
		sp.Duration = 0 -- We manage spawn protection ourselves
		sp.Color = Color3.fromRGB(45, 58, 86)
		sp.Material = Enum.Material.SmoothPlastic
		sp.Transparency = 0.25
		sp.Parent = spawnFolder

		local decal = sp:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end

		table.insert(spawns, sp)
	end

	-- Decorative distant floating skyline pillars for atmosphere
	local scenery = Instance.new("Folder")
	scenery.Name = "Skyline"
	scenery.Parent = folder
	for i = 1, 14 do
		local angle = i * (2 * math.pi / 14) + 0.2
		local dist = 165 + (i % 3) * 45
		local h = 75 + (i % 4) * 32
		local tower = makeAnchored(
			scenery,
			"SkyTower_" .. i,
			Vector3.new(22 + (i % 3) * 8, h, 22 + (i % 3) * 8),
			CFrame.new(math.cos(angle) * dist, -40 + h * 0.35, math.sin(angle) * dist),
			Color3.fromRGB(20, 26, 40),
			Enum.Material.SmoothPlastic
		)
		tower.CanCollide = false
		tower.CanQuery = false
		local strip = makeAnchored(
			scenery,
			"SkyStrip_" .. i,
			Vector3.new(2.2, h * 0.72, 23 + (i % 3) * 8),
			CFrame.new(math.cos(angle) * dist, -36 + h * 0.35, math.sin(angle) * dist) * CFrame.Angles(0, -angle, 0),
			if i % 2 == 0 then Color3.fromRGB(0, 195, 255) else Color3.fromRGB(168, 85, 247),
			Enum.Material.Neon,
			0.35
		)
		strip.CanCollide = false
		strip.CanQuery = false
	end

	-- Orb spawn anchors (4 mid-ring positions + center dais)
	local orbAnchors: { Vector3 } = {
		Vector3.new(0, floorY + 5.2, 0),
		Vector3.new(32, floorY + 3.4, 32),
		Vector3.new(-32, floorY + 3.4, 32),
		Vector3.new(32, floorY + 3.4, -32),
		Vector3.new(-32, floorY + 3.4, -32),
	}

	return {
		Spawns = spawns,
		JumpPads = jumpPads,
		OrbAnchors = orbAnchors,
	}
end

return ArenaBuilder
