## Public ASC: ability grants, activation, input and task API over one composed entity.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@icon("res://addons/GAS_Engine/icons/gas_engine_asc.svg")
class_name AbilitySystemComponent extends AbilitySystemEffectApi

## Whether grants are switched off here, on the same terms.
func _grants_are_off() -> bool:
	return _suppressed(
		GRANT_SUPPRESSION,
		suppress_ability_grants or GasDebugOptions.ability_grants_suppressed(),
		"GAS_Engine: ability grants are suppressed on this component; each is refused."
	)


#region Abilities, input and events
## Grant an ability from its scene - the one way an ability is ever granted.
## prepare -> commit under the hood; a failed prepare frees whatever it
## instantiated rather than leaving a Node nobody owns.
func give_ability(
	ability_scene: PackedScene,
	level: float = 1.0,
	input_id: int = -1,
	source: GameplayAbilitySource = null
) -> GameplayAbilityHandle:
	if not can_accept_gameplay() or _grants_are_off():
		return GameplayAbilityHandle.new()
	return ability_runtime.give_ability(ability_scene, level, input_id, source)


## The same grant, with everything a grant can be told.
##
## The three-argument call above is what most grants are and it is unchanged.
## This is for the ones that also name an InputMap action.
func give_ability_with_options(
	ability_scene: PackedScene, options: GameplayAbilityGrantOptions
) -> GameplayAbilityHandle:
	if not can_accept_gameplay() or _grants_are_off():
		return GameplayAbilityHandle.new()
	return ability_runtime.give_ability_with_options(ability_scene, options)


## Code-first local grant: a zero-argument GameplayAbility GDScript.
## No scene file or runtime PackedScene is required.
func give_ability_script(
	script: GDScript, options: GameplayAbilityGrantOptions = null
) -> GameplayAbilityHandle:
	if not can_accept_gameplay() or _grants_are_off():
		return GameplayAbilityHandle.new()
	return ability_runtime.give_ability_script(script, options)


## What a handle was granted, or null when it names nothing here.
##
## The receipt is the identity. A running instance is a thing that exists for as
## long as one activation lasts; the grant outlives every one of them, and a
## caller holding an instance to remember which ability it meant is holding the
## shorter-lived of the two.
func get_ability_spec(handle: GameplayAbilityHandle) -> GameplayAbilitySpec:
	return ability_runtime.get_spec(handle)


## Take a grant back. False when the handle names nothing here.
func remove_ability_handle(
	handle: GameplayAbilityHandle,
	policy: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY
) -> bool:
	return ability_runtime.remove_ability(handle, policy)


## Start what a handle names, and say what happened.
##
## The result object, not a bool: "it did not start" has half a dozen reasons
## and a caller that has to guess which will guess wrong on the one that
## matters. A null context is an activation with nothing to say about itself,
## which is most of them.
func try_activate_ability_handle(
	handle: GameplayAbilityHandle, context: GameplayAbilityActivationContext = null
) -> GameplayAbilityActivationResult:
	if not can_accept_gameplay():
		return _unavailable_activation(handle)
	return ability_runtime.try_activate_with(handle, context)


static func _unavailable_activation(handle: GameplayAbilityHandle = null) -> GameplayAbilityActivationResult:
	var result: GameplayAbilityActivationResult = GameplayAbilityActivationResult.new()
	result.status = GameplayAbilityActivationResult.Status.PENDING_REMOVAL
	result.handle = handle
	result.capture_receipt()
	return result


## Whether what a handle names could start right now.
func can_activate_ability_handle(
	handle: GameplayAbilityHandle, emit_failure: bool = false
) -> bool:
	return can_accept_gameplay() and ability_runtime.can_activate_spec(
		ability_runtime.get_spec(handle), null, emit_failure
	)


## Route an input slot to a grant. False when it was never granted here.
func bind_ability_handle_to_input(
	handle: GameplayAbilityHandle, input_id: int, unbind_others: bool = true
) -> bool:
	if not can_accept_gameplay():
		return false
	var bound: bool = ability_runtime.bind_spec_to_input(
		ability_runtime.get_spec(handle), input_id, unbind_others
	)
	if bound:
		ability_spec_changed.emit(handle)
	return bound

## Deprecated: use remove_ability_handle(). Kept for a caller holding the
## running instance, and holding nothing of its own - every one of these three
## resolves the grant behind the instance and asks the door above.
## Deprecated: use remove_ability_handle(): a grant outlives its instance
func remove_ability(ability: GameplayAbility) -> void:
	remove_ability_handle(ability.get_ability_handle() if ability != null else null)

