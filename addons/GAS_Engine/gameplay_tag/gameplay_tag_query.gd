## A recursive, arbitrarily nested boolean query over a set of gameplay tags -
## `((A AND B) OR C) AND NOT D`, expressed as nested
## GameplayTagQueryExpression nodes rather than a flat has/has_any/has_all
## check.
##
## Matching never mutates the query or the runtime it is asked about, and
## never recurses unboundedly: a cyclic graph of expressions - which nothing
## but a hand-wired or corrupted Resource graph could produce - is treated as
## satisfying nothing, the same answer `validate()` gives it as a definition.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagQuery extends Resource

## Shared native script identity for query comparisons and Inspector discovery.
const QUERY_CLASS: String = "GameplayTagQuery"

var _frozen: bool = false
var _captured_cycle: bool = false

@export var root: GameplayTagQueryExpression = null:
	set(next):
		if not _frozen:
			root = next


## An empty query has no restriction: everything matches it.
func is_empty() -> bool:
	return root == null


## A configured nonempty query is the only kind that can impose a block.
static func matches_configured(query: GameplayTagQuery, runtime: GameplayTagRuntime) -> bool:
	return query != null and not query.is_empty() and query.matches_runtime(runtime)


## True against a live runtime's currently active tags.
func matches_runtime(runtime: GameplayTagRuntime) -> bool:
	if runtime == null:
		return is_empty()
	return matches_tags(runtime.active_tags())


## True against whatever a node says it is.
##
## Its ability system's tags and its own answer to `get_owned_gameplay_tags`,
## together. A door that is Locked has no ability system and is still a thing
## a query can be about.
func matches_node(node: Node) -> bool:
	return matches_tags(GameplayTagOwner.tags_of(node))


## True against an arbitrary tag set - a runtime's own, or a hypothetical one
## a tool wants to preview.
func matches_tags(tags: Array[StringName]) -> bool:
	if _captured_cycle:
		return false
	if is_empty():
		return true
	var visiting: Array[GameplayTagQueryExpression] = []
	# A cycle is a corrupted definition, not a condition, so it fails the whole
	# query rather than contributing a `false` to whatever operator it sits
	# under. Contributing was the bug: NONE over a set of falses is satisfied,
	# so a corrupted graph read as a gate the target had passed - the opposite
	# of the "satisfies nothing" this class opens by promising. Reported through
	# a one-element array, the way this codebase already writes out of a nested
	# call, rather than by giving _matches a third answer.
	var cycled: Array[bool] = [false]
	var matched: bool = _matches(root, tags, visiting, cycled)
	return matched and not cycled[0]


## Whether this is a legal definition: no empty or malformed tag, and no
## expression that is, directly or through its children, its own ancestor.
func validate() -> GameplayTagQueryValidationResult:
	var result: GameplayTagQueryValidationResult = GameplayTagQueryValidationResult.new()
	if _captured_cycle:
		result.status = GameplayTagQueryValidationResult.Status.CYCLIC_EXPRESSION
		return result
	if is_empty():
		return result
	var visiting: Array[GameplayTagQueryExpression] = []
	_validate(root, visiting, result)
	return result


#region Matching
static func _matches(
	expression: GameplayTagQueryExpression,
	tags: Array[StringName],
	visiting: Array[GameplayTagQueryExpression],
	cycled: Array[bool]
) -> bool:
	if expression == null:
		return true
	# A node already on the current path is a cycle, not a legitimate shared
	# subexpression - those are only ever revisited from a sibling branch,
	# never while still inside their own evaluation.
	if visiting.has(expression):
		cycled[0] = true
		return false
	visiting.append(expression)

	var results: Array[bool] = []
	for tag: StringName in expression.tags:
		results.append(GameplayTagRuntime.tag_set_has(tags, tag))
	for child: GameplayTagQueryExpression in expression.expressions:
		results.append(_matches(child, tags, visiting, cycled))

	visiting.pop_back()
	return _combine(expression.operator, results)


