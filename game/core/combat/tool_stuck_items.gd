class_name ToolStuckItems
extends Node
## Enemy-local overlay. HitResolution calls it after step 7 for hits from any source.
## Register before delivering the projectile hit; its own attack cannot retrieve itself.

var _items: Array[Dictionary] = []


static func attach(enemy: Node, ammo: ToolAmmo, token: int, attack_id: int) -> void:
	var holder: ToolStuckItems = enemy.get_node_or_null("ToolStuckItems") as ToolStuckItems
	if holder == null:
		holder = ToolStuckItems.new()
		holder.name = "ToolStuckItems"
		enemy.add_child(holder)
	holder._items.append({"ammo": weakref(ammo), "token": token, "attack_id": attack_id})


static func resolve(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
	var holder: ToolStuckItems = enemy.get_node_or_null("ToolStuckItems") as ToolStuckItems
	if holder != null:
		holder.on_resolved(hit, bool(result.get(HitResolution.KILLED, false)))


func on_resolved(hit: Dictionary, killed: bool) -> void:
	for index: int in range(_items.size() - 1, -1, -1):
		var item: Dictionary = _items[index]
		var ammo: ToolAmmo = (item["ammo"] as WeakRef).get_ref() as ToolAmmo
		if ammo == null or not ammo.is_spent(item["token"]):
			_items.remove_at(index)
		elif killed or (Hit.class_of(hit) != Hit.HitClass.AFTER_EFFECT and Hit.attack_id_of(hit) != item["attack_id"]):
			ammo.return_item(item["token"])
			_items.remove_at(index)


func _exit_tree() -> void:
	# Despawning a host also releases its stuck items.
	for item: Dictionary in _items:
		var ammo: ToolAmmo = (item["ammo"] as WeakRef).get_ref() as ToolAmmo
		if ammo != null:
			ammo.return_item(item["token"])
