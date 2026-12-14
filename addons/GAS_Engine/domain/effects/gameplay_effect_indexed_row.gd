## Semantic effect membership and index capabilities, with a single application-order field.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectIndexedRow extends GameplayEffectTimingState


var application_order: int = -1


func stack_identity() -> String:
	return ""


func grants_immunity() -> bool:
	return false


func requirement_tags() -> Array[StringName]:
	var found: Array[StringName] = []
	return found


func has_requirements() -> bool:
	return false


## These are local keys; no instance or authored definition crosses the index.
static func stack_key(definition_identity: int, rule: int, by_source: bool, source_identity: int) -> String:
	if definition_identity == 0:
		return ""
	var key: String = str(definition_identity) + KEY_SEPARATOR + str(rule)
	if by_source:
		key += KEY_SEPARATOR + (str(source_identity) if source_identity != 0 else "")
	return key


const KEY_SEPARATOR: String = "|"
