class_name ToolRigLibrary
extends Resource
## T-095: every tool's ToolRigDef, looked up by the run's tool id.

@export var rigs: Array[ToolRigDef] = []


func find(tool_id: StringName) -> ToolRigDef:
	for r: ToolRigDef in rigs:
		if r.tool_id == tool_id:
			return r
	return null
