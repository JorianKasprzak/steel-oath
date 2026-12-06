class_name DrawMath
extends RefCounted

## Bow draw tiers. Times and multipliers live on WeaponData.

static func tier(weapon: WeaponData, hold: float) -> Dictionary:
	if hold < weapon.hip_max_time:
		return {"name": "hip", "mult": weapon.hip_mult, "speed": weapon.hip_speed}
	if hold < weapon.short_max_time:
		return {"name": "short", "mult": weapon.short_mult, "speed": weapon.short_speed}
	return {"name": "full", "mult": weapon.full_mult, "speed": weapon.full_speed}

static func damage(weapon: WeaponData, hold: float, headshot: bool) -> float:
	var mult: float = tier(weapon, hold)["mult"]
	var amount: float = weapon.base_damage * mult
	if headshot:
		amount *= weapon.headshot_mult
	return amount
