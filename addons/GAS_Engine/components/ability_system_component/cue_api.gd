## Cosmetic cue admission, playback and retirement.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name AbilitySystemCueApi extends AbilitySystemStateApi

# The autoload's script declares no class_name (the singleton owns that
# global name already), so this alias is the type.
const CueManagerScript = preload("res://addons/GAS_Engine/managers/gameplay_cue_manager.gd")


#region Cues
## The autoload declares no class_name, so it is typed through its script - a
## bare Node here would make every call to it an unsafe method access. Null,
## never an engine error, when this ASC is mid-teardown and already outside
## the tree - a persistent cue's own removal can reach this from `cleanup()`,
## unlike a one-shot's `execute_cue()`, which never ran there before.
func _cue_manager() -> CueManagerScript:
	if not is_inside_tree():
		return null
	return get_node_or_null(CueManagerScript.AUTOLOAD_NODE_PATH) as CueManagerScript

## Whether cues are switched off here, said the first time it matters.
func _cues_are_off() -> bool:
	return _suppressed(
		CUE_SUPPRESSION,
		suppress_cues or GasDebugOptions.cues_suppressed(),
		"GAS_Engine: cues are suppressed on this component; none will play here."
	)


## Play a one-shot cue on this entity through the global manager.
func execute_cue(params: GameplayCueParams) -> void:
	if _disposed or params == null or _cues_are_off():
		return
	if params.target == null:
		params.target = get_effect_target()
	var manager: CueManagerScript = _cue_manager()
	if manager != null:
		manager.execute_cue(params)
	cue_executed.emit(params.cue_tag)


## Start a PERSISTENT cue's on_active/while_active. An invalid handle if
## there is no manager or no registry entry for the tag.
func activate_persistent_cue(params: GameplayCueParams) -> GameplayCueHandle:
	if _disposed or _cues_are_off():
		return GameplayCueHandle.new()
	if params == null:
		return GameplayCueHandle.new()
	if params.target == null:
		params.target = get_effect_target()
	var manager: CueManagerScript = _cue_manager()
	return manager.activate_persistent_cue(params) if manager != null else GameplayCueHandle.new()


## End and pool a PERSISTENT cue started by `activate_persistent_cue`.
## End every persistent cue running on this entity.
##
## For a character being despawned or reset: the effects and abilities that
## started them are going away with it, so nothing else is ever going to hand
## back their handles, and a cue nobody can end is a cue forever.
##
## Everything on this entity, including cues an ability started - which is the
## point of it being on the component rather than on either of them.
func remove_all_gameplay_cues() -> void:
	var manager: CueManagerScript = _cue_manager()
	if manager != null:
		manager.remove_all_cues(get_effect_target())


func deactivate_persistent_cue(handle: GameplayCueHandle, params: GameplayCueParams) -> void:
	var manager: CueManagerScript = _cue_manager()
	if manager != null:
		manager.deactivate_persistent_cue(handle, params)
#endregion