## Deprecated: use can_activate_ability_handle(). The instance it was handed is
## the one a refusal names, because that is the one the caller is waiting to
## hear about.
## Deprecated: use can_activate_ability_handle() for the same reason
func can_activate_ability(ability: GameplayAbility, emit_failure: bool = false) -> bool:
	return ability_runtime.can_activate_spec(
		ability.current_spec if ability != null else null, ability, emit_failure
	)


func cancel_abilities_with_tags(cancel_tags: Array[StringName]) -> void:
	ability_runtime.cancel_with_tags(cancel_tags)


## Grant and run once, retiring the grant when that run ends.
##
## The activation result, not a handle: the grant is gone either way, and
## what a caller needs to know is why it did not start.
func give_ability_and_activate_once(
	scene: PackedScene,
	level: float = 1.0,
	source: GameplayAbilitySource = null,
	context: GameplayEffectContext = null
) -> GameplayAbilityActivationResult:
	if not can_accept_gameplay():
		return _unavailable_activation()
	return ability_runtime.give_and_activate_once(scene, level, source, context)


## Retire this grant once nothing is still running it. False when the handle
## names nothing here.
func set_remove_ability_on_end(handle: GameplayAbilityHandle) -> bool:
	return ability_runtime.remove_ability_on_end(handle)


## Every grant on this component.
func get_ability_specs() -> Array[GameplayAbilitySpec]:
	return ability_runtime.specs()


## What this grant's cooldown is doing right now.
func get_ability_cooldown_state(handle: GameplayAbilityHandle) -> AbilityCooldownState:
	return ability_runtime.get_ability_cooldown_state(handle)


## Which input slots are held down, as this component understands it.
func get_held_inputs() -> Array[int]:
	return ability_runtime.held_inputs()


## Cancel every activation whose ability matches, leaving `excluding` alone.
func cancel_abilities_matching(
	query: GameplayTagQuery, excluding: GameplayAbilitySpec = null
) -> void:
	ability_runtime.cancel_matching_query(query, excluding)


## Cancel every activation in flight, for whatever reason is given.
func cancel_all_abilities(
	reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED
) -> void:
	ability_runtime.abort_all(reason)


## Retire every grant. Activations in flight are cancelled first.
func clear_all_abilities() -> void:
	ability_runtime.clear()

## Start every grant whose effective tags match, and answer which started.
##
## Over a snapshot of the grants: an activation can grant or retire another
## ability, and a loop reading the live list while that happens is reading a
## list that moved under it.
func try_activate_abilities_by_query(
	query: GameplayTagQuery
) -> Array[GameplayAbilityHandle]:
	var started: Array[GameplayAbilityHandle] = []
	for spec: GameplayAbilitySpec in ability_runtime.queries.specs_matching(query):
		if not can_accept_gameplay():
			break
		if ability_runtime.try_activate(spec.handle).is_ok():
			started.append(spec.handle)
	return started


## Every grant whose effective tags match, in the order they were granted.
func find_ability_specs(query: GameplayTagQuery) -> Array[GameplayAbilitySpec]:
	return ability_runtime.queries.specs_matching(query)


## The first grant bound to this input slot.
func find_ability_spec_by_input(input_id: int) -> GameplayAbilitySpec:
	return ability_runtime.queries.spec_for_input(input_id)


## The first grant of this ability script, which is what "by class" means in
## a language where a class is a script.
func find_ability_spec_by_script(script: Script) -> GameplayAbilitySpec:
	return ability_runtime.queries.spec_for_script(script)


## Retire every grant bound to this slot, and say how many went.
func clear_abilities_with_input(input_id: int) -> int:
	return ability_runtime.clear_specs_with_input(input_id)


## Block every ability whose effective tags match, until this is taken back.
##
## Counted: a cutscene and a stun that both block, and one that ends, leave
## the other's block standing. A flag would have ended both.
func block_abilities_with_query(query: GameplayTagQuery) -> void:
	ability_runtime.queries.block_with_query(query)


## Take one block back.
func unblock_abilities_with_query(query: GameplayTagQuery) -> void:
	ability_runtime.queries.unblock_with_query(query)


## Whether an outstanding external block covers this grant. Not the same
## question as whether another ability is blocking it.
func is_ability_blocked(spec: GameplayAbilitySpec) -> bool:
	return ability_runtime.queries.blocked_externally(spec)


## Which effect granted this ability, when one did.
func find_effect_handle_that_granted(
	handle: GameplayAbilityHandle
) -> GameplayEffectHandle:
	return ability_runtime.queries.effect_that_granted(handle)


