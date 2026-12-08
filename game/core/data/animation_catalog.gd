class_name AnimationCatalog
extends RefCounted
## The player clips we work on (T-068): the base clips plus every move of the combat styles in
## use. The shader lab lists exactly these, and a test checks the GLB holds exactly these plus the
## review-only mocap clips, so the list can't drift from what the exporter bakes.
## Add a style by adding its path here; its moves' clips join the list automatically.

const BASE_CLIPS: Array[StringName] = [
	&"idle", &"run", &"run_launch", &"dash", &"dash_land",
	&"jump_takeoff", &"jump_air", &"jump_land",
	&"weave", &"weave_up", &"weave_right", &"weave_down", &"weave_left",
	&"twin_weave", &"cast_release", &"hit", &"death",
]
const STYLE_PATHS: Array[String] = [
	"res://data/taijutsu/gentle_palm.tres",
]
## T-127: Wind Step's kicks are dropped from play. Their clips are still baked into the GLB until
## the next rig export removes them; they are not listed in the lab and not worked on.
const RETIRED_CLIPS: Array[StringName] = [&"light_1", &"light_2", &"light_3"]
## T-096: ninja tool definitions; their link and B moves' clips form the "Ninja tools" section.
const TOOL_PATHS: Array[String] = [
	"res://data/tools/kunai.tres",
	"res://data/tools/shuriken.tres",
	"res://data/tools/giant_shuriken.tres",
	"res://data/tools/sword.tres",
]
## Non-move tool clips (catch, wire-steer hold, held giant spin, sword combo) in "Ninja tools".
const TOOL_EXTRA_CLIPS: Array[StringName] = [
	&"tool_shuriken_slash", # Retained authored clip for animation review; Y now throws a fan.
	&"tool_giant_sweep_hold",
	&"tool_giant_catch",
	&"tool_giant_wire_hold",
	&"tool_sword_strike_2",
	&"tool_sword_strike_3",
]
## Review-only clips (motion-capture references for the review overlay); not gameplay clips.
const REVIEW_PREFIX: String = "mocap_"


static func styles() -> Array[TaijutsuStyle]:
	var out: Array[TaijutsuStyle] = []
	for path: String in STYLE_PATHS:
		out.append(load(path) as TaijutsuStyle)
	return out


## [{"title": String, "clips": Array[StringName]}], base first, then one section per style.
static func sections() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"title": "Base", "clips": BASE_CLIPS.duplicate()}]
	for style: TaijutsuStyle in styles():
		var clips: Array[StringName] = []
		for move: TaijutsuMove in style.moves:
			if not clips.has(move.animation):
				clips.append(move.animation)
		out.append({"title": style.display_name, "clips": clips})
	var tool_clips: Array[StringName] = []
	for path: String in TOOL_PATHS:
		var tool: NinjaToolDef = load(path) as NinjaToolDef
		if tool == null:
			continue
		for move: TaijutsuMove in [tool.link_move, tool.b_move]:
			if move == null:
				continue
			# T-104: a twin spin plays a startup, a looping spin and a recovery clip.
			var spin: bool = move == tool.b_move and tool.b_action == NinjaToolDef.BAction.TWIN_SPIN
			var clips: Array[StringName] = [move.animation]
			if spin:
				clips = phase_clips(move)
			for clip: StringName in clips:
				if not tool_clips.has(clip):
					tool_clips.append(clip)
	for clip: StringName in TOOL_EXTRA_CLIPS:
		if not tool_clips.has(clip):
			tool_clips.append(clip)
	out.append({"title": "Ninja tools", "clips": tool_clips})
	return out


static func all_clips() -> Array[StringName]:
	var out: Array[StringName] = []
	for section: Dictionary in sections():
		for clip: StringName in section["clips"]:
			if not out.has(clip):
				out.append(clip)
	return out


## T-104: [startup, loop, recovery] clip names for a move played by phase (<clip>_start,
## <clip>, <clip>_end).
static func phase_clips(move: TaijutsuMove) -> Array[StringName]:
	var base: String = String(move.animation)
	return [StringName(base + "_start"), move.animation, StringName(base + "_end")]


static func is_review_clip(clip: StringName) -> bool:
	return String(clip).begins_with(REVIEW_PREFIX)
