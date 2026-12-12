--[[
	ShopService
	- Chip purchases of cosmetics (with the daily featured discount)
	- Equipping owned cosmetics
	- Robux: chip bundles and Robux-exclusive cosmetics, both sold as
	  Developer Products and granted in ProcessReceipt (idempotent).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ShopCatalog = require(Shared.ShopCatalog)

local PlayerData = require(script.Parent.PlayerData)

local ShopService = {}

-- Fired after a cosmetic change so seated players update at their table.
ShopService.OnEquip = nil :: ((Player) -> ())?

function ShopService.Buy(player: Player, itemId: string)
	local data = PlayerData.Get(player)
	local item = ShopCatalog.Get(itemId)
	if not data or not item then
		return { Ok = false, Error = "Item not found." }
	end
	if data.Owned[itemId] then
		return { Ok = false, Error = "You already own this." }
	end
	if item.Exclusive then
		return ShopService.PromptExclusive(player, itemId)
	end
	local price = ShopCatalog.GetPrice(itemId, ShopCatalog.GetFeatured(ShopCatalog.DayNumber()))
	if not PlayerData.SpendChips(player, price) then
		return { Ok = false, Error = string.format("You need %s more chips.", Format.Commas(price - data.Chips)) }
	end
	data.Owned[itemId] = true
	data.Stats.ItemsBought += 1
	PlayerData.MarkDirty(player)
	PlayerData.Push(player)
	return { Ok = true, Item = itemId }
end

function ShopService.Equip(player: Player, itemId: string)
	local data = PlayerData.Get(player)
	local item = ShopCatalog.Get(itemId)
	if not data or not item then
		return { Ok = false, Error = "Item not found." }
	end
	if not data.Owned[itemId] then
		return { Ok = false, Error = "You don't own this yet." }
	end
	if item.Category == "Emote" then
		return { Ok = false, Error = "Emotes are always available at the table." }
	end
	data.Equipped[item.Category] = itemId
	PlayerData.MarkDirty(player)
	PlayerData.Push(player)
	if ShopService.OnEquip then
		ShopService.OnEquip(player)
	end
	return { Ok = true }
end

-- ===================================================================
-- Robux
-- ===================================================================
function ShopService.PromptExclusive(player: Player, itemId: string)
	local item = ShopCatalog.Get(itemId)
	local data = PlayerData.Get(player)
	if not item or not item.Exclusive or not data then
		return { Ok = false, Error = "Item not found." }
	end
	if data.Owned[itemId] then
		return { Ok = false, Error = "You already own this." }
	end
	if not item.ProductId or item.ProductId == 0 then
		return { Ok = false, Error = "This exclusive isn't on sale yet." }
	end
	MarketplaceService:PromptProductPurchase(player, item.ProductId)
	return { Ok = true, Prompted = true }
end

function ShopService.PromptBundle(player: Player, index: number)
	local bundle = Config.ChipBundles[tonumber(index) or 0]
	if not bundle then
		return { Ok = false, Error = "Bundle not found." }
	end
	if bundle.ProductId == 0 then
		return { Ok = false, Error = "This bundle isn't on sale yet." }
	end
	MarketplaceService:PromptProductPurchase(player, bundle.ProductId)
	return { Ok = true, Prompted = true }
end

local function bundleFor(productId: number)
	for _, b in Config.ChipBundles do
		if b.ProductId ~= 0 and b.ProductId == productId then
			return b
		end
	end
	return nil
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = PlayerData.WaitFor(player, 15)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if data.PurchaseIds[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local bundle = bundleFor(receipt.ProductId)
	local exclusive = ShopCatalog.GetByProductId(receipt.ProductId)
	if bundle then
		PlayerData.AddChips(player, bundle.Chips, "robux bundle")
		PlayerData.Notify(player, string.format("+%s chips! Thanks for your support.", Format.Commas(bundle.Chips)), "success")
	elseif exclusive then
		if data.Owned[exclusive.Id] then
			-- Already owned (bought twice somehow) - compensate with chips.
			PlayerData.AddChips(player, exclusive.RobuxPrice * 200, "duplicate exclusive")
			PlayerData.Notify(player, "You already owned that, so we added chips instead.", "info")
		else
			data.Owned[exclusive.Id] = true
			data.Equipped[exclusive.Category] = exclusive.Id
			data.Stats.ItemsBought += 1
			PlayerData.Notify(player, string.format("Unlocked exclusive %s! It's now equipped.", exclusive.Name), "success")
			if ShopService.OnEquip then
				ShopService.OnEquip(player)
			end
		end
	else
		warn("[ShopService] Unknown product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	data.PurchaseIds[receipt.PurchaseId] = os.time()
	-- keep the receipt log bounded
	local count = 0
	for _ in data.PurchaseIds do
		count += 1
	end
	if count > 200 then
		local oldestId, oldestTime = nil, math.huge
		for id, t in data.PurchaseIds do
			if t < oldestTime then
				oldestId, oldestTime = id, t
			end
		end
		if oldestId then
			data.PurchaseIds[oldestId] = nil
		end
	end
	PlayerData.MarkDirty(player)
	PlayerData.Save(player)
	PlayerData.Push(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function ShopService.Start()
	MarketplaceService.ProcessReceipt = processReceipt
end

return ShopService
