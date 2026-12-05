extends RefCounted
## Rendering only. Two static textures per species share a registration point;
## state drives their relative motion, not collision, aiming, or hit timing.
## Keys match AbyssEnemy.Kind; Boss and circuit-relay artwork stays separate.
const SKINS := {
	0: [preload("res://assets/enemies/chaser_rig.svg"), preload("res://assets/enemies/chaser_core.svg")],
	1: [preload("res://assets/enemies/shooter_rig.svg"), preload("res://assets/enemies/shooter_core.svg")],
	2: [preload("res://assets/enemies/tank_rig.svg"), preload("res://assets/enemies/tank_core.svg")],
	4: [preload("res://assets/enemies/shield_rig.svg"), preload("res://assets/enemies/shield_core.svg")],
	5: [preload("res://assets/enemies/charger_rig.svg"), preload("res://assets/enemies/charger_core.svg")],
	6: [preload("res://assets/enemies/mender_rig.svg"), preload("res://assets/enemies/mender_core.svg")],
	8: [preload("res://assets/enemies/lurker_rig.svg"), preload("res://assets/enemies/lurker_core.svg")],
	9: [preload("res://assets/enemies/nest_rig.svg"), preload("res://assets/enemies/nest_core.svg")],
	10: [preload("res://assets/enemies/split_rig.svg"), preload("res://assets/enemies/split_core.svg")],
	11: [preload("res://assets/enemies/sniper_rig.svg"), preload("res://assets/enemies/sniper_core.svg")],
	12: [preload("res://assets/enemies/jammer_rig.svg"), preload("res://assets/enemies/jammer_core.svg")],
	13: [preload("res://assets/enemies/turret_rig.svg"), preload("res://assets/enemies/turret_core.svg")],
	17: [preload("res://assets/enemies/sweeper_rig.svg"), preload("res://assets/enemies/sweeper_core.svg")],
	18: [preload("res://assets/enemies/bloom_rig.svg"), preload("res://assets/enemies/bloom_core.svg")],
	19: [preload("res://assets/enemies/weaver_rig.svg"), preload("res://assets/enemies/weaver_core.svg")],
	20: [preload("res://assets/enemies/escort_hunter_rig.svg"), preload("res://assets/enemies/escort_hunter_core.svg")],
	22: [preload("res://assets/enemies/quake_beetle_rig.svg"), preload("res://assets/enemies/quake_beetle_core.svg")],
	23: [preload("res://assets/enemies/cross_crystal_rig.svg"), preload("res://assets/enemies/cross_crystal_core.svg")],
}
# Keep distinctive wide silhouettes within roughly the same gameplay footprint.
# Visual scales track the existing collision radii (26 + radius × 1.35,
# rounded); collision shapes are owned by Enemy, not this renderer.
const SIZE := {0:40.0, 1:41.0, 2:45.0, 4:42.0, 5:41.0, 6:40.0, 8:38.0, 9:46.0,
	10:45.0, 11:40.0, 12:41.0, 13:44.0, 17:45.0, 18:48.0, 19:44.0, 20:42.0, 22:44.0, 23:44.0}

