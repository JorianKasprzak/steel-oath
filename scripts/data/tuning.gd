class_name Tuning
extends Resource

# Defaults are -1 so ResourceSaver writes every tuned value, including zeros.
@export var max_health: float = -1.0
@export var max_stamina: float = -1.0
@export var max_posture: float = -1.0
@export var stamina_regen: float = -1.0
@export var stamina_regen_delay: float = -1.0
@export var posture_regen: float = -1.0
@export var posture_regen_delay: float = -1.0
@export var posture_break_reset: float = -1.0
@export var posture_break_knockdown: float = -1.0

@export var dodge_cost: float = -1.0
@export var dodge_duration: float = -1.0
@export var dodge_iframes: float = -1.0
@export var dodge_distance: float = -1.0

@export var deflect_window: float = -1.0
@export var deflect_stamina_cost: float = -1.0
@export var deflect_posture_damage: float = -1.0
@export var deflect_stagger: float = -1.0
@export var guard_break_stagger: float = -1.0

@export var block_move_mult: float = -1.0
@export var chip_light: float = -1.0
@export var chip_heavy: float = -1.0

@export var swap_cooldown: float = -1.0
@export var swap_lock: float = -1.0

@export var breakaway_cost: float = -1.0
@export var breakaway_lockout: float = -1.0
@export var breakaway_immunity: float = -1.0

@export var cc_dr_multipliers: PackedFloat32Array = PackedFloat32Array()
@export var cc_immunity_duration: float = -1.0
@export var cc_dr_reset: float = -1.0

@export var walk_speed: float = -1.0
@export var sprint_speed: float = -1.0
@export var sprint_stamina_per_sec: float = -1.0
@export var tap_window: float = -1.0
@export var heavy_hyper_armor_at: float = -1.0
@export var ads_move_mult: float = -1.0
@export var bow_stamina: float = -1.0

@export var head_height: float = -1.0
@export var head_radius: float = -1.0
@export var body_bottom: float = -1.0
@export var body_height: float = -1.0
@export var body_radius: float = -1.0
@export var muzzle_height: float = -1.0
@export var gravity: float = -1.0

@export var round_time: float = -1.0
@export var rounds_to_win: int = 0
@export var countdown: float = -1.0
@export var round_end_pause: float = -1.0

@export var hitstop_hit: float = -1.0
@export var hitstop_heavy: float = -1.0
@export var hitstop_deflect: float = -1.0
@export var hitstop_headshot: float = -1.0
