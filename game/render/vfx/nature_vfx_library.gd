class_name NatureVfxLibrary
extends Resource
## T-126: the set of nature styles in play. Effects ask it for a nature's style and get the
## neutral chakra style when the nature has none, so adding a nature never needs code.

@export var styles: Array[NatureVfxStyle] = []
## Used for no nature and for natures without a style of their own.
@export var fallback: NatureVfxStyle


func style_for(nature: Nature) -> NatureVfxStyle:
	return style_for_id(nature.id if nature != null else &"")


func style_for_id(nature_id: StringName) -> NatureVfxStyle:
	if nature_id != &"":
		for style: NatureVfxStyle in styles:
			if style != null and style.nature_id == nature_id:
				return style
	return fallback


## Whether this nature has its own style (not the fallback).
func has_style(nature: Nature) -> bool:
	return nature != null and style_for(nature) != fallback


## Every style, fallback first. For galleries and tests.
func all_styles() -> Array[NatureVfxStyle]:
	var out: Array[NatureVfxStyle] = []
	if fallback != null:
		out.append(fallback)
	for style: NatureVfxStyle in styles:
		if style != null and not out.has(style):
			out.append(style)
	return out