static func paint(canvas: Node2D, kind: int, angle: float, phase: float, stride: float, action: float, hurt: bool, alternate: bool, impact: Transform2D = Transform2D.IDENTITY, hit_tint: Color = Color.WHITE) -> void:
	var textures: Array = SKINS[kind]
	var facing := 0.0 if kind in [9, 18, 23] else angle
	var rig_facing := 0.0 if kind in [9, 13, 18, 23] else facing
	var body_offset := Vector2.ZERO
	var rig_offset := Vector2.ZERO
	var rig_scale := Vector2.ONE
	var body_scale := Vector2.ONE
	var beat := sin(phase)
	# For real attacks action comes from current telegraph / active state.
	# Some rigs rotate (scanners); others spread (petals/claws) or brace.
	match kind:
		0: # Alternating spider gait.
			rig_facing += sin(phase * 3.2) * 0.145 * stride
			rig_scale.y += sin(phase * 5.4) * 0.08 * stride
			body_offset.x = sin(phase * 3.2) * stride * 0.7
		1: # Mortar tube recoils, asymmetrical foundation holds position.
			body_offset.x = -action * 4.0
			rig_scale.y += beat * 0.11
		2: # Armored shoulders grind laterally as it walks.
			rig_offset.y = sin(phase * 2) * 1.55 * stride
			body_offset.x = -cos(phase * 2) * 0.7 * stride
		4: # Turn the bulkhead out when the guard is broken.
			facing += 0.38 if alternate else 0.0
			body_scale.y = 0.86 if alternate else 1.0
			rig_facing += sin(phase * 2) * 0.10 * stride
		5: # Crouch into the charge and then stretch.
			rig_scale.y = 1.0 - action * 0.26 + beat * 0.07 * stride
			body_scale.x = 1.0 + action * 0.14
		6: # Soft gills flare when the heal pulse goes out.
			rig_scale = Vector2(1.0 + beat * 0.07, 1.0 + beat * 0.14 + action * 0.23)
		8: # Coiled tail opens as the lurker springs.
			rig_facing -= action * 0.48 + beat * (0.16 if alternate else 0.04)
			body_offset.x = action * 2.65
		9: # Rooted brood nest swells, then the emptied clutch shrinks.
			rig_scale *= 1.0 + beat * 0.06
			body_scale *= (0.87 if alternate else 1.0) + beat * 0.05 + action * 0.09
		10: # The two broken plates flex around their lit fracture.
			body_scale.y += beat * 0.09 + action * 0.14
			rig_offset.y = sin(phase * 1.8) * stride * 1.1
		11: # The long needle chassis steadies as it lines up the shot.
			rig_facing += beat * 0.12 * (1.0 - action)
			body_offset.x = -2.45 * action
		12: # Several-beat directional scan rather than a footstep.
			facing += beat * 0.14
			rig_facing -= beat * 0.30 + action * 0.26
		13: # Base locked to ground, only the twin-gun head tracks.
			body_offset.x = -2.6 * action
		17: # The empty crescent visibly winds for its moving beam.
			facing += beat * (0.04 + action * 0.08)
			body_scale.y += action * 0.16
		18: # Distinct petals contract and open around the three pods.
			rig_facing += beat * 0.13 + action * 0.27
			rig_scale *= 0.95 + beat * 0.09 + action * 0.15
		19: # The loom's two rails spread for line barrages.
			rig_scale.y += action * 0.22 + beat * 0.075
			body_offset.x = -action * 1.5
		20: # Fold wings close into a dive, then open on recovery.
			rig_scale.y = 1.0 + sin(phase * 2.9) * 0.13 - action * 0.41
			body_offset.x = action * 2.8
		22: # Its heavy lateral claws lift and slam in place.
			rig_scale = Vector2(1.0 - action * 0.08, 1.0 + action * 0.22 + beat * 0.08 * stride)
			rig_facing += sin(phase * 2) * 0.07 * stride
		23: # Keep the four arms aligned to the room; only the center turns.
			facing = phase * 0.56
			rig_scale *= 1.0 + action * 0.14
	var rect := Rect2(Vector2.ONE * SIZE[kind] * -0.5, Vector2.ONE * SIZE[kind])
	var flash := hit_tint * (Color(1.10, 1.10, 1.10) if hurt else Color.WHITE)
	if kind == 8 and not alternate and action == 0.0:
		flash *= Color(0.78,0.81,0.89)
	canvas.draw_set_transform_matrix(impact * Transform2D(rig_facing, rig_scale, 0.0, rig_offset.rotated(rig_facing)))
	canvas.draw_texture_rect(textures[0], rect, false, flash)
	canvas.draw_set_transform_matrix(impact * Transform2D(facing, body_scale, 0.0, body_offset.rotated(facing)))
	canvas.draw_texture_rect(textures[1], rect, false, flash)
	# Attack warnings and health bars are drawn by the actor in world alignment.
	canvas.draw_set_transform(Vector2.ZERO)
