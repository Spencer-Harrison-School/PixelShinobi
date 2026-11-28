class_name JutsuSpawner
extends Node
## Turns a JutsuCast into nodes: instantiates the jutsu's shape scene, hands it the cast, and
## adds it to the world. It knows nothing about specific jutsu or natures.

signal jutsu_spawned(shape: Node3D, cast: JutsuCast)

## Where shapes are added. Defaults to this node's parent.
@export var world: Node


func build(cast: JutsuCast) -> Node3D:
	if cast == null or cast.jutsu == null:
		return null
	var scene: PackedScene = cast.jutsu.shape_scene
	if scene == null:
		push_warning("JutsuSpawner: %s has no shape_scene" % cast.jutsu.id)
		return null
	var instance: Node = scene.instantiate()
	if not instance is Node3D:
		instance.free()
		push_warning("JutsuSpawner: %s's shape scene root isn't a Node3D" % cast.jutsu.id)
		return null
	var shape: Node3D = instance as Node3D
	if shape.has_method("setup"):
		shape.setup(cast)
	return shape


func spawn_built(shape: Node3D, cast: JutsuCast) -> Node3D:
	var parent: Node = world if world != null else get_parent()
	if shape == null or parent == null:
		return null
	parent.add_child(shape)
	jutsu_spawned.emit(shape, cast)
	return shape


func spawn(cast: JutsuCast) -> Node3D:
	return spawn_built(build(cast), cast)
