--[[
	Weapon definitions: type, damage, lifetime (hits), spawn rarity, UI image.
	Types: Melee, Throwable, Bomb, Gun
]]

local WeaponData = {}

WeaponData.Weapons = {
	Fists = {
		Name = "Fists",
		Type = "Melee",
		Damage = 10,
		Lifetime = 999,
		Rarity = 0,
		ImageId = nil,
	},
}

function WeaponData.Get(weaponId: string): WeaponEntry?
	return WeaponData.Weapons[weaponId]
end

function WeaponData.GetDefaultMeleeId(): string
	return "Fists"
end

function WeaponData.GetByType(weaponType: WeaponType): { WeaponEntry }
	local list = {}
	for _, entry in WeaponData.Weapons do
		if entry.Type == weaponType then
			table.insert(list, entry)
		end
	end
	return list
end

return WeaponData
