## Exact tag grammar; validation never repairs a name.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagGrammar extends RefCounted


const PATTERN: String = "^([A-Z][a-zA-Z0-9]*)(\\.[A-Z][a-zA-Z0-9]*)*$"
static var _validator: RegEx = null


static func is_valid(candidate: String) -> bool:
	if _validator == null:
		_validator = RegEx.new()
		var compiled: Error = _validator.compile(PATTERN)
		assert(compiled == OK)
	return _validator.search(candidate) != null
