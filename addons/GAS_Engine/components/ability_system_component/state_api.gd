## Actor context, attributes, hierarchical tags, event delivery and state notifications.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name AbilitySystemStateApi extends AbilitySystemEntityContract

#region Runtime callbacks
## Emit the right tag signal for what the tag runtime reported.
func emit_tag_change(tag: StringName, change: GameplayTagRuntime.Change, new_count: int, captured_ancestors: Dictionary[StringName, int] = {}) -> void:
	match change:
		GameplayTagRuntime.Change.ADDED:
			tag_added.emit(tag)
			tag_count_changed.emit(tag, new_count)
		GameplayTagRuntime.Change.INCREMENTED, GameplayTagRuntime.Change.DECREMENTED:
			tag_count_changed.emit(tag, new_count)
		GameplayTagRuntime.Change.REMOVED:
			tag_removed.emit(tag)
		_:
			pass
	_emit_hierarchical_tag_change(tag, change, captured_ancestors)
	# Which tag moved is known here, and saying so is what lets the effect
	# runtime ask only the effects whose requirements are about it.
	effects.on_owner_tag_changed(tag)
	ability_runtime.request_passive_reevaluation()


## The parent-aware half of a tag change: a listener watching `State` hears
## about `State.Stunned`, which is what a hierarchy is for.
##
## Presence is announced only where the hierarchical count actually crossed
## zero. Adding `State.Rooted` beside an existing `State.Stunned` takes `State`
## from one to two, and a listener treating every count change as "it is held
## now" would fire twice for one condition and act on the second one.
##
## The crossing is read off the change rather than off a before-and-after
## snapshot: only ADDED can take an ancestor to one, and only REMOVED can take
## it to zero, because every other change moves the count by one from at
## least one.
func _emit_hierarchical_tag_change(
	tag: StringName, change: GameplayTagRuntime.Change, captured_ancestors: Dictionary[StringName, int] = {}
) -> void:
	if change == GameplayTagRuntime.Change.NONE:
		return
	var added: bool = change == GameplayTagRuntime.Change.ADDED
	var removed: bool = change == GameplayTagRuntime.Change.REMOVED
	for ancestor: StringName in GameplayTagRuntime.ancestors_of(tag):
		var total: int = captured_ancestors.get(ancestor, tags.count(ancestor))
		tag_or_child_count_changed.emit(ancestor, total)
		if added and total == 1:
			tag_or_child_presence_changed.emit(ancestor, true)
		elif removed and total == 0:
			tag_or_child_presence_changed.emit(ancestor, false)


## Emit an attribute change and run the set's dependency hook, in that order.
func emit_attribute_changed(
	mutation: AttributeMutationResult, source_spec: GameplayEffectSpec
) -> void:
	var epoch: int = effects.generation()
	var storage: AttributeData = attributes.find(mutation.attribute_name)
	var revision: int = storage.current_revision() if storage != null else -1
	attribute_changed.emit(
		mutation.attribute_name,
		mutation.old_current_value,
		mutation.new_current_value,
		source_spec
	)
	# A signal listener may have already published a replacement value or
	# reset the actor. Its dependency hook owns the newer transition.
	if _disposed or effects.generation() != epoch:
		return
	if storage != null and attributes.find(mutation.attribute_name) == storage and storage.current_revision() == revision:
		attributes.notify_current_changed(
			mutation.attribute_name, mutation.old_current_value, mutation.new_current_value
		)
	if not _disposed and effects.generation() == epoch:
		ability_runtime.request_passive_reevaluation()


## Who these abilities belong to, and who they happen to.
##
## The component stays where the grants are; the avatar is what effects and
## cues act on, and it may be swapped for another body at any time. Whoever
## held the old one is told, because an ability polling for it would be every
## ability asking every frame whether the world moved.
func init_ability_actor_info(owner: Node, avatar: Node = null, controller: Node = null) -> void:
	if _disposed:
		return
	var old_avatar: Node = actor_info.avatar
	actor_info.initialize(owner, avatar, controller)
	if old_avatar == actor_info.avatar:
		return

	# Every granted ability is told directly as well as through the signal. An
	# ability holding the old body is the thing most likely to act on a corpse,
	# and asking it to subscribe to its own component to find out would be a
	# subscription every ability has to remember to make.
	for spec: GameplayAbilitySpec in ability_runtime.specs():
		if spec.per_actor_instance != null:
			spec.per_actor_instance.on_avatar_changed(old_avatar, actor_info.avatar)
	ability_actor_info_changed.emit(old_avatar, actor_info.avatar)


