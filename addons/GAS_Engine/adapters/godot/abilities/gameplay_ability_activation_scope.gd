## Native resources and terminal result of exactly one activation. A reused
## PER_ACTOR Node never lends its next activation's authority to this scope.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityActivationScope extends RefCounted

signal settled
signal terminal(succeeded: bool)

var _identity: int = 0
var _cause: int = 0
var _owner: WeakRef = null
var _context: GameplayAbilityActivationContext = null
var _retired: bool = false
var _settled: bool = false
var _success: bool = false
var _reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.NONE
var _network_entity: int = 0
var _network_run: int = 0
var _providers: Dictionary[GameplayTargetProvider, Callable] = {}
var _cues: Dictionary[int, GameplayCueParams] = {}


func _init(ability: GameplayAbility, identity: int, context: GameplayAbilityActivationContext) -> void:
	_owner = weakref(ability)
	_identity = identity
	_cause = GameplayIngressLedger.active_id()
	_context = context


func identity() -> int:
	return _identity


func cause_id() -> int:
	return _cause


func context() -> GameplayAbilityActivationContext:
	return _context.copied() if _context != null else null


func is_open() -> bool:
	return not _retired


func is_settled() -> bool:
	return _settled


func succeeded() -> bool:
	return _settled and _success


func bind_network_run(assigned: GameplayNetActivationId) -> void:
	if _retired or assigned == null or not assigned.is_valid() or _network_run != 0:
		return
	_network_entity = assigned.entity.value
	_network_run = assigned.sequence
	for provider: GameplayTargetProvider in providers():
		_claim_provider(provider)


func _claim_provider(provider: GameplayTargetProvider) -> void:
	if _network_run != 0:
		provider.claim(GameplayNetActivationId.of(GameplayNetEntityId.of(_network_entity), _network_run))


func cancellation_reason() -> GameplayAbilityTask.CancelReason:
	return _reason


func completed() -> bool:
	if not _settled:
		await settled
	return _success


## A coroutine or external completion can retain this scope across await.
## Its commands refuse once the activation has been replaced or retired.
func _current_owner() -> GameplayAbility:
	var reference: Object = _owner.get_ref()
	var ability: GameplayAbility = reference as GameplayAbility
	return ability if not _retired and is_instance_valid(ability) and ability.is_activation_current(_identity) else null


func end_if_current(cancelled: bool = false, reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ENDED) -> bool:
	var ability: GameplayAbility = _current_owner()
	if ability == null:
		return false
	ability.end_ability(cancelled, reason)
	return true


func commit_if_current() -> AbilityCommitResult:
	var ability: GameplayAbility = _current_owner()
	return ability.commit_ability() if ability != null else null


func submit_if_current(data: GameplayAbilityTargetData) -> bool:
	var ability: GameplayAbility = _current_owner()
	if ability == null or data == null:
		return false
	ability.submit_target_data(data)
	return true


func aim(ability: GameplayAbility, provider: GameplayTargetProvider) -> void:
	if _current_owner() != ability or not is_instance_valid(provider) or provider.state != GameplayTargetProvider.State.IDLE or _providers.has(provider):
		return
	var callback: Callable = _confirmed.bind(weakref(ability), provider)
	_providers[provider] = callback
	provider.confirmed.connect(callback)
	_claim_provider(provider)
	provider.begin(ability)


func _confirmed(data: GameplayAbilityTargetData, owner: WeakRef, provider: GameplayTargetProvider) -> void:
	var reference: Object = owner.get_ref()
	var ability: GameplayAbility = reference as GameplayAbility
	if _retired or not is_instance_valid(ability) or not ability.is_activation_current(_identity) or not _providers.has(provider):
		return
	if not provider.is_choosing():
		_disconnect(provider)
	ability.submit_target_data(data)


func _disconnect(provider: GameplayTargetProvider) -> void:
	var callback: Callable = _providers.get(provider, Callable())
	_providers.erase(provider)
	if is_instance_valid(provider) and callback.is_valid() and provider.confirmed.is_connected(callback):
		provider.confirmed.disconnect(callback)


func providers() -> Array[GameplayTargetProvider]:
	var result: Array[GameplayTargetProvider] = []
	for provider: GameplayTargetProvider in _providers:
		if is_instance_valid(provider) and provider.is_choosing():
			result.append(provider)
	return result


func start_cue(owner: AbilitySystemComponent, told: GameplayCueParams) -> GameplayCueHandle:
	if _retired or not is_instance_valid(owner):
		return GameplayCueHandle.new()
	var handle: GameplayCueHandle = owner.activate_persistent_cue(told)
	if handle == null or not handle.is_valid():
		return GameplayCueHandle.new()
	if _retired:
		if is_instance_valid(owner):
			owner.deactivate_persistent_cue(handle, told)
		return GameplayCueHandle.new()
	_cues[handle.id] = told
	return handle


func stop_cue(owner: AbilitySystemComponent, handle: GameplayCueHandle) -> bool:
	if handle == null or not _cues.has(handle.id) or not is_instance_valid(owner):
		return false
	var told: GameplayCueParams = _cues[handle.id]
	_cues.erase(handle.id)
	owner.deactivate_persistent_cue(handle, told)
	return true


## Revoke authority and detach ledgers before invoking any user callback.
func retire(owner: AbilitySystemComponent) -> void:
	if _retired:
		return
	_retired = true
	for provider: GameplayTargetProvider in _providers.keys():
		_disconnect(provider)
		if is_instance_valid(provider):
			provider.cancel()
	var cues: Dictionary[int, GameplayCueParams] = _cues
	_cues = {}
	for id: int in cues:
		if not is_instance_valid(owner):
			break
		var handle: GameplayCueHandle = GameplayCueHandle.new()
		handle.id = id
		owner.deactivate_persistent_cue(handle, cues[id])


func finish(success: bool, reason: GameplayAbilityTask.CancelReason) -> void:
	if _settled:
		return
	_retired = true
	_success = success
	_reason = GameplayAbilityTask.CancelReason.NONE if success else reason
	_settled = true
	terminal.emit(_success)
	settled.emit()
