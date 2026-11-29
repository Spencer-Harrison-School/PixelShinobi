class_name JutsuShape
extends Node3D
## Base for jutsu shape scenes. JutsuSpawner calls setup(cast) before adding the shape to the
## world. A shape implements what it physically does and gets every nature-specific behavior
## from `verbs` (NatureVerbs). It must never branch on a specific nature.

const LAYER_WORLD := 1 << 0
const LAYER_PLAYER := 1 << 1
const LAYER_ENEMIES := 1 << 2
const LAYER_PLAYER_ATTACKS := 1 << 3
const LAYER_ENEMY_ATTACKS := 1 << 4
## T-065: breakable props (crates, pots). They take hits through take_hit(hit) like enemies.
const LAYER_BREAKABLES := 1 << 5

var cast: JutsuCast
var verbs: VerbProfile
## This cast's rank stats from the JutsuDef.
var stats: JutsuRank


func setup(p_cast: JutsuCast) -> void:
	cast = p_cast
	verbs = NatureVerbs.for_cast(cast)
	stats = cast.stats()
	if stats == null:
		push_warning("%s has no ranks; using default stats" % cast.jutsu.id)
		stats = JutsuRank.new()


## The cast's aim, flattened onto the ground and normalized (forward if it's zero).
func flat_aim() -> Vector3:
	var a := Vector3(cast.aim.x, 0.0, cast.aim.z)
	return a.normalized() if a.length_squared() > 0.0001 else Vector3.FORWARD


## A grey-box material in the nature's effect color.
func effect_material(alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(verbs.effect_color, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func enemies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group(&"enemies"):
			if n is Node3D:
				out.append(n)
	return out