## Deprecated: use bind_ability_handle_to_input().
##
## The runtime refuses and says so; the facade used to drop the answer, so a
## caller binding an ungranted ability found out only when the press reached no one.
## Deprecated: use bind_ability_handle_to_input(): a binding is on the grant
func bind_ability_to_input(
	ability: GameplayAbility, input_id: int, unbind_others: bool = true
) -> bool:
	return ability_runtime.bind_to_input(ability, input_id, unbind_others)


func ability_local_input_pressed(input_id: int) -> void:
	if can_accept_gameplay():
		ability_runtime.input_pressed(input_id)


## The same press, said by the name of an InputMap action.
##
## Beside the slot, not instead of it. A grant that carries both is reachable
## two ways and is still one grant, so a project migrating from slots to
## actions can do it one ability at a time.
func ability_local_input_action_pressed(action: StringName) -> void:
	if can_accept_gameplay():
		ability_runtime.input_action_pressed(action)


func ability_local_input_action_released(action: StringName) -> void:
	if can_accept_gameplay():
		ability_runtime.input_action_released(action)


func ability_local_input_released(input_id: int) -> void:
	if not can_accept_gameplay():
		return
	var epoch: int = ability_runtime.generation()
	ability_runtime.input_released(input_id)
	if not can_accept_gameplay() or epoch != ability_runtime.generation():
		return
	if input_id == generic_confirm_input_id and input_id != -1:
		input_confirm()
	elif input_id == generic_cancel_input_id and input_id != -1:
		input_cancel()


## Yes, from whatever said it.
##
## Tasks first and providers second, and that order is the contract: a task
## that ends the ability on confirm has to be able to, and a provider that
## confirmed first would have handed target data to an ability about to stop.
## A provider that already finished hears nothing - it is not waiting.
func input_confirm() -> void:
	if not can_accept_gameplay():
		return
	var epoch: int = ability_runtime.generation()
	var ledger: GameplayIngressLedger = command_queue.ingress
	var span: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.INPUT)
	generic_confirmed.emit()
	if can_accept_gameplay() and epoch == ability_runtime.generation():
		ability_runtime.tasks.input_confirm()
		for provider: GameplayTargetProvider in ability_runtime.queries.previewing_providers():
			if not can_accept_gameplay() or epoch != ability_runtime.generation():
				break
			if is_instance_valid(provider):
				provider.confirm()
	ledger.finish(span, true)


## And no, on the same terms.
##
## `from_remote` is what a network runtime passes when the no arrived from
## another machine, and it is the only thing that makes this door refuse
## anybody: an ability whose grant reserves termination to the authority, or
## which never said it honours a remote cancellation, does not hear it.
##
## The signal is emitted either way. A no arrived and a game listening for
## one is entitled to know; what this addon owns - the tasks and the aiming
## providers - is what the policy actually governs.
func input_cancel(from_remote: bool = false) -> void:
	if not can_accept_gameplay():
		return
	var epoch: int = ability_runtime.generation()
	var ledger: GameplayIngressLedger = command_queue.ingress
	var kind: GameplayIngressLedger.Kind = GameplayIngressLedger.Kind.REMOTE_INPUT if from_remote else GameplayIngressLedger.Kind.INPUT
	var span: GameplayIngressLedger.Span = ledger.begin(kind)
	generic_cancelled.emit()
	if can_accept_gameplay() and epoch == ability_runtime.generation():
		var deaf: Array[GameplayAbility] = ability_runtime.queries.deaf_to_remote_cancellation() if from_remote else ([] as Array[GameplayAbility])
		ability_runtime.tasks.input_cancel(deaf)
		for provider: GameplayTargetProvider in ability_runtime.queries.previewing_providers(deaf):
			if not can_accept_gameplay() or epoch != ability_runtime.generation():
				break
			if is_instance_valid(provider):
				provider.cancel()
	ledger.finish(span, true)


func register_ability_task(task: GameplayAbilityTask) -> GameplayAbilityTask:
	return ability_runtime.register_task(task)


## These two stay addressed by instance, and are not deprecated for it: a task
## belongs to one activation and target data is delivered into one, so there is
## no grant-shaped question either of them could be asked instead.
func cancel_ability_tasks(ability: GameplayAbility, reason: GameplayAbilityTask.CancelReason) -> void:
	ability_runtime.cancel_tasks_for_ability(ability, reason)


func submit_ability_target_data(ability: GameplayAbility, data: GameplayAbilityTargetData) -> void:
	ability_runtime.submit_target_data(ability, data)
#endregion


## A detached reading of a grant; mutations must use the handle-based API.
func read_ability(handle: GameplayAbilityHandle) -> GameplayAbilitySpec.Reading:
	var spec: GameplayAbilitySpec = get_ability_spec(handle)
	return spec.reading() if spec != null else null
