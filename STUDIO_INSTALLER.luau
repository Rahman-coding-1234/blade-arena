-- Blade Arena One-Paste Studio Installer
-- Paste this entire file into Roblox Studio -> View -> Command Bar and press Enter.
local RS = game:GetService('ReplicatedStorage')
local SSS = game:GetService('ServerScriptService')
local SPS = game:GetService('StarterPlayer'):WaitForChild('StarterPlayerScripts')
local Players = game:GetService('Players')
Players.RespawnTime = 3

local function getOrCreateFolder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new('Folder')
		f.Name = name
		f.Parent = parent
	end
	return f
end

local function setScript(parent, className, name, source)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local s = Instance.new(className)
	s.Name = name
	s.Source = source
	s.Parent = parent
	return s
end

local sharedFolder = getOrCreateFolder(RS, 'Shared')
local remotesFolder = getOrCreateFolder(RS, 'BladeArenaRemotes')
for _, evName in ipairs({'CombatAction', 'CombatFX', 'HudState'}) do
	if not remotesFolder:FindFirstChild(evName) then
		local ev = Instance.new('RemoteEvent')
		ev.Name = evName
		ev.Parent = remotesFolder
	end
end

setScript(sharedFolder, 'ModuleScript', 'GameConfig', [[
--!strict
-- GameConfig.luau
-- Central tuning table for Blade Arena (shared by Server and Client).

local GameConfig = {}

GameConfig.GAME_TITLE = "BLADE ARENA"

-- Arena dimensions
GameConfig.Arena = {
	FolderName = "BladeArena",
	Radius = 92, -- Playable circular/octagonal arena radius (studs)
	FloorY = 0,
	WallHeight = 34,
	SpawnCount = 8,
	SpawnRingRadius = 64,
	JumpPadBoostY = 82,
	JumpPadCooldown = 0.85,
	HealthOrbCount = 4,
	HealthOrbHeal = 32,
	HealthOrbRespawn = 14,
	KillPlaneY = -30,
}

-- Fighter classes (selectable in-game)
export type FighterClass = {
	Id: string,
	Name: string,
	Tagline: string,
	MaxHealth: number,
	WalkSpeed: number,
	JumpPower: number,
	MaxStamina: number,
	StaminaRegen: number,
	DamageMultiplier: number,
	DashCooldown: number,
	DashSpeed: number,
	BlockDamageReduction: number, -- 0.75 = blocks 75% of light damage
	BladeColor: Color3,
	AccentColor: Color3,
	BladeLength: number,
}

GameConfig.DefaultClass = "Striker"

GameConfig.Classes = {
	Striker = {
		Id = "Striker",
		Name = "STRIKER",
		Tagline = "Balanced • Reliable Combo",
		MaxHealth = 100,
		WalkSpeed = 19,
		JumpPower = 52,
		MaxStamina = 100,
		StaminaRegen = 22,
		DamageMultiplier = 1.0,
		DashCooldown = 1.15,
		DashSpeed = 78,
		BlockDamageReduction = 0.75,
		BladeColor = Color3.fromRGB(0, 225, 255),
		AccentColor = Color3.fromRGB(56, 189, 248),
		BladeLength = 4.6,
	} :: FighterClass,

	Assassin = {
		Id = "Assassin",
		Name = "ASSASSIN",
		Tagline = "Fast • Lethal Dash",
		MaxHealth = 82,
		WalkSpeed = 23,
		JumpPower = 58,
		MaxStamina = 115,
		StaminaRegen = 28,
		DamageMultiplier = 1.12,
		DashCooldown = 0.78,
		DashSpeed = 96,
		BlockDamageReduction = 0.62,
		BladeColor = Color3.fromRGB(192, 96, 255),
		AccentColor = Color3.fromRGB(216, 130, 255),
		BladeLength = 4.1,
	} :: FighterClass,

	Titan = {
		Id = "Titan",
		Name = "TITAN",
		Tagline = "Heavy • Guard Breaker",
		MaxHealth = 140,
		WalkSpeed = 16.5,
		JumpPower = 48,
		MaxStamina = 100,
		StaminaRegen = 19,
		DamageMultiplier = 1.08,
		DashCooldown = 1.45,
		DashSpeed = 66,
		BlockDamageReduction = 0.85,
		BladeColor = Color3.fromRGB(255, 168, 36),
		AccentColor = Color3.fromRGB(251, 191, 36),
		BladeLength = 5.5,
	} :: FighterClass,
}

GameConfig.ClassOrder = { "Striker", "Assassin", "Titan" }

-- Combat moves (server-authoritative values)
GameConfig.Combat = {
	LightCombo = {
		{
			Name = "Slash 1",
			Damage = 14,
			Cooldown = 0.34,
			Range = 10.5,
			Width = 7.5,
			Knockback = 24,
			Lift = 8,
			StaminaCost = 0,
			Hitstun = 0.24,
		},
		{
			Name = "Slash 2",
			Damage = 17,
			Cooldown = 0.36,
			Range = 11.0,
			Width = 8.0,
			Knockback = 30,
			Lift = 11,
			StaminaCost = 0,
			Hitstun = 0.28,
		},
		{
			Name = "Finisher",
			Damage = 25,
			Cooldown = 0.56,
			Range = 12.2,
			Width = 9.2,
			Knockback = 58,
			Lift = 28,
			StaminaCost = 8,
			Hitstun = 0.45,
		},
	},
	ComboResetTime = 1.15,

	Heavy = {
		Damage = 32,
		Cooldown = 2.6,
		Windup = 0.24,
		Range = 13.0,
		Width = 10.5,
		Knockback = 72,
		Lift = 30,
		StaminaCost = 28,
		GuardBreakStun = 1.35,
		Hitstun = 0.52,
		BreaksBlock = true,
	},

	Dash = {
		StaminaCost = 24,
		Duration = 0.22,
		IFrames = 0.28,
	},

	Block = {
		WalkSpeedFactor = 0.52,
		StaminaDrainPerSec = 10,
		HitStaminaCost = 14,
		MinStaminaToStart = 10,
	},

	RespawnDelay = 3.0,
	SpawnProtection = 2.4,
	PassiveHealDelay = 6.5, -- seconds out of combat before gentle regen
	PassiveHealPerSec = 5,
}

-- Auto-fill AI sparring bots so solo Studio play is immediately exciting.
-- Bots despawn automatically when enough real players join.
GameConfig.Bots = {
	Enabled = true,
	MinTotalFighters = 3, -- Fill with bots until real players + bots >= 3
	AttackRange = 9.2,
	AggroRange = 95,
	ThinkInterval = 0.14,
	Names = { "Valkyrie Bot", "Kuro Bot", "Aegis Bot", "Nova Bot" },
}

-- Kill streak announcements
GameConfig.Streaks = {
	[2] = "DOUBLE KO",
	[3] = "KILLING SPREE",
	[5] = "RAMPAGE",
	[7] = "UNSTOPPABLE",
	[10] = "GODLIKE",
}

return GameConfig
]])

setScript(sharedFolder, 'ModuleScript', 'WeaponBuilder', [[
--!strict
-- WeaponBuilder.luau
-- Builds and attaches a glowing Energy Blade directly to R15 or R6 characters
-- without requiring external mesh or animation asset IDs.

local WeaponBuilder = {}

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.Anchored = false
	return part
end

local function weldTo(base: BasePart, part: BasePart, offset: CFrame): Weld
	local weld = Instance.new("Weld")
	weld.Name = part.Name .. "_Weld"
	weld.Part0 = base
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	return weld
end

local function getRightHand(character: Model): (BasePart?, boolean)
	local r15Hand = character:FindFirstChild("RightHand")
	if r15Hand and r15Hand:IsA("BasePart") then
		return r15Hand, true
	end
	local r6Arm = character:FindFirstChild("Right Arm")
	if r6Arm and r6Arm:IsA("BasePart") then
		return r6Arm, false
	end
	return nil, false
end

function WeaponBuilder.AttachBlade(character: Model, bladeColor: Color3, bladeLength: number): Model?
	local existing = character:FindFirstChild("EnergyBlade")
	if existing then
		existing:Destroy()
	end

	local hand, isR15 = getRightHand(character)
	if not hand then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = "EnergyBlade"

	local darkMetal = Color3.fromRGB(28, 34, 46)
	local gunmetal = Color3.fromRGB(64, 76, 98)

	local handle = makePart("Handle", Vector3.new(0.24, 1.35, 0.24), darkMetal, Enum.Material.Metal)
	handle.Parent = model

	local guard = makePart("Guard", Vector3.new(0.32, 0.22, 1.05), gunmetal, Enum.Material.Metal)
	guard.Parent = model

	local guardGlow = makePart("GuardGlow", Vector3.new(0.36, 0.1, 0.85), bladeColor, Enum.Material.Neon)
	guardGlow.Parent = model

	local pommel = makePart("Pommel", Vector3.new(0.3, 0.24, 0.3), bladeColor, Enum.Material.Neon)
	pommel.Parent = model

	local core = makePart("BladeCore", Vector3.new(0.11, bladeLength, 0.36), Color3.fromRGB(240, 250, 255), Enum.Material.Neon)
	core.Parent = model

	local edge = makePart("BladeEdge", Vector3.new(0.06, bladeLength + 0.16, 0.52), bladeColor, Enum.Material.Neon)
	edge.Transparency = 0.32
	edge.Parent = model

	local tip = makePart("BladeTip", Vector3.new(0.1, 0.6, 0.32), bladeColor, Enum.Material.Neon)
	tip.Transparency = 0.2
	tip.Parent = model

	-- Trail along blade for juicy swings
	local att0 = Instance.new("Attachment")
	att0.Name = "TrailBase"
	att0.Position = Vector3.new(0, -bladeLength * 0.45, 0)
	att0.Parent = core

	local att1 = Instance.new("Attachment")
	att1.Name = "TrailTip"
	att1.Position = Vector3.new(0, bladeLength * 0.52, 0)
	att1.Parent = core

	local trail = Instance.new("Trail")
	trail.Name = "SlashTrail"
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.35, bladeColor),
		ColorSequenceKeypoint.new(1, bladeColor),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	trail.Lifetime = 0.19
	trail.LightEmission = 1
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = core

	local light = Instance.new("PointLight")
	light.Color = bladeColor
	light.Brightness = 1.4
	light.Range = 9
	light.Parent = core

	-- Assemble blade parts relative to handle
	weldTo(handle, pommel, CFrame.new(0, -0.74, 0))
	weldTo(handle, guard, CFrame.new(0, 0.68, 0))
	weldTo(handle, guardGlow, CFrame.new(0, 0.72, 0))
	weldTo(handle, core, CFrame.new(0, 0.78 + bladeLength * 0.5, 0))
	weldTo(handle, edge, CFrame.new(0, 0.8 + bladeLength * 0.5, 0))
	weldTo(handle, tip, CFrame.new(0, 0.8 + bladeLength + 0.15, 0) * CFrame.Angles(0, 0, math.rad(0)))

	-- Attach handle to character right hand
	local gripOffset = if isR15
		then CFrame.new(0, -0.18, -0.3) * CFrame.Angles(math.rad(-82), 0, 0)
		else CFrame.new(0, -0.95, -0.32) * CFrame.Angles(math.rad(-82), 0, 0)

	local grip = weldTo(hand, handle, gripOffset)
	grip.Name = "BladeGrip"

	model.PrimaryPart = handle
	model.Parent = character
	return model
end

function WeaponBuilder.SetTrailEnabled(character: Model, enabled: boolean)
	local blade = character:FindFirstChild("EnergyBlade")
	if not blade then
		return
	end
	local core = blade:FindFirstChild("BladeCore")
	if not core then
		return
	end
	local trail = core:FindFirstChild("SlashTrail")
	if trail and trail:IsA("Trail") then
		trail.Enabled = enabled
	end
end

return WeaponBuilder
]])

