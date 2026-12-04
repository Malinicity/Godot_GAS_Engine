## Membership and requirement indexing without native effect definitions.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class Row extends GameplayEffectIndexedRow:
	var key: String = ""
	var required: Array[StringName] = []
	var configured: bool = false
	var immune: bool = false

	func stack_identity() -> String:
		return key

	func grants_immunity() -> bool:
		return immune

	func requirement_tags() -> Array[StringName]:
		return required.duplicate()

	func has_requirements() -> bool:
		return configured


func test_membership_and_index_restore_order_and_exact_filing() -> void:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var first: Row = Row.new()
	first.application_order = 1
	first.key = "stack"
	first.configured = true
	first.required = [&"State"]
	first.immune = true
	var second: Row = Row.new()
	second.application_order = 2
	second.key = "stack"
	second.configured = true
	membership.append(first)
	membership.append(second)
	assert_eq(membership.index.filed_count(), 2)
	assert_eq(membership.index.requirement_rows(&"State.Stunned").size(), 2)
	assert_eq(membership.index.immunity_rows().size(), 1)
	var at: int = membership.extract(first)
	assert_eq(at, 0)
	assert_eq(membership.index.filed_count(), 1)
	membership.restore(first, at)
	assert_same(membership.rows_snapshot()[0], first)
	assert_same(membership.index.stack_rows("stack")[0], first)
	first.key = "changed"
	membership.index.refresh(first)
	assert_eq(membership.index.stack_rows("stack").size(), 1)
	assert_same(membership.index.stack_rows("changed")[0], first)
	membership.clear()
	assert_eq(membership.index.filed_count(), 0)
	assert_eq(membership.size(), 0)


func test_requirement_expressions_deduplicate_and_keep_empty_queries_configured() -> void:
	var ongoing: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	var removal: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	ongoing.tags = [&"State.A", &"State.B"]
	removal.tags = [&"State.B", &"State.C"]
	var expected: Array[StringName] = [&"State.A", &"State.B", &"State.C"]
	assert_eq(GameplayEffectRequirementDependencies.of(ongoing, removal), expected)
	assert_true(GameplayEffectRequirementDependencies.has_requirements(ongoing, null))
	assert_false(GameplayEffectRequirementDependencies.has_requirements(null, null))
	ongoing.tags.clear()
	assert_true(GameplayEffectRequirementDependencies.has_requirements(ongoing, null))
	assert_true(GameplayEffectRequirementDependencies.tags_in(ongoing).is_empty())


func test_stack_keys_distinguish_source_only_when_policy_requires_it() -> void:
	assert_eq(
		GameplayEffectIndexedRow.stack_key(9, 2, false, 1),
		GameplayEffectIndexedRow.stack_key(9, 2, false, 2)
	)
	assert_ne(
		GameplayEffectIndexedRow.stack_key(9, 1, true, 1),
		GameplayEffectIndexedRow.stack_key(9, 1, true, 2)
	)
	assert_eq(GameplayEffectIndexedRow.stack_key(0, 1, true, 1), "")
