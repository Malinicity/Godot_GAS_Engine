## Single-use preparation state; the native probe is owned only by the derived preparation.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayPreparedGrantState extends RefCounted


var validation: AbilityGrantValidationResult = AbilityGrantValidationResult.new()
var level: float = 1.0
var input_id: int = -1
var input_action: StringName = &""
var consumed: bool = false


func can_commit() -> bool:
	return not consumed and validation.is_ok()


## Returns false if the preparation already reached a terminal state.
func consume() -> bool:
	if consumed:
		return false
	consumed = true
	return true