## The node cues and effects act on.
##
## The avatar when there is one, the owner when the avatar has been freed,
## and the parent when nobody set either - which is every project that never
## thinks about avatars, and is what this answered before there were any.
func get_effect_target() -> Node:
	if actor_info != null and is_instance_valid(actor_info.avatar):
		return actor_info.avatar
	if actor_info != null and is_instance_valid(actor_info.owner):
		return actor_info.owner
	var parent: Node = get_parent()
	return parent if parent != null else self


## The ASC of whoever caused a spec, when there is one. Asked of the locator
## rather than looked up by name here - a second, weaker answer (a direct
## child by convention, never checked, never climbing a collider to its
## actor) to a question that already had one.
func find_source_asc(spec: GameplayEffectSpec) -> AbilitySystemComponent:
	if spec == null or spec.context == null:
		return null
	return AbilitySystemLocator.find_for_node(spec.context.instigator)


## Broadcast an effect's static and injected event tags.
func dispatch_effect_events(spec: GameplayEffectSpec) -> void:
	var epoch: int = effects.generation()
	var pending: Array[StringName] = spec.lifetime_definition().event_tags()
	pending.append_array(spec.dynamic_tags)
	for event_tag: StringName in pending:
		if not effects.accepts_generation(epoch):
			return
		send_gameplay_event(GameplayEventRuntime.from_spec(event_tag, spec, get_effect_target()))
#endregion


#region Attributes
func get_attribute(attribute_name: StringName) -> AttributeData:
	return attributes.find(attribute_name)


func has_attribute(attribute_name: StringName) -> bool:
	return attributes.has(attribute_name)


func get_attribute_base(attribute_name: StringName) -> float:
	return attributes.get_base_value(attribute_name)


func get_attribute_current(attribute_name: StringName) -> float:
	return attributes.get_current_value(attribute_name)


## What this attribute would read if only channels 0..`through_channel` had
## run - the reading a magnitude wants when it is meant to see an attribute
## before the last stages of its own composition are applied.
func get_attribute_up_to_channel(
	attribute_name: StringName, through_channel: int
) -> float:
	return attributes.value_up_to_channel(attribute_name, through_channel)


## For `GameplayNetReplication.apply()` only - the authoritative jump, emitted at most once - R7-02.
func apply_replicated_attribute(
	attribute_name: StringName, has_base: bool, new_base: float, has_current: bool, new_current: float
) -> AttributeMutationResult:
	if _disposed:
		return _retired_attribute_mutation(attribute_name)
	var mutation: AttributeMutationResult = attributes.apply_replicated_attribute(
		attribute_name, has_base, new_base, has_current, new_current
	)
	if mutation != null and mutation.is_ok() and mutation.current_changed:
		emit_attribute_changed(mutation, null)
	return mutation


## The one durable-mutation path for gameplay code. No gameplay code writes
## `current_value`.
func set_attribute_base(
	attribute_name: StringName, new_base_value: float, source_spec: GameplayEffectSpec = null
) -> AttributeMutationResult:
	if _disposed:
		return _retired_attribute_mutation(attribute_name)
	var staged: AttributeBaseMutation = attributes.stage_base_write(attribute_name, new_base_value)
	if staged == null:
		var missing: AttributeMutationResult = AttributeMutationResult.new()
		missing.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		return missing

	if attributes.has_dependent_bounds():
		var plan: GameplayAttributeDependencyPlan = GameplayAttributeDependencyPlan.prepare(attributes, [staged] as Array[AttributeBaseMutation])
		if plan == null or not plan.commit_native(attributes):
			var refused: AttributeMutationResult = AttributeMutationResult.new()
			refused.attribute_name = attribute_name
			refused.status = AttributeEvaluationResult.Status.INVALID_OPERATION
			return refused
		var settled: AttributeMutationResult = plan.result_for(attribute_name)
		effects.operations.publish_attribute_changes(plan.changed_results(), source_spec)
		return settled
	var result: AttributeMutationResult = attributes.commit_base_write(staged)
	if result.is_ok():
		effects.recompose_and_emit(source_spec)
	return result


