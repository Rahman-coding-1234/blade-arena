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
