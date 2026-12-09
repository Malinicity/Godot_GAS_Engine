## Global autoload that spawns and pools visual/audio cues.
##
## Every type this file names comes from `preload`, never from a global
## `class_name`. Godot instantiates autoloads before the global class cache is
## available on a checkout that has never been imported by the editor, so
## `var cue: GameplayCueNotify` here fails to parse with "Could not find type"
## and takes the whole boot down with it. Upstream never sees this because its
## EditorPlugin registers the autoload from inside the editor, where the cache
## already exists. This addon has to work from a clean, cache-free checkout, so
## the dependency is removed rather than worked around at the call site.
##
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0

@icon("res://addons/GAS_Engine/icons/gas_engine_asc.svg")
extends "res://addons/GAS_Engine/managers/gameplay_cue_pool.gd"

#region Cue Execution
## Spawn a cue on its target. The ASC calls this with a typed parameter object;
## an arbitrary Dictionary payload would let the caller and the cue disagree
## about every key with nothing in between to notice.
func execute_cue(params: CueParams) -> void:
	var handler: CueHandler = _handler_for(params)
	if handler != null:
		handler.on_execute(params)
		_told(params.target, params, CueNotify.Event.EXECUTED)
		return
	var cue_instance: CueNotify = _resolve_and_parent(params)
	if cue_instance != null:
		cue_instance.execute_cue(params)
	_told(params.target, params, CueNotify.Event.EXECUTED)


## Tell the target itself, when it has said it wants to hear.
##
## Duck-typed on purpose: an interface would be a class every target has to
## extend, and a target is whatever the game already had. Called even when
## nothing was bound to the tag, because "nobody has art for this yet" and
## "this did not happen" are different things and the target is entitled to
## know the difference.
func _told(target: Node, params: CueParams, event: CueNotify.Event) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not target.has_method(TARGET_INTERFACE_METHOD):
		return
	target.call(TARGET_INTERFACE_METHOD, params.cue_tag, event, params)


## The handler answering this request, or null when a scene answers it.
##
## Resolves the tag through the one walk and stamps `matched_cue_tag` the way
## the scene path does, so a cue can always tell how specific the binding that
## answered it was - regardless of which kind it turned out to be.
func _handler_for(params: CueParams) -> CueHandler:
	if params == null:
		return null
	var matched: StringName = resolve_cue_tag(params.cue_tag)
	if matched == &"" or not catalog.handlers.has(matched):
		return null
	params.matched_cue_tag = matched
	return catalog.handlers[matched]


## Take/instantiate a cue, parent it, and run its PERSISTENT on_active/
## while_active. Returns an invalid handle for a missing registry entry -
## gameplay stays correct with no cue to show for it, per this task's own
## principle.
func activate_persistent_cue(params: CueParams) -> CueHandle:
	var handle: CueHandle = CueHandle.new()
	var handler: CueHandler = _handler_for(params)
	if handler != null:
		handle.id = _begin(params, null, handler)
		handler.on_active(params)
		_told(params.target, params, CueNotify.Event.ON_ACTIVE)
		set_process(true)
		return handle

	# A cue that declares itself unique may already be running for this
	# instigator or this source. The existing handle is what comes back, so
	# whoever asked can still end it - a second handle for one running cue
	# would leave the first caller holding one that does nothing.
	var already: int = _running_id_for(params)
	if already != PlaybackRegistry.NO_PLAYBACK:
		handle.id = already
		var standing: Playback = _playbacks.get_playback(already)
		var says: CueFlags = catalog.flags_for(standing.tag)
		if standing.node != null and says != null and says.allow_multiple_on_active:
			standing.node.begin_persistent(params)
			_told(params.target, params, CueNotify.Event.ON_ACTIVE)
		return handle

	var cue_instance: CueNotify = _resolve_and_parent(params)
	if cue_instance == null:
		return handle
	handle.id = _begin(params, cue_instance, null)
	cue_instance.begin_persistent(params)
	_told(params.target, params, CueNotify.Event.ON_ACTIVE)
	return handle


## Register a running playback and answer with the handle id it lives under.
func _begin(params: CueParams, node: CueNotify, handler: CueHandler) -> int:
	var record: Playback = _described(params)
	record.node = node
	record.handler = handler
	record.params = params
	return _playbacks.begin(record)


