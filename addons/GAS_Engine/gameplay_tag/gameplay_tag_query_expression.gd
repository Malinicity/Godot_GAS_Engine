## One node of a recursive tag query: a boolean operator over a set of tags
## and, recursively, child expressions.
##
## ALL/ANY/NONE apply uniformly to the combined set of conditions this node
## holds - each of its own `tags` and each of its `expressions` is one
## condition, and the operator does not distinguish between them.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagQueryExpression extends Resource

enum Operator {
	ALL = GameplayTagLogic.Operator.ALL,
	ANY = GameplayTagLogic.Operator.ANY,
	NONE = GameplayTagLogic.Operator.NONE,
}

@export var operator: GameplayTagQueryExpression.Operator = Operator.ALL

## Each is a condition: the target must hold this tag or a descendant of it.
@export var tags: Array[StringName] = []

## Each is itself a condition, evaluated the same way, recursively.
@export var expressions: Array[GameplayTagQueryExpression] = _fresh_expressions()


## Avoid a constant exported default retaining its own GDScript in the
## Godot 4.7.2 editor metadata cache. Keep the recursive element type intact.
static func _fresh_expressions() -> Array[GameplayTagQueryExpression]:
	return []
