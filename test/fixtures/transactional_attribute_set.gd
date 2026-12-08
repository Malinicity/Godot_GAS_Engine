## Declarative transitive upper bounds, with no legacy repair callback.
## @meta_license: GAS_Engine Community Use License 1.0
class_name TransactionalAttributeSet extends TestAttributeSet

func dependent_upper_bounds() -> Dictionary[StringName, StringName]:
	return {HEALTH: MAX_HEALTH, MANA: HEALTH}

func pre_attribute_base_change(name: StringName, proposed: float) -> float:
	return maxf(proposed, 0.0) if name == HEALTH else super.pre_attribute_base_change(name, proposed)

func pre_attribute_change(name: StringName, proposed: float) -> float:
	return maxf(proposed, 0.0) if name == HEALTH else super.pre_attribute_change(name, proposed)

func post_attribute_change(_asc: Node, _name: StringName, _old: float, _new: float) -> void:
	pass
