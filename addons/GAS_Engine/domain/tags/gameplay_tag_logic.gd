## Boolean reduction for tag predicates, independent of authored expressions.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagLogic extends RefCounted


enum Operator { ALL, ANY, NONE }


static func combine(operator: GameplayTagLogic.Operator, results: Array[bool]) -> bool:
	match operator:
		Operator.ALL:
			return not results.has(false)
		Operator.ANY:
			return results.has(true)
		Operator.NONE:
			return not results.has(true)
	return false
