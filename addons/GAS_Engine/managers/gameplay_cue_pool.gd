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

extends Node


const GASEngineProjectSettings = preload("res://addons/GAS_Engine/utilities/project_settings.gd")
const CueNotify = preload("res://addons/GAS_Engine/cues/gameplay_cue_notify.gd")

const CueParams = preload("res://addons/GAS_Engine/cues/gameplay_cue_params.gd")
const CueHandle = preload("res://addons/GAS_Engine/cues/gameplay_cue_handle.gd")
const CueHandler = preload("res://addons/GAS_Engine/cues/gameplay_cue_handler.gd")
const Playback = preload("res://addons/GAS_Engine/cues/gameplay_cue_playback.gd")
const CueFlags = preload("res://addons/GAS_Engine/cues/gameplay_cue_flags.gd")
const PlaybackRegistry = preload(
	"res://addons/GAS_Engine/cues/gameplay_cue_playback_registry.gd"
)
const Catalog = preload("res://addons/GAS_Engine/cues/gameplay_cue_catalog.gd")
const PoolBucket = preload("res://addons/GAS_Engine/cues/gameplay_cue_pool_bucket.gd")

## Where every caller outside this file's own closure finds this autoload -
## `get_node_or_null(AUTOLOAD_NODE_PATH)`, never the bare global identifier,
## since a caller that may run before the singleton exists (or, for the
## runtime debugger, one that must never assume a running game is even
## attached) needs a null it can check rather than a resolution error.
const AUTOLOAD_NODE_PATH: NodePath = ^"/root/GameplayCueManager"

## The method a target implements to hear about its own cues.
##
## Beside the binding, never instead of it: both receive. A target that
## wants to flash red when it is hit should not have to be the thing that
## plays the impact, and a project that binds a scene should not lose the
## chance to react in code.
const TARGET_INTERFACE_METHOD: StringName = &"handle_gameplay_cue"

## Dormant instances, one bucket per cue tag.
var _pool: Dictionary[StringName, PoolBucket] = {}


## Which persistent cues are running, keyed by handle id - the id rather
## than the handle object, so a caller's own copy still resolves. Its own
## collaborator, because resolving a tag and keeping track of what is playing
## are two jobs.
var _playbacks: PlaybackRegistry = PlaybackRegistry.new()

## What is bound to what, and which binding answers a request. Its own
## object, because a catalogue and a pool have no fields in common.
var catalog: Catalog = Catalog.new()


#region Initialization
func _ready() -> void:
	_load_registry()
	# Nothing to tick until a handler-backed persistent cue is running, and
	# a manager that processed every frame regardless would be a per-frame
	# cost every project pays for a feature most of them do not use.
	set_process(false)


## Tell every running handler playback that it is still running.
##
## The scriptless counterpart of GameplayCueNotify's own while_active: a
## RefCounted has no frame of its own, so the manager gives it one. Over a
## snapshot of the ids, because a handler is entitled to end its own cue and
## a walk over the live dictionary would then be walking something that
## changed underneath it.
func _process(_delta: float) -> void:
	_playbacks.tick_handlers()


## Fill the catalogue, and give each bound tag an empty bucket to be pooled
## into. The buckets are the manager's because the pool is.
func _load_registry() -> void:
	if not catalog.load_from_project():
		return
	for tag: StringName in catalog.scenes:
		_pool[tag] = PoolBucket.new()
#endregion


## Bind a cue scene to a tag, the way the registry does at startup.
##
## A game that builds its cues rather than listing them in a file - a sample, a
## mod, a tool previewing one - had no way to say so. The only way in was the
## pool this manager keeps to itself, which is why every test that needed a cue
## reached into it. Binding is what loading a registry does; it was never
## something only a file was allowed to do.
##
## The bucket comes with it, because a bound tag with no bucket is a cue that
## resolves and then cannot be pooled.
func bind_cue(tag: StringName, scene: PackedScene) -> bool:
	if tag == &"" or scene == null:
		return false
	if catalog.scenes.get(tag) != scene:
		catalog.flags.erase(tag)
		_discard_bucket(tag)
	catalog.scenes[tag] = scene
	if not _pool.has(tag):
		_pool[tag] = PoolBucket.new()
	return true


## Take a binding back, and everything pooled under it.
##
## The pooled instances are freed rather than dropped: they are children of
## this manager, and a bucket erased on its own leaves them parented to it
## forever, answering to a tag nothing resolves.
func unbind_cue(tag: StringName) -> bool:
	if not catalog.scenes.has(tag):
		return false
	catalog.scenes.erase(tag)
	catalog.flags.erase(tag)
	_discard_bucket(tag)
	return true


func _discard_bucket(tag: StringName) -> void:
	if not _pool.has(tag):
		return
	var retiring: PoolBucket = _pool[tag]
	_pool.erase(tag)
	for pooled: CueNotify in retiring.items:
		if is_instance_valid(pooled):
			pooled.queue_free()