## What a request is, as the record a playback of it would be.
##
## The same shape for the request and for the thing running, because
## uniqueness is the question of whether those two are the same cue - and a
## request described differently from a playback could not be compared to one.
func _described(params: CueParams) -> Playback:
	var record: Playback = Playback.new()
	record.tag = params.matched_cue_tag if params.matched_cue_tag != &"" else params.cue_tag
	record.target = params.target
	record.instigator = params.instigator
	record.source_object = params.source_object
	return record


## The id of a running cue this request would be a second copy of, or
## NO_PLAYBACK.
##
## Only a cue that declares itself unique can answer yes, so a project that
## never sets either flag behaves exactly as it did before they existed.
func _running_id_for(params: CueParams) -> int:
	# A request whose target is already gone is not a second copy of
	# anything, and asking would mean handing a freed instance to a typed
	# Node parameter - which the engine refuses before the comparison runs,
	# so a guard inside the comparison would never get the chance.
	if params.target == null or not is_instance_valid(params.target):
		return PlaybackRegistry.NO_PLAYBACK
	var matched: StringName = resolve_cue_tag(params.cue_tag)
	if matched == &"" or not catalog.scenes.has(matched):
		return PlaybackRegistry.NO_PLAYBACK
	var candidate: Playback = _described(params)
	candidate.tag = matched
	return _playbacks.matching(candidate, catalog.flags_for(matched))


## Ends and pools a persistent cue by its handle. A handle that no longer
## resolves - already ended, or never valid - is a no-op, never an error:
## the same "gameplay stays correct without the cue" contract as a missing
## registry entry.
func deactivate_persistent_cue(handle: CueHandle, params: CueParams) -> void:
	if handle == null:
		return
	var ending: Playback = _playbacks.end(handle.id)
	if ending == null:
		return
	set_process(_playbacks.any_handler_running())
	# Asked before the call rather than inside it: a freed instance handed to
	# a typed Node parameter is refused by the engine before the function
	# body runs, so a guard in there would never get the chance.
	if is_instance_valid(ending.target):
		_told(ending.target, params, CueNotify.Event.REMOVED)
	if ending.handler != null:
		ending.handler.on_removed(params)
		return
	if not is_instance_valid(ending.node):
		return
	ending.node.end_persistent(params)


## Resolve the registry entry, take or instantiate the instance, and (re)parent
## it under the target - the setup both one-shot and persistent activation share.
##
## `is_inside_tree` is not redundant with `is_instance_valid`. A Node that was
## never added to a tree is perfectly valid, and a cue parented under one is
## outside the tree too - so its own `get_tree()` answers null, and
## `GameplayCueNotify.execute_cue` schedules its pooling timer through exactly
## that call. Playing a cue on a detached target was therefore a null
## dereference that took the whole process down: "Cannot call method
## 'create_timer' on a null value", which in a debug build stops at the
## debugger and never returns.
##
## Refusing is the same contract a missing registry entry already has, and the
## one this addon states for itself: gameplay stays correct with no cue to show
## for it. A cue under a detached node could not have been seen anyway, and
## would never have been pooled again either.
func _resolve_and_parent(params: CueParams) -> CueNotify:
	if (
		params == null
		or not is_instance_valid(params.target)
		or not params.target.is_inside_tree()
	):
		return null

	var matched: StringName = resolve_cue_tag(params.cue_tag)
	if matched == &"":
		return null
	params.matched_cue_tag = matched

	var cue_instance: CueNotify = _get_or_create_cue(matched)
	if cue_instance == null:
		return null

	var previous_parent: Node = cue_instance.get_parent()
	if previous_parent != null:
		previous_parent.remove_child(cue_instance)
	params.target.add_child(cue_instance)
	return cue_instance
#endregion

## End every persistent cue running on one target.
##
## For a character being despawned or reset: the effects that started them
## are gone with it, so nothing else is ever going to hand back their
## handles, and an aura nobody can end is an aura forever.
func remove_all_cues(target: Node) -> void:
	for id: int in _playbacks.ids_for(target):
		var running: Playback = _playbacks.get_playback(id)
		if running == null:
			continue
		var ending: CueHandle = CueHandle.new()
		ending.id = id
		deactivate_persistent_cue(ending, running.params)


## Whether a persistent cue with this tag is running on this target.
##
## By the tag that answered rather than the tag asked for, which is the same
## rule uniqueness uses: two requests answered by one binding are one cue.
func is_cue_active(target: Node, tag: StringName) -> bool:
	return _playbacks.is_running(target, resolve_cue_tag(tag))
