## Two-phase declared attribute dependency settlement. All calculations use
## captured preimages and planned dependency currents; no provisional storage
## writes or notifications occur while a plan is being evaluated.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeDependencyPlan extends RefCounted


class Row extends RefCounted:
	var name: StringName = &""
	var storage: AttributeData = null
	var base_revision: int = -1
	var current_revision: int = -1
	var old_base: float = 0.0
	var old_current: float = 0.0
	var base: float = 0.0
	var current: float = 0.0
	var staged: AttributeBaseMutation = null
	var ready: bool = false


var _rows: Dictionary[StringName, Row] = {}
var _order: Array[StringName] = []


static func prepare(
	runtime: GameplayAttributeRuntime, proposed: Array[AttributeBaseMutation],
	additional: Array[AttributeModifierContribution] = [], excluded_order: int = -1
) -> GameplayAttributeDependencyPlan:
	if runtime == null:
		return null
	var plan: GameplayAttributeDependencyPlan = GameplayAttributeDependencyPlan.new()
	for name: StringName in runtime.all_attribute_names():
		var storage: AttributeData = runtime.find(name)
		if storage == null:
			return null
		var row: Row = Row.new()
		row.name = name
		row.storage = storage
		row.base_revision = storage.base_revision()
		row.current_revision = storage.current_revision()
		row.old_base = storage.base_value
		row.old_current = storage.current_value
		row.base = row.old_base
		plan._rows[name] = row
	for staged: AttributeBaseMutation in proposed:
		if staged == null:
			return null
		var row: Row = plan._rows.get(staged.attribute_name)
		if row == null or row.staged != null or not staged.still_matches(row.storage):
			return null
		row.staged = staged
		row.base = staged.committed_base_value
	var bounds: Dictionary[StringName, StringName] = runtime.dependent_bounds()
	for name: StringName in bounds:
		var limit: StringName = bounds[name]
		if not plan._rows.has(name) or not plan._rows.has(limit) or runtime.is_ambiguous(name) or runtime.is_ambiguous(limit):
			return null
	if not plan._resolve(runtime, bounds, additional, excluded_order) or not plan.matches(runtime):
		return null
	return plan


## Topological passes preserve declaration order among independent rows.
## A missing bound, cycle or nonfinite reading refuses before native writes.
func _resolve(
	runtime: GameplayAttributeRuntime, bounds: Dictionary[StringName, StringName],
	additional: Array[AttributeModifierContribution], excluded_order: int
) -> bool:
	var names: Array[StringName] = []
	names.assign(_rows.keys())
	for name: StringName in _pass_order(names, bounds):
		var row: Row = _rows[name]
		var limit: Row = _rows.get(bounds.get(name, &""))
		if not _evaluate_row(runtime, row, limit, additional, excluded_order):
			return false
		_order.append(name)
		row.ready = true
	return _order.size() == _rows.size()


## Same order as repeated declaration-order passes: an edge to an earlier
## declaration waits one extra pass; an edge to a later one does not.
## Unreachable cyclic rows are omitted, so the caller refuses after evaluating
## the same resolvable prefix as before.
static func _pass_order(names: Array[StringName], bounds: Dictionary[StringName, StringName]) -> Array[StringName]:
	var positions: Dictionary[StringName, int] = {}
	var children: Dictionary[StringName, Array] = {}
	var ranks: Dictionary[StringName, int] = {}
	var reachable: Array[StringName] = []
	for index: int in names.size():
		positions[names[index]] = index
	for name: StringName in names:
		var limit: StringName = bounds.get(name, &"")
		if not positions.has(limit):
			ranks[name] = 0
			reachable.append(name)
		else:
			var dependents: Array = children.get(limit, [])
			dependents.append(name)
			children[limit] = dependents
	var cursor: int = 0
	while cursor < reachable.size():
		var parent_name: StringName = reachable[cursor]
		cursor += 1
		var dependents: Array = children.get(parent_name, [])
		for child_name: StringName in dependents:
			ranks[child_name] = ranks[parent_name] + (1 if positions[child_name] < positions[parent_name] else 0)
			reachable.append(child_name)
	reachable.sort_custom(func(left: StringName, right: StringName) -> bool:
		if ranks[left] != ranks[right]:
			return ranks[left] < ranks[right]
		return positions[left] < positions[right]
	)
	return reachable