#region Resolution
## Which tag actually answers a request.
##
## The cue a game announces is often more specific than the cue it has art
## for: `Cue.Damage.Fire.Critical` is a reasonable thing to say and a silly
## thing to demand a separate scene for. So a request nothing answers falls
## back up its own family - A.B.C, then A.B, then A - and the first binding
## found is the one that plays.
##
## A tag under OVERRIDE_PARENT ends that walk where it stands. With a binding
## of its own, that binding is what plays; without one, nothing plays and
## nothing further up is consulted either - which is how a project says "this
## whole branch is silent" without binding every leaf under it to an empty
## scene.
##
## Answers &"" when nothing does, which every caller already treats as "no
## cue to show for it, and gameplay carries on regardless".
## Which tag answers a request. The walk itself is the catalogue's, since it
## is a question about bindings rather than about instances.
func resolve_cue_tag(requested: StringName) -> StringName:
	return catalog.resolve(requested)
#endregion


#region Object Pooling
## Retrieve a dormant cue or instantiate a fresh one.
func _get_or_create_cue(tag: StringName) -> CueNotify:
	var pooled: CueNotify = _bucket_for(tag).take()
	if pooled != null:
		_set_cue_state(pooled, true)
		return pooled
	var made: CueNotify = _instantiate_cue(tag)
	if made != null:
		_set_cue_state(made, true)
	return made


## Build one instance of a cue, without touching the pool.
##
## Apart from `_get_or_create_cue` because preallocation needs the making
## without the taking: asking that function for instances to put INTO the pool
## takes the last one straight back out again, and the bucket never grows.
func _instantiate_cue(tag: StringName) -> CueNotify:
	var scene: PackedScene = catalog.scenes[tag]
	var raw_instance: Node = scene.instantiate()
	if not is_instance_of(raw_instance, CueNotify):
		push_error(
			"GAS_Engine: Failed to load cue '" + String(tag)
			+ "'. The root node of this scene must extend 'GameplayCueNotify'."
		)
		raw_instance.free()
		return null

	var new_cue: CueNotify = raw_instance
	new_cue.gameplay_cue_tag = tag
	new_cue.set_meta(&"_gas_origin_scene", scene)
	new_cue.cue_finished.connect(_on_cue_finished)
	return new_cue


## The bucket for a tag, created on demand. Returning a bucket rather than a
## nullable one keeps every caller from re-deciding what an absent tag means.
func _bucket_for(tag: StringName) -> PoolBucket:
	if not _pool.has(tag):
		_pool[tag] = PoolBucket.new()
	return _pool[tag]


## Called when a cue reports itself finished.
func _on_cue_finished(cue_node: CueNotify, tag: StringName) -> void:
	_forget_persistent(cue_node)
	var origin: PackedScene = cue_node.get_meta(&"_gas_origin_scene") as PackedScene if cue_node.has_meta(&"_gas_origin_scene") else null
	# The scene identity is captured at instantiation, not looked up at finish.
	# A removed/replaced binding must never receive an incompatible old Node.
	if origin == null or catalog.scenes.get(tag) != origin:
		cue_node.queue_free()
		return
	var parent: Node = cue_node.get_parent()
	if parent != null:
		parent.remove_child(cue_node)
	if not is_instance_valid(cue_node) or cue_node.is_queued_for_deletion():
		return
	_set_cue_state(cue_node, false)
	add_child(cue_node)
	if catalog.scenes.get(tag) != origin:
		cue_node.queue_free()
		return
	_bucket_for(tag).give(cue_node)


## Drop any persistent registration the node still holds.
##
## `activate_persistent_cue` is the only writer of that map and
## `deactivate_persistent_cue` was its only eraser, but a cue can leave the
## active state a third way: `finish_cue()` is a documented override point and
## nothing stops a persistent cue from reporting itself done through it. The
## node was pooled while its id stayed registered, so the next activation to
## take that instance out of the pool inherited a second, older handle - and
## deactivating through the older one ended the newer playback. Confirmed:
## `current_params` came back null on a cue that was still live.
##
## Keys are iterated from a copy, which `Dictionary.keys()` returns, so erasing
## inside the loop is safe.
func _forget_persistent(cue_node: CueNotify) -> void:
	_playbacks.forget(cue_node)


## Centralised lifecycle state. Handles process mode and visual toggling for
## any node structure, because visibility propagates to the whole subtree.
func _set_cue_state(cue: CueNotify, active: bool) -> void:
	cue.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	for child: Node in cue.get_children():
		var visual: CanvasItem = child as CanvasItem
		if visual != null:
			visual.visible = active
			continue
		var spatial: Node3D = child as Node3D
		if spatial != null:
			spatial.visible = active


## How many dormant instances are pooled for a tag. An observation point for
## tests and tools; nothing in the runtime branches on it.

## Make, ahead of time, as many of each cue as its scene asks for.
##
## Instantiating a scene is the expensive part of playing a cue, and a fight
## that needs forty impacts in its first second is forty of them during the
## fight. A project calls this when it can afford to - a loading screen, a
## level start - and never has to: every cue is made on demand otherwise.
func preallocate_from_registry() -> void:
	for tag: StringName in catalog.scenes:
		var declared: CueFlags = catalog.flags_for(tag)
		if declared == null or declared.preallocate <= 0:
			continue
		var bucket: PoolBucket = _bucket_for(tag)
		while bucket.size() < declared.preallocate:
			var made: CueNotify = _instantiate_cue(tag)
			if made == null:
				break
			_set_cue_state(made, false)
			add_child(made)
			bucket.give(made)


func get_pooled_count(tag: StringName) -> int:
	var bucket: PoolBucket = _pool.get(tag)
	return bucket.size() if bucket != null else 0
#endregion
