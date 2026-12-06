class_name WeaponData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var role: String = ""
## melee or bow
@export var kind: String = ""
@export var can_block: bool = false
@export var light_ids: PackedStringArray = PackedStringArray()
@export var heavy_id: String = ""
@export var ability_ids: PackedStringArray = PackedStringArray()
@export var max_combo: int = 0
@export var shot_recovery: float = 0.0
@export var base_damage: float = 0.0
@export var hip_max_time: float = 0.0
@export var short_max_time: float = 0.0
@export var hip_mult: float = 0.0
@export var short_mult: float = 0.0
@export var full_mult: float = 0.0
@export var hip_speed: float = 0.0
@export var short_speed: float = 0.0
@export var full_speed: float = 0.0
@export var hip_spread_deg: float = 0.0
@export var ads_spread_deg: float = 0.0
@export var headshot_mult: float = 0.0
@export var arrow_block_drain: float = 0.0
@export var arrow_posture: float = 0.0
@export var arrow_hitstun: float = 0.0
@export var arrow_lifetime: float = 0.0