## ALL([]) = true, ANY([]) = false, NONE([]) = true: a node with no
## conditions at all imposes no restriction under ALL or NONE, and satisfies
## none under ANY.
static func _combine(
	operator: GameplayTagQueryExpression.Operator, results: Array[bool]
) -> bool:
	return GameplayTagLogic.combine(int(operator) as GameplayTagLogic.Operator, results)
#endregion


#region Validation
static func _validate(
	expression: GameplayTagQueryExpression,
	visiting: Array[GameplayTagQueryExpression],
	result: GameplayTagQueryValidationResult
) -> void:
	if expression == null or not result.is_ok():
		return
	if visiting.has(expression):
		result.status = GameplayTagQueryValidationResult.Status.CYCLIC_EXPRESSION
		return
	visiting.append(expression)

	for tag: StringName in expression.tags:
		if not result.is_ok():
			break
		if String(tag).is_empty():
			result.status = GameplayTagQueryValidationResult.Status.EMPTY_TAG
			break
		if not GameplayTagGrammar.is_valid(String(tag)):
			result.status = GameplayTagQueryValidationResult.Status.INVALID_TAG
			result.invalid_tag = tag
			break

	for child: GameplayTagQueryExpression in expression.expressions:
		if not result.is_ok():
			break
		_validate(child, visiting, result)

	visiting.pop_back()
#endregion


## Seal a detached definition copy; ordinary authoring stays editable.
func freeze_definition() -> void:
	if _frozen:
		return
	_frozen = true
	if root != null:
		root.freeze_definition()


## Detach the expression tree without creating a RefCounted cycle. A corrupt
## graph keeps the fail-closed matching and validation verdict, not its loop.
func detached_definition() -> GameplayTagQuery:
	if _frozen:
		return self
	var result: GameplayTagQuery = GameplayTagQuery.new()
	var visiting: Array[GameplayTagQueryExpression] = []
	var cycled: Array[bool] = [false]
	result.root = _detached_expression(root, visiting, cycled)
	if cycled[0]:
		result.root = GameplayTagQueryExpression.new()
		result.root.operator = GameplayTagQueryExpression.Operator.ANY
		result._captured_cycle = true
	result.freeze_definition()
	return result


static func _detached_expression(
	expression: GameplayTagQueryExpression,
	visiting: Array[GameplayTagQueryExpression], cycled: Array[bool]
) -> GameplayTagQueryExpression:
	if expression == null or cycled[0]:
		return null
	if visiting.has(expression):
		cycled[0] = true
		return null
	visiting.append(expression)
	var reading: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	reading.operator = expression.operator
	reading.tags = expression.tags.duplicate()
	for child: GameplayTagQueryExpression in expression.expressions:
		reading.expressions.append(_detached_expression(child, visiting, cycled))
	visiting.pop_back()
	return reading


## Structural equality of valid built-in readings, intentionally conservative:
## differently ordered but logically equivalent trees need not share a stack.
## Custom queries can only be compared by identity.
static func same_definition(left: GameplayTagQuery, right: GameplayTagQuery) -> bool:
	if left == right:
		return true
	if left == null or right == null:
		return false
	var script: Script = left.get_script() as Script
	if script == null or script.get_global_name() != StringName(QUERY_CLASS) or right.get_script() != script:
		return false
	if not left.validate().is_ok() or not right.validate().is_ok():
		return false
	return _same_expression(left.root, right.root)


static func _same_expression(left: GameplayTagQueryExpression, right: GameplayTagQueryExpression) -> bool:
	if left == right:
		return true
	if left == null or right == null:
		return false
	if left.operator != right.operator or left.tags != right.tags or left.expressions.size() != right.expressions.size():
		return false
	for i: int in left.expressions.size():
		if not _same_expression(left.expressions[i], right.expressions[i]):
			return false
	return true
