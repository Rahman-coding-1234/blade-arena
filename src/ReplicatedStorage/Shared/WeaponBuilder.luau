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