setScript(SSS, 'ModuleScript', 'ArenaBuilder', [[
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
]])

setScript(SSS, 'Script', 'CombatServer', [[
--!strict
-- CombatServer.luau
-- Server-authoritative PvP combat loop, class system, jump pads, health orbs,
-- leaderstats, kill streaks, and auto-fill AI sparring bots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WeaponBuilder = require(Shared:WaitForChild("WeaponBuilder"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

-- Ensure RemoteEvents folder exists
local remotesFolder = ReplicatedStorage:FindFirstChild("BladeArenaRemotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "BladeArenaRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(name: string): RemoteEvent
	local ev = remotesFolder:FindFirstChild(name)
	if ev and ev:IsA("RemoteEvent") then
		return ev
	end
	local created = Instance.new("RemoteEvent")
	created.Name = name
	created.Parent = remotesFolder
	return created
end

local combatActionEvent = ensureRemote("CombatAction")
local combatFxEvent = ensureRemote("CombatFX")
local hudStateEvent = ensureRemote("HudState")

-- Build the Arena
local arenaData = ArenaBuilder.Build()

-- Fighter state table keyed by Character Model
type FighterState = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?, -- nil for AI bots
	DisplayName: string,
	IsBot: boolean,
	ClassId: string,
	Stamina: number,
	MaxStamina: number,
	ComboIndex: number,
	LastLightTime: number,
	AttackBusyUntil: number,
	LastHeavyTime: number,
	LastDashTime: number,
	IFramesUntil: number,
	StunnedUntil: number,
	IsBlocking: boolean,
	BlockStartedAt: number,
	LastCombatTime: number,
	LastDamageTime: number,
	LastAttacker: Model?,
	LastAttackerTime: number,
	Streak: number,
	ShieldPart: BasePart?,
	CrownPart: BasePart?,
}

local fighters: { [Model]: FighterState } = {}
local playerClasses: { [Player]: string } = {}
local playerBestStreak: { [Player]: number } = {}
local jumpPadCooldowns: { [Model]: number } = {}
local botCounter = 0

local function getClass(classId: string)
	return GameConfig.Classes[classId] or GameConfig.Classes[GameConfig.DefaultClass]
end

local function getRandomSpawnCFrame(): CFrame
	local spawns = arenaData.Spawns
	if #spawns == 0 then
		return CFrame.new(0, 6, 0)
	end
	local chosen = spawns[math.random(1, #spawns)]
	return chosen.CFrame + Vector3.new(0, 4.2, 0)
end

local function setModeBroadcast()
	local realCount = #Players:GetPlayers()
	local mode = if realCount >= 2 then "LIVE PVP" else "SPARRING ARENA"
	for _, player in ipairs(Players:GetPlayers()) do
		hudStateEvent:FireClient(player, {
			Type = "Mode",
			Mode = mode,
			PlayerCount = realCount,
		})
	end
end

local function pushHudState(state: FighterState)
	if not state.Player then
		return
	end
	local now = os.clock()
	local cls = getClass(state.ClassId)
	local heavyCd = math.max(0, (state.LastHeavyTime + GameConfig.Combat.Heavy.Cooldown) - now)
	local dashCd = math.max(0, (state.LastDashTime + cls.DashCooldown) - now)

	hudStateEvent:FireClient(state.Player, {
		Type = "Stats",
		Health = state.Humanoid.Health,
		MaxHealth = state.Humanoid.MaxHealth,
		Stamina = state.Stamina,
		MaxStamina = state.MaxStamina,
		ClassId = state.ClassId,
		Combo = state.ComboIndex,
		HeavyRemaining = heavyCd,
		HeavyDuration = GameConfig.Combat.Heavy.Cooldown,
		DashRemaining = dashCd,
		DashDuration = cls.DashCooldown,
		IsBlocking = state.IsBlocking,
		IsStunned = now < state.StunnedUntil,
		Streak = state.Streak,
	})
end

local function updateShieldVisual(state: FighterState, visible: boolean)
	if visible then
		if not state.ShieldPart or not state.ShieldPart.Parent then
			local cls = getClass(state.ClassId)
			local shield = Instance.new("Part")
			shield.Name = "EnergyShield"
			shield.Shape = Enum.PartType.Ball
			shield.Size = Vector3.new(7.4, 7.4, 7.4)
			shield.Material = Enum.Material.ForceField
			shield.Color = cls.AccentColor
			shield.Transparency = 0.25
			shield.CanCollide = false
			shield.CanTouch = false
			shield.CanQuery = false
			shield.Massless = true
			shield.CastShadow = false
			shield.CFrame = state.Root.CFrame

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = state.Root
			weld.Part1 = shield
			weld.Parent = shield

			shield.Parent = state.Character
			state.ShieldPart = shield
		end
	else
		if state.ShieldPart then
			state.ShieldPart:Destroy()
			state.ShieldPart = nil
		end
	end
end

local function updateStreakCrown(state: FighterState)
	local shouldHaveCrown = state.Streak >= 3
	if shouldHaveCrown and (not state.CrownPart or not state.CrownPart.Parent) then
		local head = state.Character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local crown = Instance.new("Part")
			crown.Name = "StreakCrown"
			crown.Size = Vector3.new(1.5, 0.35, 1.5)
			crown.Color = Color3.fromRGB(255, 208, 46)
			crown.Material = Enum.Material.Neon
			crown.CanCollide = false
			crown.CanQuery = false
			crown.Massless = true
			crown.CFrame = head.CFrame * CFrame.new(0, 1.25, 0)

			local weld = Instance.new("Weld")
			weld.Part0 = head
			weld.Part1 = crown
			weld.C0 = CFrame.new(0, 1.25, 0)
			weld.Parent = crown

			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 208, 46)
			light.Brightness = 2
			light.Range = 12
			light.Parent = crown

			crown.Parent = state.Character
			state.CrownPart = crown
		end
	elseif not shouldHaveCrown and state.CrownPart then
		state.CrownPart:Destroy()
		state.CrownPart = nil
	end
end

local function updateMoveSpeed(state: FighterState)
	local now = os.clock()
	local cls = getClass(state.ClassId)
	if now < state.StunnedUntil then
		state.Humanoid.WalkSpeed = 4
		state.Humanoid.JumpPower = 10
	elseif state.IsBlocking then
		state.Humanoid.WalkSpeed = cls.WalkSpeed * GameConfig.Combat.Block.WalkSpeedFactor
		state.Humanoid.JumpPower = cls.JumpPower * 0.65
	else
		state.Humanoid.WalkSpeed = cls.WalkSpeed
		state.Humanoid.JumpPower = cls.JumpPower
	end
end

local function setBlocking(state: FighterState, active: boolean)
	local now = os.clock()
	if active then
		if state.IsBlocking or now < state.StunnedUntil or now < state.AttackBusyUntil then
			return
		end
		if state.Stamina < GameConfig.Combat.Block.MinStaminaToStart then
			return
		end
		state.IsBlocking = true
		state.BlockStartedAt = now
		updateShieldVisual(state, true)
		updateMoveSpeed(state)
		combatFxEvent:FireAllClients({
			Type = "BlockState",
			Character = state.Character,
			Active = true,
		})
	else
		if not state.IsBlocking then
			return
		end
		state.IsBlocking = false
		updateShieldVisual(state, false)
		updateMoveSpeed(state)
		combatFxEvent:FireAllClients({
			Type = "BlockState",
			Character = state.Character,
			Active = false,
		})
	end
end

local function applyImpulse(root: BasePart, velocity: Vector3)
	-- Preserve slight vertical momentum if already launched upward
	local cur = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, math.max(velocity.Y, cur.Y * 0.35), velocity.Z)
end

local function registerElimination(victim: FighterState)
	local now = os.clock()
	local killerState: FighterState? = nil
	if victim.LastAttacker and (now - victim.LastAttackerTime) <= 8.0 then
		killerState = fighters[victim.LastAttacker]
	end

	-- Update victim stats
	victim.Streak = 0
	updateStreakCrown(victim)
	if victim.Player then
		local ls = victim.Player:FindFirstChild("leaderstats")
		if ls then
			local deaths = ls:FindFirstChild("Deaths")
			local streak = ls:FindFirstChild("Streak")
			if deaths and deaths:IsA("IntValue") then
				deaths.Value += 1
			end
			if streak and streak:IsA("IntValue") then
				streak.Value = 0
			end
		end
	end

	local killerName = "The Arena"
	local streakBanner: string? = nil

	if killerState and killerState ~= victim then
		killerName = killerState.DisplayName
		killerState.Streak += 1
		updateStreakCrown(killerState)

		-- Reward killer with slight heal + stamina burst on KO
		if killerState.Humanoid.Health > 0 then
			killerState.Humanoid.Health = math.min(killerState.Humanoid.MaxHealth, killerState.Humanoid.Health + 18)
			killerState.Stamina = math.min(killerState.MaxStamina, killerState.Stamina + 35)
		end

		streakBanner = GameConfig.Streaks[killerState.Streak]

		if killerState.Player then
			local ls = killerState.Player:FindFirstChild("leaderstats")
			if ls then
				local kills = ls:FindFirstChild("Kills")
				local streak = ls:FindFirstChild("Streak")
				local best = ls:FindFirstChild("Best")
				if kills and kills:IsA("IntValue") then
					kills.Value += 1
				end
				if streak and streak:IsA("IntValue") then
					streak.Value = killerState.Streak
				end
				local prevBest = playerBestStreak[killerState.Player] or 0
				if killerState.Streak > prevBest then
					playerBestStreak[killerState.Player] = killerState.Streak
					if best and best:IsA("IntValue") then
						best.Value = killerState.Streak
					end
				end
			end

			hudStateEvent:FireClient(killerState.Player, {
				Type = "Banner",
				Title = streakBanner or "KO!",
				Subtitle = "Eliminated " .. victim.DisplayName,
				Color = Color3.fromRGB(0, 230, 255),
			})
		end
	end

	if victim.Player then
		hudStateEvent:FireClient(victim.Player, {
			Type = "Banner",
			Title = "ELIMINATED",
			Subtitle = "KO'd by " .. killerName .. " • Respawning...",
			Color = Color3.fromRGB(255, 76, 102),
		})
	end

	combatFxEvent:FireAllClients({
		Type = "KillFeed",
		Killer = killerName,
		Victim = victim.DisplayName,
		StreakText = streakBanner,
		KillerColor = if killerState then getClass(killerState.ClassId).BladeColor else Color3.fromRGB(160, 175, 200),
	})
end

local function createBillboardNameTag(character: Model, text: string, accent: Color3, isBot: boolean)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("OverheadTag")
	if old then
		old:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "OverheadTag"
	bb.Size = UDim2.new(0, 140, 0, 40)
	bb.StudsOffset = Vector3.new(0, 2.55, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 85
	bb.Parent = head

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0.56, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 14
	label.TextColor3 = if isBot then Color3.fromRGB(226, 232, 240) else Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.35
	label.Text = if isBot then ("[BOT] " .. text) else text
	label.Parent = bb

	local hpBg = Instance.new("Frame")
	hpBg.Name = "HpBg"
	hpBg.Size = UDim2.new(0.82, 0, 0.22, 0)
	hpBg.Position = UDim2.new(0.09, 0, 0.62, 0)
	hpBg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = bb

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = accent
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = hpFill

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthChanged:Connect(function(hp)
			local ratio = math.clamp(hp / math.max(1, humanoid.MaxHealth), 0, 1)
			hpFill.Size = UDim2.new(ratio, 0, 1, 0)
		end)
	end
end

local function performMeleeHit(attacker: FighterState, move: { [string]: any }, isHeavy: boolean, comboStep: number)
	local now = os.clock()
	local cls = getClass(attacker.ClassId)
	local origin = attacker.Root.Position + Vector3.new(0, 0.6, 0)
	local look = attacker.Root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	-- Broadcast swing visual to all clients immediately
	combatFxEvent:FireAllClients({
		Type = "Swing",
		Character = attacker.Character,
		IsHeavy = isHeavy,
		ComboStep = comboStep,
		Color = cls.BladeColor,
	})

	-- Spatial box query in front of the fighter
	local range = move.Range :: number
	local width = move.Width :: number
	local boxCF = CFrame.lookAt(origin + flatLook * (range * 0.5), origin + flatLook * range)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker.Character }

	local parts = workspace:GetPartBoundsInBox(boxCF, Vector3.new(width, 7.5, range), params)
	local hitTargets: { [Model]: boolean } = {}

	for _, part in ipairs(parts) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model ~= attacker.Character and not hitTargets[model] then
			local target = fighters[model]
			if target and target.Humanoid.Health > 0 then
				hitTargets[model] = true

				-- Respect spawn protection ForceField
				if model:FindFirstChildOfClass("ForceField") then
					continue
				end

				-- Respect dash i-frames
				if now < target.IFramesUntil then
					combatFxEvent:FireAllClients({
						Type = "FloatingText",
						Position = target.Root.Position + Vector3.new(0, 3.2, 0),
						Text = "DODGED",
						Color = Color3.fromRGB(125, 211, 252),
					})
					continue
				end

				local rawDamage = (move.Damage :: number) * cls.DamageMultiplier
				local hitDir = target.Root.Position - attacker.Root.Position
				local flatDir = Vector3.new(hitDir.X, 0, hitDir.Z)
				if flatDir.Magnitude < 0.01 then
					flatDir = flatLook
				else
					flatDir = flatDir.Unit
				end

				local targetCls = getClass(target.ClassId)
				local wasBlocked = false
				local wasGuardBreak = false
				local finalDamage = rawDamage

				if target.IsBlocking then
					if isHeavy and move.BreaksBlock then
						wasGuardBreak = true
						setBlocking(target, false)
						target.StunnedUntil = math.max(target.StunnedUntil, now + (move.GuardBreakStun :: number))
						target.Stamina = math.max(0, target.Stamina - 35)
						updateMoveSpeed(target)
					else
						wasBlocked = true
						finalDamage = rawDamage * (1 - targetCls.BlockDamageReduction)
						target.Stamina = math.max(0, target.Stamina - GameConfig.Combat.Block.HitStaminaCost)
						if target.Stamina <= 0 then
							wasGuardBreak = true
							wasBlocked = false
							setBlocking(target, false)
							target.StunnedUntil = math.max(target.StunnedUntil, now + 0.9)
							updateMoveSpeed(target)
						end
					end
				end

				finalDamage = math.max(1, math.round(finalDamage))
				target.LastAttacker = attacker.Character
				target.LastAttackerTime = now
				target.LastCombatTime = now
				target.LastDamageTime = now
				attacker.LastCombatTime = now

				target.Humanoid:TakeDamage(finalDamage)

				if wasGuardBreak then
					applyImpulse(target.Root, flatDir * (move.Knockback :: number) * 0.72 + Vector3.new(0, 18, 0))
					combatFxEvent:FireAllClients({
						Type = "Hit",
						Target = target.Character,
						Position = target.Root.Position,
						Damage = finalDamage,
						Color = Color3.fromRGB(255, 196, 46),
						Tag = "GUARD BREAK!",
						Big = true,
						Attacker = attacker.Character,
					})
				elseif wasBlocked then
					applyImpulse(target.Root, flatDir * 12 + Vector3.new(0, 4, 0))
					combatFxEvent:FireAllClients({
						Type = "Hit",
						Target = target.Character,
						Position = target.Root.Position,
						Damage = finalDamage,
						Color = Color3.fromRGB(125, 211, 252),
						Tag = "BLOCKED",
						Big = false,
						Attacker = attacker.Character,
					})
				else
					local stunDur = (move.Hitstun :: number) or 0.25
					target.StunnedUntil = math.max(target.StunnedUntil, now + stunDur)
					updateMoveSpeed(target)
					applyImpulse(target.Root, flatDir * (move.Knockback :: number) + Vector3.new(0, (move.Lift :: number), 0))
					combatFxEvent:FireAllClients({
						Type = "Hit",
						Target = target.Character,
						Position = target.Root.Position,
						Damage = finalDamage,
						Color = if isHeavy or comboStep == 3 then Color3.fromRGB(255, 92, 122) else Color3.fromRGB(255, 255, 255),
						Tag = nil,
						Big = isHeavy or comboStep == 3,
						Attacker = attacker.Character,
					})
				end

				pushHudState(target)
			end
		end
	end
end

local function executeLightAttack(state: FighterState)
	local now = os.clock()
	if state.Humanoid.Health <= 0 then
		return
	end
	if now < state.AttackBusyUntil or now < state.StunnedUntil then
		return
	end

	if state.IsBlocking then
		setBlocking(state, false)
	end

	if now - state.LastLightTime > GameConfig.Combat.ComboResetTime then
		state.ComboIndex = 0
	end

	state.ComboIndex = (state.ComboIndex % #GameConfig.Combat.LightCombo) + 1
	local move = GameConfig.Combat.LightCombo[state.ComboIndex]

	if state.Stamina < move.StaminaCost then
		state.ComboIndex = 1
		move = GameConfig.Combat.LightCombo[1]
	end

	state.Stamina = math.max(0, state.Stamina - move.StaminaCost)
	state.LastLightTime = now
	state.AttackBusyUntil = now + move.Cooldown
	state.LastCombatTime = now

	-- Subtle forward lunge on attacks so fights feel snappy
	local look = state.Root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude > 0.01 then
		flatLook = flatLook.Unit
		applyImpulse(state.Root, flatLook * (if state.ComboIndex == 3 then 30 else 16))
	end

	performMeleeHit(state, move, false, state.ComboIndex)
	pushHudState(state)
end

local function executeHeavyAttack(state: FighterState)
	local now = os.clock()
	local heavy = GameConfig.Combat.Heavy
	if state.Humanoid.Health <= 0 then
		return
	end
	if now < state.AttackBusyUntil or now < state.StunnedUntil then
		return
	end
	if now - state.LastHeavyTime < heavy.Cooldown then
		return
	end
	if state.Stamina < heavy.StaminaCost then
		return
	end

	if state.IsBlocking then
		setBlocking(state, false)
	end

	state.Stamina -= heavy.StaminaCost
	state.LastHeavyTime = now
	state.AttackBusyUntil = now + heavy.Windup + 0.42
	state.ComboIndex = 0
	state.LastCombatTime = now

	local cls = getClass(state.ClassId)
	combatFxEvent:FireAllClients({
		Type = "HeavyCharge",
		Character = state.Character,
		Color = cls.BladeColor,
		Duration = heavy.Windup,
	})

	pushHudState(state)

	task.delay(heavy.Windup, function()
		if not fighters[state.Character] or state.Humanoid.Health <= 0 then
			return
		end
		if os.clock() < state.StunnedUntil then
			return
		end
		local look = state.Root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude > 0.01 then
			applyImpulse(state.Root, flatLook.Unit * 34 + Vector3.new(0, 6, 0))
		end
		performMeleeHit(state, heavy, true, 0)
	end)
end

local function executeDash(state: FighterState, moveDir: Vector3?)
	local now = os.clock()
	local cls = getClass(state.ClassId)
	if state.Humanoid.Health <= 0 then
		return
	end
	if now < state.StunnedUntil then
		return
	end
	if now - state.LastDashTime < cls.DashCooldown then
		return
	end
	if state.Stamina < GameConfig.Combat.Dash.StaminaCost then
		return
	end

	if state.IsBlocking then
		setBlocking(state, false)
	end

	local dir = moveDir or state.Root.CFrame.LookVector
	if typeof(dir) ~= "Vector3" then
		dir = state.Root.CFrame.LookVector
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		local look = state.Root.CFrame.LookVector
		flat = Vector3.new(look.X, 0, look.Z)
	end
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(0, 0, -1)
	end
	flat = flat.Unit

	state.Stamina -= GameConfig.Combat.Dash.StaminaCost
	state.LastDashTime = now
	state.IFramesUntil = now + GameConfig.Combat.Dash.IFrames

	local dashVel = flat * cls.DashSpeed
	state.Root.AssemblyLinearVelocity = Vector3.new(dashVel.X, math.max(state.Root.AssemblyLinearVelocity.Y, 6), dashVel.Z)

	combatFxEvent:FireAllClients({
		Type = "Dash",
		Character = state.Character,
		Direction = flat,
		Color = cls.BladeColor,
	})

	pushHudState(state)
end

local function applyClassToState(state: FighterState, classId: string)
	local cls = getClass(classId)
	state.ClassId = cls.Id
	state.MaxStamina = cls.MaxStamina
	state.Stamina = cls.MaxStamina
	state.Humanoid.MaxHealth = cls.MaxHealth
	state.Humanoid.Health = cls.MaxHealth
	state.Humanoid.WalkSpeed = cls.WalkSpeed
	state.Humanoid.JumpPower = cls.JumpPower
	state.Humanoid.UseJumpPower = true

	WeaponBuilder.AttachBlade(state.Character, cls.BladeColor, cls.BladeLength)
	createBillboardNameTag(state.Character, state.DisplayName, cls.AccentColor, state.IsBot)
	updateMoveSpeed(state)
	pushHudState(state)
end

local function bindFighterCharacter(character: Model, player: Player?, displayName: string, classId: string, isBot: boolean): FighterState?
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not humanoid or not root then
		return nil
	end

	local cls = getClass(classId)
	local state: FighterState = {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Player = player,
		DisplayName = displayName,
		IsBot = isBot,
		ClassId = cls.Id,
		Stamina = cls.MaxStamina,
		MaxStamina = cls.MaxStamina,
		ComboIndex = 0,
		LastLightTime = 0,
		AttackBusyUntil = 0,
		LastHeavyTime = 0,
		LastDashTime = 0,
		IFramesUntil = 0,
		StunnedUntil = 0,
		IsBlocking = false,
		BlockStartedAt = 0,
		LastCombatTime = 0,
		LastDamageTime = 0,
		LastAttacker = nil,
		LastAttackerTime = 0,
		Streak = 0,
		ShieldPart = nil,
		CrownPart = nil,
	}

	fighters[character] = state
	character:SetAttribute("IsFighter", true)
	character:SetAttribute("IsBot", isBot)

	-- Brief spawn protection
	local ff = Instance.new("ForceField")
	ff.Visible = true
	ff.Parent = character
	task.delay(GameConfig.Combat.SpawnProtection, function()
		if ff and ff.Parent then
			ff:Destroy()
		end
	end)

	-- Place at arena spawn ring
	root.CFrame = getRandomSpawnCFrame()

	task.defer(function()
		if fighters[character] then
			applyClassToState(state, classId)
		end
	end)

	humanoid.Died:Connect(function()
		setBlocking(state, false)
		registerElimination(state)
		fighters[character] = nil

		if player then
			task.delay(GameConfig.Combat.RespawnDelay, function()
				if player.Parent then
					player:LoadCharacter()
				end
			end)
		end
	end)

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			fighters[character] = nil
		end
	end)

	return state
end

-- Create a self-contained articulated R6-style AI Sparring Bot rig
local function createBotRig(name: string, accentColor: Color3): Model
	local model = Instance.new("Model")
	model.Name = name

	local armorColor = Color3.fromRGB(36, 44, 62)
	local skinColor = Color3.fromRGB(220, 228, 240)

	local function part(pName: string, size: Vector3, color: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = pName
		p.Size = size
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end

	local hrp = part("HumanoidRootPart", Vector3.new(2, 2, 1), armorColor)
	hrp.Transparency = 1
	hrp.CanCollide = false

	local torso = part("Torso", Vector3.new(2, 2, 1), armorColor, Enum.Material.Metal)
	local head = part("Head", Vector3.new(1.25, 1.25, 1.25), skinColor)
	local rightArm = part("Right Arm", Vector3.new(1, 2, 1), armorColor)
	local leftArm = part("Left Arm", Vector3.new(1, 2, 1), armorColor)
	local rightLeg = part("Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(26, 32, 46))
	local leftLeg = part("Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(26, 32, 46))

	-- Glowing visor on bot head
	local visor = part("Visor", Vector3.new(1.05, 0.28, 0.2), accentColor, Enum.Material.Neon)
	visor.CanCollide = false
	visor.Massless = true
	local visorWeld = Instance.new("Weld")
	visorWeld.Part0 = head
	visorWeld.Part1 = visor
	visorWeld.C0 = CFrame.new(0, 0.1, -0.58)
	visorWeld.Parent = visor

	-- Glowing chest core
	local core = part("ChestCore", Vector3.new(0.55, 0.55, 0.16), accentColor, Enum.Material.Neon)
	core.CanCollide = false
	core.Massless = true
	local coreWeld = Instance.new("Weld")
	coreWeld.Part0 = torso
	coreWeld.Part1 = core
	coreWeld.C0 = CFrame.new(0, 0.2, -0.52)
	coreWeld.Parent = core

	local function motor(mName: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = mName
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = c0
		m.C1 = c1
		m.Parent = p0
	end

	motor("RootJoint", hrp, torso, CFrame.new(0, 0, 0), CFrame.new(0, 0, 0))
	motor("Neck", torso, head, CFrame.new(0, 1.5, 0), CFrame.new(0, 0, 0))
	motor("Right Shoulder", torso, rightArm, CFrame.new(1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	motor("Left Shoulder", torso, leftArm, CFrame.new(-1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	motor("Right Hip", torso, rightLeg, CFrame.new(0.5, -1, 0), CFrame.new(0, 1, 0))
	motor("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1, 0), CFrame.new(0, 1, 0))

	local hum = Instance.new("Humanoid")
	hum.Name = "Humanoid"
	hum.RigType = Enum.HumanoidRigType.R6
	hum.BreakJointsOnDeath = false
	hum.Parent = model

	model.PrimaryPart = hrp
	model.Parent = workspace
	return model
end

local activeBots: { Model } = {}

local function spawnBot()
	botCounter += 1
	local names = GameConfig.Bots.Names
	local botName = names[((botCounter - 1) % #names) + 1]
	local classOrder = GameConfig.ClassOrder
	local classId = classOrder[((botCounter - 1) % #classOrder) + 1]
	local cls = getClass(classId)

	local rig = createBotRig(botName, cls.BladeColor)
	local state = bindFighterCharacter(rig, nil, botName, classId, true)
	if not state then
		rig:Destroy()
		return
	end

	table.insert(activeBots, rig)

	state.Humanoid.Died:Connect(function()
		task.delay(2.2, function()
			if rig and rig.Parent then
				rig:Destroy()
			end
		end)
	end)
end

local function syncBotPopulation()
	if not GameConfig.Bots.Enabled then
		return
	end
	-- Prune dead/destroyed bot references
	for i = #activeBots, 1, -1 do
		local b = activeBots[i]
		if not b or not b.Parent or not fighters[b] then
			table.remove(activeBots, i)
		end
	end

	local realPlayers = #Players:GetPlayers()
	local needed = math.max(0, GameConfig.Bots.MinTotalFighters - realPlayers)

	if #activeBots < needed then
		spawnBot()
	elseif #activeBots > needed then
		local removeBot = table.remove(activeBots)
		if removeBot and removeBot.Parent then
			fighters[removeBot] = nil
			removeBot:Destroy()
		end
	end
end

-- Handle Jump Pads
for _, pad in ipairs(arenaData.JumpPads) do
	pad.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local state = fighters[character]
		if not state or state.Humanoid.Health <= 0 then
			return
		end
		local now = os.clock()
		local last = jumpPadCooldowns[character] or 0
		if now - last < GameConfig.Arena.JumpPadCooldown then
			return
		end
		jumpPadCooldowns[character] = now

		local v = state.Root.AssemblyLinearVelocity
		state.Root.AssemblyLinearVelocity = Vector3.new(v.X * 1.15, GameConfig.Arena.JumpPadBoostY, v.Z * 1.15)
		combatFxEvent:FireAllClients({
			Type = "JumpPad",
			Position = pad.Position,
		})
	end)
end

-- Health Orb Pickups
local function spawnHealthOrb(anchorPos: Vector3)
	local orb = Instance.new("Part")
	orb.Name = "HealthOrb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(2.4, 2.4, 2.4)
	orb.Color = Color3.fromRGB(52, 211, 153)
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.Position = anchorPos
	orb.Parent = workspace:FindFirstChild(GameConfig.Arena.FolderName) or workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(52, 211, 153)
	light.Brightness = 2
	light.Range = 14
	light.Parent = orb

	local claimed = false
	local startY = anchorPos.Y
	local phase = math.random() * math.pi * 2

	local bobConn: RBXScriptConnection
	bobConn = RunService.Heartbeat:Connect(function()
		if not orb.Parent then
			bobConn:Disconnect()
			return
		end
		orb.Position = Vector3.new(anchorPos.X, startY + math.sin(os.clock() * 2.6 + phase) * 0.75, anchorPos.Z)
	end)

	orb.Touched:Connect(function(hit)
		if claimed then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local state = fighters[character]
		if not state or state.Humanoid.Health <= 0 then
			return
		end
		if state.Humanoid.Health >= state.Humanoid.MaxHealth then
			return
		end

		claimed = true
		bobConn:Disconnect()
		local healed = math.min(GameConfig.Arena.HealthOrbHeal, state.Humanoid.MaxHealth - state.Humanoid.Health)
		state.Humanoid.Health += healed
		state.Stamina = math.min(state.MaxStamina, state.Stamina + 25)

		combatFxEvent:FireAllClients({
			Type = "FloatingText",
			Position = orb.Position + Vector3.new(0, 1.5, 0),
			Text = "+" .. math.round(healed) .. " HP",
			Color = Color3.fromRGB(74, 222, 128),
		})
		orb:Destroy()

		task.delay(GameConfig.Arena.HealthOrbRespawn, function()
			spawnHealthOrb(anchorPos)
		end)
	end)
end

for _, anchor in ipairs(arenaData.OrbAnchors) do
	spawnHealthOrb(anchor)
end

-- Client RemoteEvent handler
combatActionEvent.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	if type(action) ~= "string" then
		return
	end

	if action == "SelectClass" and type(payload) == "string" and GameConfig.Classes[payload] then
		playerClasses[player] = payload
		local char = player.Character
		if char and fighters[char] then
			local state = fighters[char]
			local outOfCombat = (os.clock() - state.LastCombatTime) > 2.5
			if outOfCombat and state.Humanoid.Health > 0 then
				applyClassToState(state, payload)
				hudStateEvent:FireClient(player, {
					Type = "Banner",
					Title = GameConfig.Classes[payload].Name,
					Subtitle = GameConfig.Classes[payload].Tagline,
					Color = GameConfig.Classes[payload].AccentColor,
				})
			else
				hudStateEvent:FireClient(player, {
					Type = "Banner",
					Title = "CLASS QUEUED",
					Subtitle = GameConfig.Classes[payload].Name .. " activates on respawn",
					Color = GameConfig.Classes[payload].AccentColor,
				})
			end
		end
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local state = fighters[character]
	if not state or state.Humanoid.Health <= 0 then
		return
	end

	if action == "Light" then
		executeLightAttack(state)
	elseif action == "Heavy" then
		executeHeavyAttack(state)
	elseif action == "Dash" then
		executeDash(state, payload)
	elseif action == "BlockStart" then
		setBlocking(state, true)
	elseif action == "BlockEnd" then
		setBlocking(state, false)
	end
end)

-- Player lifecycle
local function onPlayerAdded(player: Player)
	playerClasses[player] = GameConfig.DefaultClass
	playerBestStreak[player] = 0

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Value = 0
	kills.Parent = ls

	local deaths = Instance.new("IntValue")
	deaths.Name = "Deaths"
	deaths.Value = 0
	deaths.Parent = ls

	local streak = Instance.new("IntValue")
	streak.Name = "Streak"
	streak.Value = 0
	streak.Parent = ls

	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Value = 0
	best.Parent = ls

	player.CharacterAdded:Connect(function(character)
		local clsId = playerClasses[player] or GameConfig.DefaultClass
		bindFighterCharacter(character, player, player.DisplayName, clsId, false)
	end)

	if player.Character then
		local clsId = playerClasses[player] or GameConfig.DefaultClass
		bindFighterCharacter(player.Character, player, player.DisplayName, clsId, false)
	end

	setModeBroadcast()
	syncBotPopulation()
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	playerClasses[player] = nil
	playerBestStreak[player] = nil
	task.defer(function()
		setModeBroadcast()
		syncBotPopulation()
	end)
end)

for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end

-- Main server heartbeat: stamina, regen, stun recovery, fall safety, HUD sync
local hudAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	hudAccum += dt
	local sendHud = hudAccum >= 0.08
	if sendHud then
		hudAccum = 0
	end

	for char, state in pairs(fighters) do
		if not char.Parent or state.Humanoid.Health <= 0 then
			fighters[char] = nil
			continue
		end

		local cls = getClass(state.ClassId)

		-- Stamina drain / regen
		if state.IsBlocking then
			state.Stamina = math.max(0, state.Stamina - GameConfig.Combat.Block.StaminaDrainPerSec * dt)
			if state.Stamina <= 0 then
				setBlocking(state, false)
			end
		elseif now > state.AttackBusyUntil then
			state.Stamina = math.min(state.MaxStamina, state.Stamina + cls.StaminaRegen * dt)
		end

		-- Gentle passive healing when out of combat
		if (now - state.LastDamageTime) > GameConfig.Combat.PassiveHealDelay and state.Humanoid.Health < state.Humanoid.MaxHealth then
			state.Humanoid.Health = math.min(state.Humanoid.MaxHealth, state.Humanoid.Health + GameConfig.Combat.PassiveHealPerSec * dt)
		end

		-- Recover speed after stun ends
		if state.Humanoid.WalkSpeed < cls.WalkSpeed * 0.6 and not state.IsBlocking and now >= state.StunnedUntil then
			updateMoveSpeed(state)
		end

		-- Safety teleport if someone somehow glitches under the arena
		if state.Root.Position.Y < GameConfig.Arena.KillPlaneY then
			state.Root.CFrame = getRandomSpawnCFrame()
			state.Root.AssemblyLinearVelocity = Vector3.zero
		end

		if sendHud and state.Player then
			pushHudState(state)
		end
	end
end)

-- AI Sparring Bot Brain Loop
task.spawn(function()
	while true do
		task.wait(GameConfig.Bots.ThinkInterval)
		syncBotPopulation()

		local now = os.clock()
		for _, botModel in ipairs(activeBots) do
			local bot = fighters[botModel]
			if not bot or bot.Humanoid.Health <= 0 then
				continue
			end

			-- Find nearest living enemy (prioritize real players slightly so solo fights feel lively)
			local target: FighterState? = nil
			local bestScore = math.huge

			for otherModel, other in pairs(fighters) do
				if otherModel ~= botModel and other.Humanoid.Health > 0 and not otherModel:FindFirstChildOfClass("ForceField") then
					local dist = (other.Root.Position - bot.Root.Position).Magnitude
					if dist < GameConfig.Bots.AggroRange then
						local score = dist * (if other.IsBot then 1.28 else 0.92)
						if score < bestScore then
							bestScore = score
							target = other
						end
					end
				end
			end

			if not target then
				continue
			end

			local toTarget = target.Root.Position - bot.Root.Position
			local flatDist = Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude
			local flatDir = if flatDist > 0.01 then Vector3.new(toTarget.X, 0, toTarget.Z).Unit else Vector3.new(0, 0, -1)

			-- Face opponent smoothly
			bot.Root.CFrame = CFrame.lookAt(bot.Root.Position, Vector3.new(target.Root.Position.X, bot.Root.Position.Y, target.Root.Position.Z))

			-- Simple tactical AI behavior
			if flatDist > GameConfig.Bots.AttackRange then
				local strafe = flatDir:Cross(Vector3.yAxis) * (if math.sin(now * 1.4 + bot.Root.Position.X * 0.03) > 0 then 0.35 else -0.35)
				bot.Humanoid:MoveTo(bot.Root.Position + (flatDir + strafe) * 10)
				if bot.IsBlocking then
					setBlocking(bot, false)
				end
				-- Occasional gap-closing dash
				if flatDist > 18 and flatDist < 34 and math.random() < 0.06 then
					executeDash(bot, flatDir)
				end
			else
				bot.Humanoid:MoveTo(bot.Root.Position)
				local roll = math.random()
				if target.IsBlocking and (now - bot.LastHeavyTime) >= GameConfig.Combat.Heavy.Cooldown then
					executeHeavyAttack(bot)
				elseif roll < 0.08 and not bot.IsBlocking then
					setBlocking(bot, true)
					task.delay(0.55, function()
						if fighters[botModel] then
							setBlocking(bot, false)
						end
					end)
				elseif roll < 0.16 and (now - bot.LastHeavyTime) >= GameConfig.Combat.Heavy.Cooldown then
					executeHeavyAttack(bot)
				elseif roll < 0.62 then
					executeLightAttack(bot)
				elseif roll < 0.72 then
					executeDash(bot, -flatDir + flatDir:Cross(Vector3.yAxis) * (if math.random() < 0.5 then 0.6 else -0.6))
				end
			end
		end
	end
end)

print("[Blade Arena] Server ready!")
]])

setScript(SPS, 'ModuleScript', 'HudController', [[
--!strict
-- HudController.luau
-- Builds the responsive Blade Arena UI programmatically:
-- Health/Stamina bars, animated damage ghost bar, combo badge, ability cooldown buttons
-- (clickable/tappable for Mobile), kill feed, banners, mode pill, and Class Selector.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

export type HudCallbacks = {
	OnLight: () -> (),
	OnHeavy: () -> (),
	OnDash: () -> (),
	OnBlockStart: () -> (),
	OnBlockEnd: () -> (),
	OnSelectClass: (classId: string) -> (),
}

local HudController = {}

local function addCorner(inst: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

local function addStroke(inst: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function HudController.Create(callbacks: HudCallbacks)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local old = playerGui:FindFirstChild("BladeArenaHUD")
	if old then
		old:Destroy()
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "BladeArenaHUD"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui

	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- Top-Center Mode Pill
	local modePill = Instance.new("Frame")
	modePill.Name = "ModePill"
	modePill.AnchorPoint = Vector2.new(0.5, 0)
	modePill.Position = UDim2.new(0.5, 0, 0, 14)
	modePill.Size = UDim2.new(0, 190, 0, 30)
	modePill.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
	modePill.BackgroundTransparency = 0.22
	modePill.Parent = screen
	addCorner(modePill, UDim.new(1, 0))
	addStroke(modePill, Color3.fromRGB(0, 215, 255), 1.4, 0.35)

	local modeDot = Instance.new("Frame")
	modeDot.Size = UDim2.new(0, 8, 0, 8)
	modeDot.AnchorPoint = Vector2.new(0, 0.5)
	modeDot.Position = UDim2.new(0, 14, 0.5, 0)
	modeDot.BackgroundColor3 = Color3.fromRGB(0, 235, 190)
	modeDot.BorderSizePixel = 0
	modeDot.Parent = modePill
	addCorner(modeDot, UDim.new(1, 0))

	local modeText = Instance.new("TextLabel")
	modeText.BackgroundTransparency = 1
	modeText.Position = UDim2.new(0, 28, 0, 0)
	modeText.Size = UDim2.new(1, -36, 1, 0)
	modeText.Font = Enum.Font.GothamBold
	modeText.TextSize = 12
	modeText.TextColor3 = Color3.fromRGB(235, 244, 255)
	modeText.Text = "BLADE ARENA"
	modeText.TextXAlignment = Enum.TextXAlignment.Left
	modeText.Parent = modePill

	-- Top-Center Announcement Banner
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 62)
	banner.Size = UDim2.new(0, 340, 0, 68)
	banner.BackgroundColor3 = Color3.fromRGB(10, 15, 28)
	banner.BackgroundTransparency = 1
	banner.Visible = false
	banner.Parent = screen
	addCorner(banner, UDim.new(0, 14))
	local bannerStroke = addStroke(banner, Color3.fromRGB(0, 225, 255), 1.8, 1)

	local bannerTitle = Instance.new("TextLabel")
	bannerTitle.BackgroundTransparency = 1
	bannerTitle.Size = UDim2.new(1, -20, 0.56, 0)
	bannerTitle.Position = UDim2.new(0, 10, 0, 4)
	bannerTitle.Font = Enum.Font.GothamBlack
	bannerTitle.TextSize = 26
	bannerTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	bannerTitle.TextTransparency = 1
	bannerTitle.Text = ""
	bannerTitle.Parent = banner

	local bannerSub = Instance.new("TextLabel")
	bannerSub.BackgroundTransparency = 1
	bannerSub.Size = UDim2.new(1, -20, 0.36, 0)
	bannerSub.Position = UDim2.new(0, 10, 0.56, 0)
	bannerSub.Font = Enum.Font.GothamMedium
	bannerSub.TextSize = 13
	bannerSub.TextColor3 = Color3.fromRGB(210, 225, 245)
	bannerSub.TextTransparency = 1
	bannerSub.Text = ""
	bannerSub.Parent = banner

	-- Top-Right Kill Feed
	local killFeed = Instance.new("Frame")
	killFeed.Name = "KillFeed"
	killFeed.AnchorPoint = Vector2.new(1, 0)
	killFeed.Position = UDim2.new(1, -16, 0, 56)
	killFeed.Size = UDim2.new(0, 270, 0, 170)
	killFeed.BackgroundTransparency = 1
	killFeed.Parent = screen

	local feedLayout = Instance.new("UIListLayout")
	feedLayout.Padding = UDim.new(0, 6)
	feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	feedLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	feedLayout.Parent = killFeed

	-- Top-Left Class Switcher
	local classBtn = Instance.new("TextButton")
	classBtn.Name = "ClassButton"
	classBtn.Position = UDim2.new(0, 16, 0, 14)
	classBtn.Size = UDim2.new(0, 152, 0, 36)
	classBtn.BackgroundColor3 = Color3.fromRGB(14, 21, 38)
	classBtn.BackgroundTransparency = 0.16
	classBtn.Font = Enum.Font.GothamBold
	classBtn.TextSize = 12
	classBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
	classBtn.Text = "CLASS: STRIKER  ▾"
	classBtn.AutoButtonColor = true
	classBtn.Parent = screen
	addCorner(classBtn, UDim.new(0, 10))
	local classBtnStroke = addStroke(classBtn, Color3.fromRGB(0, 225, 255), 1.5, 0.25)

	local classDrawer = Instance.new("Frame")
	classDrawer.Name = "ClassDrawer"
	classDrawer.Position = UDim2.new(0, 16, 0, 58)
	classDrawer.Size = UDim2.new(0, 216, 0, 198)
	classDrawer.BackgroundColor3 = Color3.fromRGB(12, 17, 30)
	classDrawer.BackgroundTransparency = 0.08
	classDrawer.Visible = false
	classDrawer.Parent = screen
	addCorner(classDrawer, UDim.new(0, 12))
	addStroke(classDrawer, Color3.fromRGB(71, 85, 105), 1.2, 0.25)

	local drawerPad = Instance.new("UIPadding")
	drawerPad.PaddingTop = UDim.new(0, 10)
	drawerPad.PaddingBottom = UDim.new(0, 10)
	drawerPad.PaddingLeft = UDim.new(0, 10)
	drawerPad.PaddingRight = UDim.new(0, 10)
	drawerPad.Parent = classDrawer

	local drawerLayout = Instance.new("UIListLayout")
	drawerLayout.Padding = UDim.new(0, 8)
	drawerLayout.Parent = classDrawer

	local classCardStrokes: { [string]: UIStroke } = {}
	for _, classId in ipairs(GameConfig.ClassOrder) do
		local cls = GameConfig.Classes[classId]
		local card = Instance.new("TextButton")
		card.Name = "Class_" .. classId
		card.Size = UDim2.new(1, 0, 0, 54)
		card.BackgroundColor3 = Color3.fromRGB(22, 30, 50)
		card.BackgroundTransparency = 0.15
		card.Text = ""
		card.AutoButtonColor = true
		card.Parent = classDrawer
		addCorner(card, UDim.new(0, 9))
		local st = addStroke(card, cls.AccentColor, 1.5, 0.45)
		classCardStrokes[classId] = st

		local dot = Instance.new("Frame")
		dot.Size = UDim2.new(0, 6, 1, -16)
		dot.Position = UDim2.new(0, 8, 0, 8)
		dot.BackgroundColor3 = cls.BladeColor
		dot.BorderSizePixel = 0
		dot.Parent = card
		addCorner(dot, UDim.new(1, 0))

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Position = UDim2.new(0, 22, 0, 6)
		title.Size = UDim2.new(1, -28, 0, 22)
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 14
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = cls.Name
		title.Parent = card

		local sub = Instance.new("TextLabel")
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.new(0, 22, 0, 28)
		sub.Size = UDim2.new(1, -28, 0, 18)
		sub.Font = Enum.Font.GothamMedium
		sub.TextSize = 11
		sub.TextColor3 = Color3.fromRGB(178, 195, 220)
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.Text = cls.Tagline
		sub.Parent = card

		card.Activated:Connect(function()
			classDrawer.Visible = false
			callbacks.OnSelectClass(classId)
		end)
	end

	classBtn.Activated:Connect(function()
		classDrawer.Visible = not classDrawer.Visible
	end)

	-- Bottom-Center Fighter HUD
	local bottom = Instance.new("Frame")
	bottom.Name = "BottomHUD"
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -18)
	bottom.Size = UDim2.new(0, 396, 0, 122)
	bottom.BackgroundTransparency = 1
	bottom.Parent = screen

	-- Streak & Combo Badges above HP bar
	local statusRow = Instance.new("Frame")
	statusRow.Size = UDim2.new(1, 0, 0, 24)
	statusRow.BackgroundTransparency = 1
	statusRow.Parent = bottom

	local comboLabel = Instance.new("TextLabel")
	comboLabel.Name = "ComboLabel"
	comboLabel.AnchorPoint = Vector2.new(1, 0.5)
	comboLabel.Position = UDim2.new(1, -4, 0.5, 0)
	comboLabel.Size = UDim2.new(0, 130, 1, 0)
	comboLabel.BackgroundTransparency = 1
	comboLabel.Font = Enum.Font.GothamBlack
	comboLabel.TextSize = 14
	comboLabel.TextColor3 = Color3.fromRGB(251, 191, 36)
	comboLabel.TextXAlignment = Enum.TextXAlignment.Right
	comboLabel.Text = ""
	comboLabel.Parent = statusRow

	local streakLabel = Instance.new("TextLabel")
	streakLabel.Name = "StreakLabel"
	streakLabel.AnchorPoint = Vector2.new(0, 0.5)
	streakLabel.Position = UDim2.new(0, 4, 0.5, 0)
	streakLabel.Size = UDim2.new(0, 160, 1, 0)
	streakLabel.BackgroundTransparency = 1
	streakLabel.Font = Enum.Font.GothamBold
	streakLabel.TextSize = 12
	streakLabel.TextColor3 = Color3.fromRGB(125, 211, 252)
	streakLabel.TextXAlignment = Enum.TextXAlignment.Left
	streakLabel.Text = ""
	streakLabel.Parent = statusRow

	-- Health Bar Container
	local hpBack = Instance.new("Frame")
	hpBack.Position = UDim2.new(0, 0, 0, 28)
	hpBack.Size = UDim2.new(1, 0, 0, 22)
	hpBack.BackgroundColor3 = Color3.fromRGB(15, 21, 36)
	hpBack.BackgroundTransparency = 0.14
	hpBack.ClipsDescendants = true
	hpBack.Parent = bottom
	addCorner(hpBack, UDim.new(0, 8))
	addStroke(hpBack, Color3.fromRGB(51, 65, 85), 1.4, 0.25)

	local hpGhost = Instance.new("Frame")
	hpGhost.Size = UDim2.new(1, 0, 1, 0)
	hpGhost.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	hpGhost.BackgroundTransparency = 0.35
	hpGhost.BorderSizePixel = 0
	hpGhost.Parent = hpBack
	addCorner(hpGhost, UDim.new(0, 8))

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBack
	addCorner(hpFill, UDim.new(0, 8))

	local hpText = Instance.new("TextLabel")
	hpText.BackgroundTransparency = 1
	hpText.Size = UDim2.new(1, -16, 1, 0)
	hpText.Position = UDim2.new(0, 8, 0, 0)
	hpText.Font = Enum.Font.GothamBlack
	hpText.TextSize = 12
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextStrokeTransparency = 0.55
	hpText.Text = "100 / 100"
	hpText.ZIndex = 3
	hpText.Parent = hpBack

	-- Stamina Bar Container
	local stamBack = Instance.new("Frame")
	stamBack.Position = UDim2.new(0, 0, 0, 54)
	stamBack.Size = UDim2.new(1, 0, 0, 9)
	stamBack.BackgroundColor3 = Color3.fromRGB(15, 21, 36)
	stamBack.BackgroundTransparency = 0.2
	stamBack.ClipsDescendants = true
	stamBack.Parent = bottom
	addCorner(stamBack, UDim.new(1, 0))

	local stamFill = Instance.new("Frame")
	stamFill.Size = UDim2.new(1, 0, 1, 0)
	stamFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	stamFill.BorderSizePixel = 0
	stamFill.Parent = stamBack
	addCorner(stamFill, UDim.new(1, 0))

	-- 4 Ability Buttons (also work as Touch controls!)
	local abilities = Instance.new("Frame")
	abilities.Position = UDim2.new(0, 0, 0, 70)
	abilities.Size = UDim2.new(1, 0, 0, 50)
	abilities.BackgroundTransparency = 1
	abilities.Parent = bottom

	local abLayout = Instance.new("UIListLayout")
	abLayout.FillDirection = Enum.FillDirection.Horizontal
	abLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	abLayout.Padding = UDim.new(0, 10)
	abLayout.Parent = abilities

	local function makeAbilityBtn(name: string, label: string, keyText: string, accent: Color3)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.new(0, 91, 1, 0)
		btn.BackgroundColor3 = Color3.fromRGB(15, 23, 40)
		btn.BackgroundTransparency = 0.14
		btn.Text = ""
		btn.ClipsDescendants = true
		btn.AutoButtonColor = true
		btn.Parent = abilities
		addCorner(btn, UDim.new(0, 10))
		local stroke = addStroke(btn, accent, 1.5, 0.3)

		local cdOverlay = Instance.new("Frame")
		cdOverlay.Name = "Cooldown"
		cdOverlay.AnchorPoint = Vector2.new(0, 1)
		cdOverlay.Position = UDim2.new(0, 0, 1, 0)
		cdOverlay.Size = UDim2.new(1, 0, 0, 0)
		cdOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		cdOverlay.BackgroundTransparency = 0.42
		cdOverlay.BorderSizePixel = 0
		cdOverlay.ZIndex = 2
		cdOverlay.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.new(0, 0, 0, 7)
		lbl.Size = UDim2.new(1, 0, 0, 20)
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(248, 250, 252)
		lbl.Text = label
		lbl.ZIndex = 3
		lbl.Parent = btn

		local key = Instance.new("TextLabel")
		key.BackgroundTransparency = 1
		key.Position = UDim2.new(0, 0, 0, 27)
		key.Size = UDim2.new(1, 0, 0, 16)
		key.Font = Enum.Font.GothamBold
		key.TextSize = 10
		key.TextColor3 = accent
		key.Text = keyText
		key.ZIndex = 3
		key.Parent = btn

		local cdText = Instance.new("TextLabel")
		cdText.BackgroundTransparency = 1
		cdText.Size = UDim2.new(1, 0, 1, 0)
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 17
		cdText.TextColor3 = Color3.fromRGB(255, 255, 255)
		cdText.Text = ""
		cdText.ZIndex = 4
		cdText.Parent = btn

		return btn, cdOverlay, cdText, stroke
	end

	local lightBtn = makeAbilityBtn("LightBtn", "SLASH", if isTouchOnly then "TAP" else "LMB / E", Color3.fromRGB(0, 225, 255))
	local heavyBtn, heavyCdOverlay, heavyCdText = makeAbilityBtn("HeavyBtn", "HEAVY", if isTouchOnly then "BREAK" else "RMB / R", Color3.fromRGB(251, 191, 36))
	local dashBtn, dashCdOverlay, dashCdText = makeAbilityBtn("DashBtn", "DASH", if isTouchOnly then "DODGE" else "Q", Color3.fromRGB(168, 85, 247))
	local blockBtn, _, _, blockStroke = makeAbilityBtn("BlockBtn", "BLOCK", if isTouchOnly then "HOLD" else "F", Color3.fromRGB(56, 189, 248))

	lightBtn.Activated:Connect(function()
		callbacks.OnLight()
	end)
	heavyBtn.Activated:Connect(function()
		callbacks.OnHeavy()
	end)
	dashBtn.Activated:Connect(function()
		callbacks.OnDash()
	end)
	blockBtn.MouseButton1Down:Connect(function()
		callbacks.OnBlockStart()
	end)
	blockBtn.MouseButton1Up:Connect(function()
		callbacks.OnBlockEnd()
	end)
	blockBtn.MouseLeave:Connect(function()
		callbacks.OnBlockEnd()
	end)

	-- Bottom-Left Compact Control Tip (desktop only)
	if not isTouchOnly then
		local hint = Instance.new("TextLabel")
		hint.AnchorPoint = Vector2.new(0, 1)
		hint.Position = UDim2.new(0, 16, 1, -18)
		hint.Size = UDim2.new(0, 240, 0, 56)
		hint.BackgroundTransparency = 1
		hint.Font = Enum.Font.GothamMedium
		hint.TextSize = 11
		hint.TextColor3 = Color3.fromRGB(180, 196, 222)
		hint.TextTransparency = 0.25
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.TextYAlignment = Enum.TextYAlignment.Bottom
		hint.Text = "LMB/E: 3-Hit Combo\nRMB/R: Guard Break Heavy\nQ: Dash (i-frames)  •  F: Hold Block"
		hint.Parent = screen
	end

	-- API returned to CombatClient
	local lastHpRatio = 1
	local bannerSeq = 0
	local feedOrder = 0

	local api = {}

	function api.UpdateStats(data: { [string]: any })
		local hpRatio = math.clamp((data.Health or 0) / math.max(1, data.MaxHealth or 100), 0, 1)
		local stamRatio = math.clamp((data.Stamina or 0) / math.max(1, data.MaxStamina or 100), 0, 1)

		hpFill.Size = UDim2.new(hpRatio, 0, 1, 0)
		hpText.Text = string.format("%d / %d", math.ceil(data.Health or 0), math.round(data.MaxHealth or 100))

		-- Color shift as health drops
		if hpRatio > 0.55 then
			hpFill.BackgroundColor3 = Color3.fromRGB(34, 197, 94)
		elseif hpRatio > 0.28 then
			hpFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		else
			hpFill.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
		end

		if hpRatio < lastHpRatio then
			TweenService:Create(hpGhost, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.new(hpRatio, 0, 1, 0),
			}):Play()
		else
			hpGhost.Size = UDim2.new(hpRatio, 0, 1, 0)
		end
		lastHpRatio = hpRatio

		TweenService:Create(stamFill, TweenInfo.new(0.08), {
			Size = UDim2.new(stamRatio, 0, 1, 0),
		}):Play()

		-- Cooldowns
		local hRem = data.HeavyRemaining or 0
		local hDur = math.max(0.01, data.HeavyDuration or 2.6)
		if hRem > 0.05 then
			heavyCdOverlay.Size = UDim2.new(1, 0, math.clamp(hRem / hDur, 0, 1), 0)
			heavyCdText.Text = string.format("%.1f", hRem)
		else
			heavyCdOverlay.Size = UDim2.new(1, 0, 0, 0)
			heavyCdText.Text = ""
		end

		local dRem = data.DashRemaining or 0
		local dDur = math.max(0.01, data.DashDuration or 1.1)
		if dRem > 0.05 then
			dashCdOverlay.Size = UDim2.new(1, 0, math.clamp(dRem / dDur, 0, 1), 0)
			dashCdText.Text = string.format("%.1f", dRem)
		else
			dashCdOverlay.Size = UDim2.new(1, 0, 0, 0)
			dashCdText.Text = ""
		end

		-- Block highlight
		blockStroke.Thickness = if data.IsBlocking then 2.8 else 1.5
		blockStroke.Transparency = if data.IsBlocking then 0 else 0.3

		-- Combo & streak badges
		local combo = data.Combo or 0
		comboLabel.Text = if combo > 0 then ("COMBO " .. combo .. " / 3") else ""
		local streak = data.Streak or 0
		streakLabel.Text = if streak > 0 then ("STREAK: " .. streak) else ""

		-- Active class indicator
		local clsId = data.ClassId or GameConfig.DefaultClass
		local cls = GameConfig.Classes[clsId]
		if cls then
			classBtn.Text = "CLASS: " .. cls.Name .. "  ▾"
			classBtnStroke.Color = cls.AccentColor
			for id, st in pairs(classCardStrokes) do
				st.Transparency = if id == clsId then 0 else 0.55
				st.Thickness = if id == clsId then 2.2 else 1.2
			end
		end
	end

	function api.UpdateMode(mode: string, playerCount: number)
		modeText.Text = if mode == "LIVE PVP"
			then ("LIVE PVP  •  " .. playerCount .. " PLAYERS")
			else "SPARRING ARENA  •  BOTS ON"
		modeDot.BackgroundColor3 = if mode == "LIVE PVP"
			then Color3.fromRGB(244, 63, 94)
			else Color3.fromRGB(0, 235, 190)
	end

	function api.ShowBanner(title: string, subtitle: string, color: Color3?)
		bannerSeq += 1
		local mySeq = bannerSeq
		local accent = color or Color3.fromRGB(0, 225, 255)

		banner.Visible = true
		bannerTitle.Text = title
		bannerSub.Text = subtitle
		bannerStroke.Color = accent
		bannerTitle.TextColor3 = accent

		TweenService:Create(banner, TweenInfo.new(0.18), { BackgroundTransparency = 0.14 }):Play()
		TweenService:Create(bannerStroke, TweenInfo.new(0.18), { Transparency = 0.15 }):Play()
		TweenService:Create(bannerTitle, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
		TweenService:Create(bannerSub, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()

		task.delay(2.2, function()
			if bannerSeq ~= mySeq then
				return
			end
			TweenService:Create(banner, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(bannerStroke, TweenInfo.new(0.28), { Transparency = 1 }):Play()
			TweenService:Create(bannerTitle, TweenInfo.new(0.28), { TextTransparency = 1 }):Play()
			local last = TweenService:Create(bannerSub, TweenInfo.new(0.28), { TextTransparency = 1 })
			last:Play()
			last.Completed:Connect(function()
				if bannerSeq == mySeq then
					banner.Visible = false
				end
			end)
		end)
	end

	function api.AddKillFeed(killer: string, victim: string, streakText: string?, color: Color3?)
		feedOrder += 1
		local entry = Instance.new("Frame")
		entry.LayoutOrder = feedOrder
		entry.Size = UDim2.new(0, 0, 0, 26)
		entry.AutomaticSize = Enum.AutomaticSize.X
		entry.BackgroundColor3 = Color3.fromRGB(12, 18, 32)
		entry.BackgroundTransparency = 0.2
		entry.Parent = killFeed
		addCorner(entry, UDim.new(0, 7))
		addStroke(entry, color or Color3.fromRGB(0, 215, 255), 1.1, 0.35)

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = entry

		local txt = Instance.new("TextLabel")
		txt.BackgroundTransparency = 1
		txt.Size = UDim2.new(0, 0, 1, 0)
		txt.AutomaticSize = Enum.AutomaticSize.X
		txt.Font = Enum.Font.GothamBold
		txt.TextSize = 12
		txt.TextColor3 = Color3.fromRGB(240, 246, 255)
		local suffix = if streakText then ("  [" .. streakText .. "]") else ""
		txt.Text = killer .. "  ⚔  " .. victim .. suffix
		txt.Parent = entry

		-- Keep at most 4 items
		local items = {}
		for _, child in ipairs(killFeed:GetChildren()) do
			if child:IsA("Frame") then
				table.insert(items, child)
			end
		end
		if #items > 4 then
			table.sort(items, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			items[1]:Destroy()
		end

		task.delay(4.8, function()
			if entry and entry.Parent then
				TweenService:Create(entry, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
				local t = TweenService:Create(txt, TweenInfo.new(0.3), { TextTransparency = 1 })
				t:Play()
				t.Completed:Connect(function()
					if entry.Parent then
						entry:Destroy()
					end
				end)
			end
		end)
	end

	return api
end

return HudController
]])

setScript(SPS, 'LocalScript', 'CombatClient', [[
--!strict
-- CombatClient.luau
-- Handles player combat input, procedural sword animations, 3D slash arcs,
-- hit sparks, floating damage text, screen shake, FOV kicks, and safe built-in sounds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponBuilder = require(Shared:WaitForChild("WeaponBuilder"))
local HudController = require(script.Parent:WaitForChild("HudController"))

local remotesFolder = ReplicatedStorage:WaitForChild("BladeArenaRemotes")
local combatActionEvent = remotesFolder:WaitForChild("CombatAction") :: RemoteEvent
local combatFxEvent = remotesFolder:WaitForChild("CombatFX") :: RemoteEvent
local hudStateEvent = remotesFolder:WaitForChild("HudState") :: RemoteEvent

local localPlayer = Players.LocalPlayer
local camera = workspace.CurrentCamera

local isHoldingBlock = false
local shakePower = 0
local baseFov = 70

-- Safe built-in client sound helper (never fails or spams warnings)
local function playLocalSound(soundPath: string, position: Vector3?, volume: number?, speed: number?)
	pcall(function()
		local sound = Instance.new("Sound")
		sound.SoundId = soundPath
		sound.Volume = volume or 0.45
		sound.PlaybackSpeed = speed or 1
		if position then
			local att = Instance.new("Part")
			att.Anchored = true
			att.CanCollide = false
			att.CanQuery = false
			att.Transparency = 1
			att.Size = Vector3.new(0.2, 0.2, 0.2)
			att.Position = position
			att.Parent = workspace
			sound.Parent = att
			Debris:AddItem(att, 1.8)
		else
			sound.Parent = camera
			Debris:AddItem(sound, 1.8)
		end
		sound:Play()
	end)
end

-- Screen shake + FOV recovery
RunService.RenderStepped:Connect(function(dt: number)
	if camera and shakePower > 0.01 then
		local rx = (math.random() - 0.5) * 2 * shakePower
		local ry = (math.random() - 0.5) * 2 * shakePower
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(rx), math.rad(ry), 0)
		shakePower = math.max(0, shakePower - dt * 9)
	end
end)

local function kickFov(targetFov: number, duration: number)
	if not camera then
		return
	end
	local t1 = TweenService:Create(camera, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = targetFov,
	})
	t1:Play()
	task.delay(duration, function()
		TweenService:Create(camera, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = baseFov,
		}):Play()
	end)
end

-- Compute dash direction from camera-relative movement vector
local function getDashDirection(): Vector3
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and hum.MoveDirection.Magnitude > 0.1 then
		return hum.MoveDirection.Unit
	end
	if root then
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			return flat.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

-- Initialize HUD and bind callbacks
local hud = HudController.Create({
	OnLight = function()
		combatActionEvent:FireServer("Light")
	end,
	OnHeavy = function()
		combatActionEvent:FireServer("Heavy")
	end,
	OnDash = function()
		combatActionEvent:FireServer("Dash", getDashDirection())
	end,
	OnBlockStart = function()
		if not isHoldingBlock then
			isHoldingBlock = true
			combatActionEvent:FireServer("BlockStart")
		end
	end,
	OnBlockEnd = function()
		if isHoldingBlock then
			isHoldingBlock = false
			combatActionEvent:FireServer("BlockEnd")
		end
	end,
	OnSelectClass = function(classId: string)
		combatActionEvent:FireServer("SelectClass", classId)
	end,
})

-- Keyboard & Mouse Input
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		combatActionEvent:FireServer("Light")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		combatActionEvent:FireServer("Heavy")
	elseif input.KeyCode == Enum.KeyCode.E then
		combatActionEvent:FireServer("Light")
	elseif input.KeyCode == Enum.KeyCode.R then
		combatActionEvent:FireServer("Heavy")
	elseif input.KeyCode == Enum.KeyCode.Q then
		combatActionEvent:FireServer("Dash", getDashDirection())
	elseif input.KeyCode == Enum.KeyCode.F then
		if not isHoldingBlock then
			isHoldingBlock = true
			combatActionEvent:FireServer("BlockStart")
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.F then
		if isHoldingBlock then
			isHoldingBlock = false
			combatActionEvent:FireServer("BlockEnd")
		end
	end
end)

-- Procedural arm/sword swing animation via Motor6D (works on R15 & R6)
local function findRightShoulder(character: Model): Motor6D?
	local rUpper = character:FindFirstChild("RightUpperArm")
	if rUpper then
		local m = rUpper:FindFirstChild("RightShoulder")
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	local torso = character:FindFirstChild("Torso")
	if torso then
		local m = torso:FindFirstChild("Right Shoulder")
		if m and m:IsA("Motor6D") then
			return m
		end
	end
	return nil
end

local function animateSwing(character: Model, isHeavy: boolean, comboStep: number)
	WeaponBuilder.SetTrailEnabled(character, true)
	task.delay(if isHeavy then 0.34 else 0.24, function()
		if character.Parent then
			WeaponBuilder.SetTrailEnabled(character, false)
		end
	end)

	local shoulder = findRightShoulder(character)
	if not shoulder then
		return
	end

	local startRot: CFrame
	local endRot: CFrame
	if isHeavy then
		startRot = CFrame.Angles(math.rad(145), math.rad(15), math.rad(-25))
		endRot = CFrame.Angles(math.rad(18), math.rad(-55), math.rad(25))
	elseif comboStep == 1 then
		startRot = CFrame.Angles(math.rad(85), math.rad(45), math.rad(-35))
		endRot = CFrame.Angles(math.rad(25), math.rad(-65), math.rad(40))
	elseif comboStep == 2 then
		startRot = CFrame.Angles(math.rad(75), math.rad(-60), math.rad(40))
		endRot = CFrame.Angles(math.rad(30), math.rad(65), math.rad(-35))
	else
		startRot = CFrame.Angles(math.rad(130), math.rad(0), math.rad(0))
		endRot = CFrame.Angles(math.rad(10), math.rad(0), math.rad(0))
	end

	local dur = if isHeavy then 0.24 else 0.16
	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not shoulder.Parent then
			conn:Disconnect()
			return
		end
		local elapsed = os.clock() - startTime
		if elapsed >= dur then
			shoulder.Transform = CFrame.identity
			conn:Disconnect()
			return
		end
		local t = elapsed / dur
		-- Ease-out curve for crisp sword snap
		local eased = 1 - (1 - t) * (1 - t)
		shoulder.Transform = startRot:Lerp(endRot, eased)
	end)
end

-- 3D sweeping neon slash arc (no external textures needed)
local function spawnSlashArc(character: Model, color: Color3, isHeavy: boolean, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local arc = Instance.new("Part")
	arc.Name = "SlashArc"
	arc.Anchored = true
	arc.CanCollide = false
	arc.CanQuery = false
	arc.CastShadow = false
	arc.Material = Enum.Material.Neon
	arc.Color = color
	arc.Transparency = 0.2

	local radius = if isHeavy then 10.5 elseif comboStep == 3 then 9.2 else 7.6
	-- Cylinder mesh axis is along X, so thin thickness goes in X and flat disc lies in YZ.
	arc.Size = Vector3.new(0.28, radius, radius * 0.65)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = arc

	local tilt = if isHeavy then 0 elseif comboStep == 1 then 26 elseif comboStep == 2 then -26 else 8
	local baseCF = root.CFrame * CFrame.new(0, 0.6, -2.8) * CFrame.Angles(0, 0, math.rad(tilt))
	arc.CFrame = baseCF * CFrame.Angles(0, math.rad(-25), math.rad(90))
	arc.Parent = workspace

	TweenService:Create(arc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.12, radius * 1.28, radius * 0.85),
		CFrame = baseCF * CFrame.Angles(0, math.rad(35), math.rad(90)),
	}):Play()

	Debris:AddItem(arc, 0.22)
end

-- Impact spark ring & shards
local function spawnHitBurst(position: Vector3, color: Color3, big: boolean)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Ball
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(1, 1, 1)
	ring.Position = position
	ring.Parent = workspace

	local targetSize = if big then 8.5 else 4.8
	TweenService:Create(ring, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetSize, targetSize, targetSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.26)

	local count = if big then 9 else 5
	for _ = 1, count do
		local spark = Instance.new("Part")
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.Material = Enum.Material.Neon
		spark.Color = color
		spark.Size = Vector3.new(0.28, 0.28, 1.3)
		spark.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, 0)
		spark.Parent = workspace

		local dir = spark.CFrame.LookVector
		local dist = (if big then 6.5 else 4.0) + math.random() * 2.5
		TweenService:Create(spark, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(position + dir * dist) * spark.CFrame.Rotation,
			Size = Vector3.new(0.08, 0.08, 0.2),
			Transparency = 1,
		}):Play()
		Debris:AddItem(spark, 0.28)
	end
end

-- Brief white/red flash highlight on hit target
local function flashCharacter(character: Model, color: Color3)
	local hl = Instance.new("Highlight")
	hl.FillColor = color
	hl.FillTransparency = 0.18
	hl.OutlineColor = color
	hl.OutlineTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = character

	TweenService:Create(hl, TweenInfo.new(0.18), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(hl, 0.22)
end

-- Floating world-space damage & status numbers
local function spawnFloatingText(position: Vector3, text: string, color: Color3, big: boolean?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	local jitter = Vector3.new((math.random() - 0.5) * 1.8, 1.4, (math.random() - 0.5) * 1.8)
	anchor.Position = position + jitter
	anchor.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 170, 0, 44)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = if big then 26 else 19
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = bb

	TweenService:Create(anchor, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, 3.6, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(anchor, 0.72)
end

-- VFX Remote listener
combatFxEvent.OnClientEvent:Connect(function(data: { [string]: any })
	local fxType = data.Type

	if fxType == "Swing" then
		local char = data.Character :: Model?
		if char and char.Parent then
			animateSwing(char, data.IsHeavy == true, data.ComboStep or 1)
			spawnSlashArc(char, data.Color or Color3.fromRGB(0, 225, 255), data.IsHeavy == true, data.ComboStep or 1)
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				playLocalSound(
					if data.IsHeavy then "rbxasset://sounds/swordlunge.wav" else "rbxasset://sounds/swordslash.wav",
					root.Position,
					if data.IsHeavy then 0.5 else 0.35,
					if data.IsHeavy then 0.85 else (0.95 + math.random() * 0.2)
				)
			end
		end

	elseif fxType == "HeavyCharge" then
		local char = data.Character :: Model?
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Ball
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.Material = Enum.Material.ForceField
			ring.Color = data.Color or Color3.fromRGB(251, 191, 36)
			ring.Size = Vector3.new(9, 9, 9)
			ring.CFrame = root.CFrame
			ring.Parent = workspace
			TweenService:Create(ring, TweenInfo.new(data.Duration or 0.24), {
				Size = Vector3.new(2, 2, 2),
				Transparency = 0.85,
			}):Play()
			Debris:AddItem(ring, (data.Duration or 0.24) + 0.05)
		end

	elseif fxType == "Hit" then
		local pos = data.Position :: Vector3
		local big = data.Big == true
		local color = data.Color or Color3.fromRGB(255, 255, 255)
		spawnHitBurst(pos, color, big)

		if data.Target and data.Target:IsA("Model") then
			flashCharacter(data.Target, color)
		end

		local text = if data.Tag
			then (data.Tag .. "  -" .. tostring(data.Damage))
			else ("-" .. tostring(data.Damage) .. (if big then "!" else ""))
		spawnFloatingText(pos, text, color, big)
		playLocalSound("rbxasset://sounds/hit.wav", pos, if big then 0.55 else 0.36, if big then 0.82 else 1.05)

		-- Screen shake if local player hit or got hit
		local myChar = localPlayer.Character
		if data.Target == myChar then
			shakePower = math.max(shakePower, if big then 2.6 else 1.2)
		elseif data.Attacker == myChar then
			shakePower = math.max(shakePower, if big then 1.5 else 0.55)
			if big then
				kickFov(75, 0.08)
			end
		end

	elseif fxType == "FloatingText" then
		spawnFloatingText(data.Position, data.Text, data.Color or Color3.fromRGB(255, 255, 255), false)

	elseif fxType == "Dash" then
		local char = data.Character :: Model?
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			spawnHitBurst(root.Position, data.Color or Color3.fromRGB(168, 85, 247), false)
			if char == localPlayer.Character then
				kickFov(81, 0.14)
				playLocalSound("rbxasset://sounds/swordlunge.wav", nil, 0.28, 1.45)
			end
		end

	elseif fxType == "JumpPad" then
		spawnHitBurst(data.Position, Color3.fromRGB(0, 255, 200), true)

	elseif fxType == "KillFeed" then
		hud.AddKillFeed(data.Killer, data.Victim, data.StreakText, data.KillerColor)
	end
end)

-- HUD Remote listener
hudStateEvent.OnClientEvent:Connect(function(data: { [string]: any })
	if data.Type == "Stats" then
		hud.UpdateStats(data)
	elseif data.Type == "Mode" then
		hud.UpdateMode(data.Mode, data.PlayerCount)
	elseif data.Type == "Banner" then
		hud.ShowBanner(data.Title, data.Subtitle, data.Color)
	end
end)
]])

print('[Blade Arena] Installed successfully! Click Play to fight!')