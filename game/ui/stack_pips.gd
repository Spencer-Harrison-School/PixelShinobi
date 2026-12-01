class_name StackPips
extends Label3D
## Debug readout of an enemy's enhancement stacks (T-081): up to `max_stacks` pips in the
## nature color above the enemy. Hidden at 0. Round 2 replaces it with real pip art.

const FILLED := "●"
const EMPTY := "○"

var max_stacks: int = 3
var current_count: int = 0
var current_color: Color = Color.WHITE


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	fixed_size = false
	pixel_size = 0.012
	font_size = 32
	outline_size = 8
	outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	visible = false


func show_stacks(count: int, color: Color) -> void:
	current_count = maxi(0, count)
	current_color = color
	if current_count <= 0:
		visible = false
		return
	var filled: int = mini(current_count, max_stacks)
	text = FILLED.repeat(filled) + EMPTY.repeat(maxi(0, max_stacks - filled))
	modulate = color
	visible = true


func show_for_stacks(stacks: EnhancementStacks) -> void:
	if stacks == null:
		show_stacks(0, Color.WHITE)
		return
	show_stacks(stacks.count, stacks.color)


## Adds pips above `owner_node` at `height` and returns them.
static func attach(owner_node: Node3D, height: float, p_max_stacks: int) -> StackPips:
	var pips := StackPips.new()
	pips.name = "StackPips"
	pips.max_stacks = p_max_stacks
	pips.position = Vector3(0.0, height, 0.0)
	owner_node.add_child(pips)
	return pips
