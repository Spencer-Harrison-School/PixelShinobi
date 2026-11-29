class_name MusicIntensity
extends RefCounted
## Pure-logic adaptive intensity model for multi-stem combat music.
## No nodes or scene-tree dependencies; covered directly by GUT unit tests.

var calm_floor: float = 0.08
var combat_base: float = 0.30
var wave_step: float = 0.12
var enemy_pressure_max: float = 0.16
var enemy_pressure_cap_count: float = 8.0
var hit_boost: float = 0.10
var heavy_hit_boost: float = 0.16
var cast_boost: float = 0.18
var momentum_cap: float = 0.36
var momentum_decay_per_sec: float = 0.085
var infusion_bonus: float = 0.20
var low_health_threshold: float = 0.35
var low_health_bonus: float = 0.18
var rise_speed: float = 1.6
var fall_speed: float = 0.55
var twin_weave_mid_stem_duck: float = 0.18

var intensity: float = 0.08
var target_intensity: float = 0.08
var momentum: float = 0.0
var combat_active: bool = false
var wave_index: int = 0
var living_enemies: int = 0
var infusion_active: bool = false
var health_ratio: float = 1.0
var twin_weaving: bool = false
var dead: bool = false


func reset() -> void:
	intensity = calm_floor
	target_intensity = calm_floor
	momentum = 0.0
	combat_active = false
	wave_index = 0
	living_enemies = 0
	infusion_active = false
	health_ratio = 1.0
	twin_weaving = false
	dead = false


func set_encounter(active: bool, wave: int, enemies: int) -> void:
	combat_active = active
	wave_index = maxi(0, wave)
	living_enemies = maxi(0, enemies)
	_recompute_target()


func on_room_cleared() -> void:
	combat_active = false
	living_enemies = 0
	momentum = minf(momentum, 0.12)
	_recompute_target()


func on_hit(heavy: bool = false) -> void:
	if dead:
		return
	var gain: float = heavy_hit_boost if heavy else hit_boost
	momentum = clampf(momentum + gain, 0.0, momentum_cap)
	_recompute_target()


func on_cast() -> void:
	if dead:
		return
	momentum = clampf(momentum + cast_boost, 0.0, momentum_cap)
	_recompute_target()


func set_infusion_active(active: bool) -> void:
	infusion_active = active
	_recompute_target()


func set_health_ratio(ratio: float) -> void:
	if not is_finite(ratio):
		return
	health_ratio = clampf(ratio, 0.0, 1.0)
	_recompute_target()


func set_twin_weaving(active: bool) -> void:
	twin_weaving = active


func set_dead(is_dead: bool) -> void:
	dead = is_dead
	if dead:
		momentum = 0.0
	_recompute_target()


func advance(delta: float) -> float:
	if not is_finite(delta) or delta <= 0.0:
		return intensity
	momentum = maxf(0.0, momentum - momentum_decay_per_sec * delta)
	_recompute_target()
	var rate: float = rise_speed if target_intensity >= intensity else fall_speed
	intensity = move_toward(intensity, target_intensity, rate * delta)
	return intensity


func stem_linear_gain(index: int, threshold: float, full_at: float) -> float:
	if dead:
		return 0.0
	var weight: float
	if full_at <= threshold:
		weight = 1.0 if intensity >= threshold else 0.0
	else:
		weight = clampf((intensity - threshold) / (full_at - threshold), 0.0, 1.0)
	# Smoothstep curve avoids abrupt volume steps.
	weight = weight * weight * (3.0 - 2.0 * weight)
	# During Twin Weave, pull back mid percussion/chops (indices 1..3) for dramatic ma
	# while keeping Stem 0 (pulse) and Stem 4 (shakuhachi/o-daiko breath) audible.
	if twin_weaving and index >= 1 and index <= 3:
		weight *= clampf(twin_weave_mid_stem_duck, 0.0, 1.0)
	return weight


func _recompute_target() -> void:
	if dead:
		target_intensity = 0.0
		return
	var base: float = calm_floor
	if combat_active:
		var enemy_factor: float = clampf(float(living_enemies) / maxf(enemy_pressure_cap_count, 1.0), 0.0, 1.0)
		base = combat_base + float(wave_index) * wave_step + enemy_factor * enemy_pressure_max
	var total: float = base + momentum
	if infusion_active:
		total += infusion_bonus
	if combat_active and health_ratio < low_health_threshold and low_health_threshold > 0.0:
		var urgency: float = 1.0 - (health_ratio / low_health_threshold)
		total += low_health_bonus * urgency
	target_intensity = clampf(total, 0.0, 1.0)
