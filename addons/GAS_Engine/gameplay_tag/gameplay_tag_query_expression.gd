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

var _frozen: bool = false

enum Operator {
	ALL = GameplayTagLogic.Operator.ALL,
	ANY = GameplayTagLogic.Operator.ANY,
	NONE = GameplayTagLogic.Operator.NONE,
}

@export var operator: GameplayTagQueryExpression.Operator = Operator.ALL:
	set(next):
		if not _frozen:
			operator = next

## Each is a condition: the target must hold this tag or a descendant of it.
@export var tags: Array[StringName] = []:
	set(next):
		if not _frozen:
			tags = next

## Each is itself a condition, evaluated the same way, recursively.
@export var expressions: Array[GameplayTagQueryExpression] = _fresh_expressions():
	set(next):
		if not _frozen:
			expressions = next


## Avoid a constant exported default retaining its own GDScript in the
## Godot 4.7.2 editor metadata cache. Keep the recursive element type intact.
static func _fresh_expressions() -> Array[GameplayTagQueryExpression]:
	return []


## Seal a detached definition copy; ordinary authoring stays editable.
func freeze_definition() -> void:
	if _frozen:
		return
	# Mark before descending: shared children and cyclic authoring cannot recurse forever.
	var frozen_tags: Array[StringName] = tags.duplicate()
	var frozen_children: Array[GameplayTagQueryExpression] = expressions.duplicate()
	frozen_tags.make_read_only()
	frozen_children.make_read_only()
	tags = frozen_tags
	expressions = frozen_children
	_frozen = true
	for child: GameplayTagQueryExpression in expressions:
		if child != null:
			child.freeze_definition()
