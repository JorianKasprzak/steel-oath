class_name AbilityData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var blurb: String = ""
@export var cooldown: float = 0.0
@export var stamina_cost: float = 0.0
@export var startup: float = 0.0
@export var active: float = 0.0
@export var recovery: float = 0.0
## strike, dash, buff, shot, volley, hop_shot, counter
@export var kind: String = ""
@export var damage: float = 0.0
@export var range: float = 0.0
@export var arc_deg: float = 0.0
@export var block_drain: float = 0.0
@export var posture_damage: float = 0.0
@export var hitstun: float = 0.0
@export var unblockable: bool = false
@export var telegraph: String = ""
@export var dash_distance: float = 0.0
@export var iframe_time: float = 0.0
@export var slow_pct: float = 0.0
@export var slow_duration: float = 0.0
@export var root_duration: float = 0.0
@export var stun_duration: float = 0.0
@export var buff_duration: float = 0.0
@export var block_drain_mult: float = 0.0
@export var posture_regen_bonus: float = 0.0
@export var damage_buff: float = 0.0
@export var poison_dps: float = 0.0
@export var poison_duration: float = 0.0
@export var projectile_speed: float = 0.0
@export var projectile_count: int = 0
@export var aoe_radius: float = 0.0
@export var draw_multiplier: float = 0.0
@export var counter_stun: float = 0.0
@export var key_label: String = ""
