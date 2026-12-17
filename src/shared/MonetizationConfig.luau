--!strict
-- Centralized ethical Monetization & 7-Day Daily Rewards configuration (Slice 6).
-- Placeholder IDs = 0 until owner creates Game Passes & Developer Products in Creator Dashboard.

export type GamePassDef = {
	Key: string,
	Name: string,
	PassId: number,
	PriceRobux: number,
	Tagline: string,
	Perks: { string },
	AccentColor: Color3,
}

export type DevProductDef = {
	Key: string,
	Name: string,
	ProductId: number,
	PriceRobux: number,
	Kind: "CashBundle" | "ServerBreach" | "StarterPack",
	CashAmount: number?,
	UnlockToyId: string?,
	Tagline: string,
	AccentColor: Color3,
}

export type DailyRewardTier = {
	Day: number,
	Cash: number,
	Title: string,
	BonusNote: string?,
}

local MonetizationConfig = {}

MonetizationConfig.VipCashMultiplier = 2
MonetizationConfig.ExtraContraptionBudgetBonus = 16
MonetizationConfig.ReceiptStoreName = "RagdollCity_Receipts_v1"

-- Daily reward timing: 24h claim cadence + 1 forgiven missed day (72h total grace window)
MonetizationConfig.Daily = table.freeze({
	ClaimCooldownSec = 86400,
	MaxStreakWindowWithGraceSec = 86400 * 3,
	NormalWindowSec = 86400 * 2,
	Ladder = table.freeze({
		table.freeze({ Day = 1, Cash = 100, Title = "Welcome Stipend", BonusNote = nil }),
		table.freeze({ Day = 2, Cash = 175, Title = "Street Chaos Pay", BonusNote = nil }),
		table.freeze({ Day = 3, Cash = 250, Title = "Lab Technician", BonusNote = nil }),
		table.freeze({ Day = 4, Cash = 350, Title = "Physics Menace", BonusNote = nil }),
		table.freeze({ Day = 5, Cash = 450, Title = "Stunt Veteran", BonusNote = nil }),
		table.freeze({ Day = 6, Cash = 600, Title = "Bio-Lab Chief", BonusNote = nil }),
		table.freeze({ Day = 7, Cash = 1000, Title = "7-Day Jackpot!", BonusNote = "+Bonus Crate Trial" }),
	}),
})

MonetizationConfig.PassOrder = table.freeze({
	"VipLab2x",
	"DirectorPowers",
	"ChaosArsenal",
	"ExtraBudget",
})

-- Fill in PassId from Creator Dashboard -> Monetization -> Passes before publishing.
MonetizationConfig.Passes = table.freeze({
	VipLab2x = table.freeze({
		Key = "VipLab2x",
		Name = "VIP Lab & 2x Cash",
		PassId = 0,
		PriceRobux = 199,
		Tagline = "Permanent 2x Cash on stunts, crates & events + VIP status",
		Perks = table.freeze({
			"2x Cash from stunts & challenges",
			"2x Cash from Blueprint Crates",
			"Golden VIP Lab status badge",
		}),
		AccentColor = Color3.fromRGB(255, 204, 62),
	}),
	DirectorPowers = table.freeze({
		Key = "DirectorPowers",
		Name = "Director Powers",
		PassId = 0,
		PriceRobux = 299,
		Tagline = "Unlimited personal Slow-Mo, boosted X-Ray Cam & instant Breach trigger",
		Perks = table.freeze({
			"Zero-cooldown Slow-Mo toggle",
			"Enhanced X-Ray Bone-Crack Cam",
			"Trigger City Breaches anytime",
		}),
		AccentColor = Color3.fromRGB(68, 224, 255),
	}),
	ChaosArsenal = table.freeze({
		Key = "ChaosArsenal",
		Name = "Chaos Arsenal Pack",
		PassId = 0,
		PriceRobux = 349,
		Tagline = "Instant unlock of all high-tier toys (free players still earn & crate-trial all toys)",
		Perks = table.freeze({
			"Instantly unlocks all 21 toys",
			"Skip cash unlock wait times",
			"100% fair: all toys remain earnable free",
		}),
		AccentColor = Color3.fromRGB(255, 118, 68),
	}),
	ExtraBudget = table.freeze({
		Key = "ExtraBudget",
		Name = "Extra Contraption Budget",
		PassId = 0,
		PriceRobux = 149,
		Tagline = "+16 extra snap-together contraption parts (40 total per build)",
		Perks = table.freeze({
			"Raises trap cap from 24 to 40",
			"Build massive chain-reaction traps",
			"Works across all 5 preset slots",
		}),
		AccentColor = Color3.fromRGB(84, 226, 138),
	}),
})

MonetizationConfig.DevProductOrder = table.freeze({
	"StarterPack",
	"CashSmall",
	"CashMedium",
	"TriggerBreach",
})

-- Fill in ProductId from Creator Dashboard -> Monetization -> Developer Products before publishing.
MonetizationConfig.DevProducts = table.freeze({
	StarterPack = table.freeze({
		Key = "StarterPack",
		Name = "Starter Pack",
		ProductId = 0,
		PriceRobux = 9,
		Kind = "StarterPack",
		CashAmount = 300,
		UnlockToyId = "MiniRocket",
		Tagline = "Optional starter boost: +$300 Cash + Mini Rocket unlock (all earnable free)",
		AccentColor = Color3.fromRGB(72, 206, 255),
	}),
	CashSmall = table.freeze({
		Key = "CashSmall",
		Name = "Small Cash Bundle",
		ProductId = 0,
		PriceRobux = 29,
		Kind = "CashBundle",
		CashAmount = 500,
		Tagline = "Instant +$500 Cash for toys & lab upgrades",
		AccentColor = Color3.fromRGB(64, 214, 124),
	}),
	CashMedium = table.freeze({
		Key = "CashMedium",
		Name = "Medium Cash Bundle",
		ProductId = 0,
		PriceRobux = 79,
		Kind = "CashBundle",
		CashAmount = 1500,
		Tagline = "Instant +$1,500 Cash (best bundle value)",
		AccentColor = Color3.fromRGB(48, 228, 168),
	}),
	TriggerBreach = table.freeze({
		Key = "TriggerBreach",
		Name = "Trigger Server Breach",
		ProductId = 0,
		PriceRobux = 49,
		Kind = "ServerBreach",
		CashAmount = nil,
		Tagline = "Immediately starts a City Chaos Breach for everyone in the server!",
		AccentColor = Color3.fromRGB(184, 98, 255),
	}),
})

function MonetizationConfig.FindPassById(passId: number): GamePassDef?
	if passId <= 0 then return nil end
	for _, def in MonetizationConfig.Passes :: { [string]: GamePassDef } do
		if def.PassId == passId then
			return def
		end
	end
	return nil
end

function MonetizationConfig.FindProductById(productId: number): DevProductDef?
	if productId <= 0 then return nil end
	for _, def in MonetizationConfig.DevProducts :: { [string]: DevProductDef } do
		if def.ProductId == productId then
			return def
		end
	end
	return nil
end

return table.freeze(MonetizationConfig)