func _evaluate_row(
	runtime: GameplayAttributeRuntime, row: Row, limit: Row,
	additional: Array[AttributeModifierContribution], excluded_order: int
) -> bool:
	if limit != null:
		row.base = minf(row.base, limit.current)
	if not is_finite(row.base):
		return false
	var candidate: AttributeBaseMutation = _write_for(row)
	var evaluation: AttributeEvaluationResult = runtime.evaluate(row.name, candidate, additional, excluded_order)
	if not evaluation.is_ok():
		return false
	row.current = evaluation.final_value
	if limit != null:
		row.current = minf(row.current, limit.current)
	return is_finite(row.current)


func matches(runtime: GameplayAttributeRuntime) -> bool:
	if runtime.all_attribute_names().size() != _rows.size():
		return false
	for row: Row in _rows.values():
		if runtime.find(row.name) != row.storage or row.storage.base_revision() != row.base_revision or row.storage.current_revision() != row.current_revision:
			return false
	return true


static func _write_for(row: Row) -> AttributeBaseMutation:
	var staged: AttributeBaseMutation = AttributeBaseMutation.new()
	staged.attribute_name = row.name
	staged.storage = row.storage
	staged.storage_revision = row.base_revision
	staged.old_base_value = row.old_base
	staged.requested_base_value = row.staged.requested_base_value if row.staged != null else row.old_base
	staged.committed_base_value = row.base
	staged.execute_data = row.staged.execute_data if row.staged != null else null
	return staged


func writes() -> Array[AttributeBaseMutation]:
	var result: Array[AttributeBaseMutation] = []
	for name: StringName in _order:
		var row: Row = _rows[name]
		if row.staged != null or not is_equal_approx(row.base, row.old_base):
			result.append(_write_for(row))
	return result


## Install a fully checked native plan. No gameplay callbacks in this phase.
func commit_native(runtime: GameplayAttributeRuntime, provisional: bool = false) -> bool:
	if not matches(runtime):
		return false
	if not provisional:
		for staged: AttributeBaseMutation in writes():
			if not runtime.commit_base_write(staged).is_ok():
				return false
	install_currents()
	return true


func install_currents() -> void:
	for row: Row in _rows.values():
		if not is_equal_approx(row.old_current, row.current):
			row.storage.current_value = row.current


func changed_results(provisional: bool = false) -> Array[AttributeMutationResult]:
	var results: Array[AttributeMutationResult] = []
	for name: StringName in _order:
		var row: Row = _rows[name]
		if is_equal_approx(row.old_current, row.current) and (provisional or is_equal_approx(row.old_base, row.base)):
			continue
		var mutation: AttributeMutationResult = _result(row)
		if provisional:
			mutation.new_base_value = mutation.old_base_value
			mutation.base_changed = false
		if mutation.current_changed or mutation.base_changed:
			results.append(mutation)
	return results


func result_for(name: StringName) -> AttributeMutationResult:
	return _result(_rows[name])


static func recompose(runtime: GameplayAttributeRuntime, provisional: bool = false) -> Array[AttributeMutationResult]:
	var plan: GameplayAttributeDependencyPlan = prepare(runtime, [])
	if plan != null and plan.commit_native(runtime, provisional):
		return plan.changed_results(provisional)
	var failure: AttributeMutationResult = AttributeMutationResult.new()
	failure.status = AttributeEvaluationResult.Status.INVALID_OPERATION
	return [failure] as Array[AttributeMutationResult]


func _result(row: Row) -> AttributeMutationResult:
	var result: AttributeMutationResult = AttributeMutationResult.new()
	result.attribute_name = row.name
	result.old_base_value = row.old_base
	result.new_base_value = row.base
	result.old_current_value = row.old_current
	result.new_current_value = row.current
	result.requested_base_value = row.staged.requested_base_value if row.staged != null else row.old_base
	result.base_changed = not is_equal_approx(row.old_base, row.base)
	result.current_changed = not is_equal_approx(row.old_current, row.current)
	result.was_clamped = not is_equal_approx(result.requested_base_value, row.base)
	return result