func apply_attribute_base_delta(
	attribute_name: StringName, amount: float, source_spec: GameplayEffectSpec = null
) -> AttributeMutationResult:
	var requested: float = attributes.get_base_value(attribute_name) + amount
	return set_attribute_base(attribute_name, requested, source_spec)


## Replace base values while preserving active contributions - always
## "replace the base", never "reset the entity". A x2 buff over base 10
## shows 20; initializing the base to 50 shows 100, not 80 and not 50,
## because the buff was never touched.
func initialize_attribute_overrides(overrides: Dictionary[StringName, float]) -> void:
	for attribute_name: StringName in overrides:
		set_attribute_base(attribute_name, overrides[attribute_name])
#endregion


#region Tags
func add_tag(tag: StringName) -> void:
	if _disposed:
		return
	emit_tag_change(tag, tags.add(tag), tags.count_exact(tag))


func remove_tag(tag: StringName) -> void:
	if _composition.has_finished_disposal():
		return
	emit_tag_change(tag, tags.remove(tag), tags.count_exact(tag))


## Hold this tag exactly `count` times, whatever it is held now.
##
## By adding and removing rather than by writing the number: the count is a
## reference count, and everything watching it - a passive's requirement, an
## immunity, a trigger - is watching the signals those emit. Writing the
## field would move the number without telling anybody.
func set_tag_count(tag: StringName, count: int) -> void:
	if _disposed:
		return
	var epoch: int = effects.generation()
	var changes: Array[GameplayTagState.ChangeReceipt] = tags.stage_exact_count(tag, maxi(count, 0))
	effects.inhibition.begin_state_mutation()
	for receipt: GameplayTagState.ChangeReceipt in changes:
		if effects.generation() != epoch:
			break
		emit_tag_change(receipt.tag, int(receipt.change) as GameplayTagRuntime.Change, receipt.count_after, receipt.ancestors)
	effects.inhibition.end_state_mutation()


func clear_tag(tag: StringName) -> void:
	if _composition.has_finished_disposal():
		return
	emit_tag_change(tag, tags.clear(tag), 0)


func has_tag_exact(tag: StringName) -> bool:
	return tags.has_exact(tag)


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


func has_any_tags(query: Array[StringName]) -> bool:
	return tags.has_any(query)


func has_all_tags(query: Array[StringName]) -> bool:
	return tags.has_all(query)


## Seconds left on a tag, or INF when something grants it with no end.
func get_tag_duration_remaining(tag: StringName) -> float:
	return effects.tag_duration_remaining(tag)


## Turns left on a tag. Seconds and turns are different units and get different
## questions, so a UI cannot count a turn-based debuff down in seconds.
func get_tag_turns_remaining(tag: StringName) -> int:
	return effects.tag_turns_remaining(tag)
#endregion


#region Gameplay events
func send_gameplay_event(event: GameplayEventData) -> void:
	try_send_gameplay_event(event)


## False for invalid, unavailable or uncopyable admission. True only promises
## admission; later callbacks may retire the component or refuse an activation.
func try_send_gameplay_event(event: GameplayEventData) -> bool:
	return can_accept_gameplay() and events.dispatch(event, [], true)
#endregion


## A terminal entity cannot accept another durable write. Reuse the typed
## refusal vocabulary rather than returning a successful empty mutation.
func _retired_attribute_mutation(attribute_name: StringName) -> AttributeMutationResult:
	var refused: AttributeMutationResult = AttributeMutationResult.new()
	refused.attribute_name = attribute_name
	refused.status = AttributeEvaluationResult.Status.INVALID_OPERATION
	return refused


## Safe observation for UI and consumers that do not need live storage.
func read_attribute(attribute_name: StringName) -> AttributeData.Reading:
	var storage: AttributeData = get_attribute(attribute_name)
	return storage.reading() if storage != null else null
