class_name InfusionState
extends RefCounted
signal changed(remaining: float)
var remaining: float = 0.0
var nature: Nature
var definition: InfusionDef

func is_active() -> bool:
	return remaining > 0.0 and nature != null and definition != null

func activate(p_nature: Nature, config: InfusionDef) -> bool:
	if p_nature == null or config == null or not config.is_valid():
		return false
	nature = p_nature
	definition = config
	remaining = config.duration
	changed.emit(remaining)
	return true

func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or remaining <= 0.0:
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		nature = null
		definition = null
	changed.emit(remaining)

func clear() -> void:
	remaining = 0.0
	nature = null
	definition = null
	changed.emit(remaining)
