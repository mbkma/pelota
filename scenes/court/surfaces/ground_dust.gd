## The dust a ball and a sliding shoe kick up on a clay court, and the bits of grass on a lawn:
## single particles, sent out where something happens. Its color is the surface's (see
## CourtSurface).
class_name GroundDust
extends GPUParticles3D

const EMIT_FLAGS: int = EMIT_FLAG_POSITION | EMIT_FLAG_VELOCITY
## Particles of a hard bounce and of a slide, for each m/s of it
@export_range(0.0, 5.0, 0.1) var bounce_particles: float = 1.1
@export_range(0.0, 5.0, 0.1) var slide_particles: float = 3.0
@export_range(1, 60) var most_particles: int = 22


## A ball landed at `at` with the velocity `impact`.
func puff_bounce(at: Vector3, impact: Vector3) -> void:
	var speed: float = impact.length()
	_puff(at, Vector3(impact.x, 0.0, impact.z) * 0.07, 0.9, roundi(speed * bounce_particles))


## A shoe slides at `at` with the player's `velocity`.
func puff_slide(at: Vector3, velocity: Vector3) -> void:
	_puff(at, velocity * 0.35, 0.6, roundi(velocity.length() * slide_particles))


func _puff(at: Vector3, drift: Vector3, rise: float, count: int) -> void:
	var color: Color = CourtSurface.current.dust_color
	if color.a <= 0.0:
		return
	(process_material as ParticleProcessMaterial).color = color
	for i in mini(count, most_particles):
		var angle: float = randf() * TAU
		var spread := Vector3(cos(angle), 0.0, sin(angle)) * randf()
		var velocity: Vector3 = drift * randf_range(0.3, 1.2) + spread * 0.5
		velocity.y = rise * randf_range(0.2, 1.0)
		var place := Transform3D(Basis(), at + spread * 0.05 + Vector3.UP * 0.02)
		emit_particle(place, velocity, Color.WHITE, Color.WHITE, EMIT_FLAGS)
