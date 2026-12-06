class_name ProjectileSim
extends RefCounted

var owner: int = 0
var origin: Vector3 = Vector3.ZERO
var prev: Vector3 = Vector3.ZERO
var pos: Vector3 = Vector3.ZERO
var initial_velocity: Vector3 = Vector3.ZERO
var gravity: float = 9.8
var age: float = 0.0
var lifetime: float = 2.6
var damage: float = 10.0
var headshot_mult: float = 1.3
var radius: float = 0.08
var unblockable: bool = false
var block_drain: float = 16.0
var posture: float = 8.0
var hitstun: float = 0.22
var heavy: bool = false
var poison_dps: float = 0.0
var poison_duration: float = 0.0
var telegraph: String = "red"
var kind: String = "arrow"
var alive: bool = true

static func from_event(e: Dictionary) -> ProjectileSim:
	var p := ProjectileSim.new()
	p.owner = int(e.get("owner", 0))
	p.origin = e.get("origin", Vector3.ZERO)
	p.pos = p.origin
	p.prev = p.origin
	p.initial_velocity = e.get("velocity", Vector3.ZERO)
	p.gravity = float(e.get("gravity", 9.8))
	p.lifetime = float(e.get("lifetime", 2.6))
	p.damage = float(e.get("damage", 10.0))
	p.headshot_mult = float(e.get("headshot_mult", 1.3))
	p.radius = float(e.get("radius", 0.08))
	p.unblockable = bool(e.get("unblockable", false))
	p.block_drain = float(e.get("block_drain", 16.0))
	p.posture = float(e.get("posture", 8.0))
	p.hitstun = float(e.get("hitstun", 0.22))
	p.heavy = bool(e.get("heavy", false))
	p.poison_dps = float(e.get("poison_dps", 0.0))
	p.poison_duration = float(e.get("poison_duration", 0.0))
	p.telegraph = str(e.get("telegraph", "red"))
	p.kind = str(e.get("kind", "arrow"))
	return p

func step(dt: float) -> void:
	age += dt
	prev = pos
	pos = ProjectileMath.position_at(origin, initial_velocity, gravity, age)
	if age >= lifetime:
		alive = false

func hit_payload(amount: float, headshot: bool) -> Dictionary:
	return {
		"damage": amount,
		"block_drain": block_drain,
		"posture": posture,
		"hitstun": hitstun,
		"unblockable": unblockable,
		"heavy": heavy,
		"root": 0.0,
		"slow_pct": 0.0,
		"slow_duration": 0.0,
		"stun": 0.0,
		"poison_dps": poison_dps,
		"poison_duration": poison_duration,
		"knockdown": 0.0,
		"headshot": headshot,
		"attacker": owner,
	}
