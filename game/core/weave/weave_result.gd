class_name WeaveResult
extends RefCounted
## What a finished weave produced: the mode and the signs from each hand.

enum Mode { SINGLE, TWIN }

var mode: Mode = Mode.SINGLE
var right: Array[int] = []
var left: Array[int] = []


func is_empty() -> bool:
	return right.is_empty() and left.is_empty()


func describe() -> String:
	if mode == Mode.TWIN:
		return "TWIN  L[%s]  R[%s]" % [Sign.sequence_to_string(left), Sign.sequence_to_string(right)]
	return "R[%s]" % Sign.sequence_to_string(right)
