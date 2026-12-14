## The editor plugin: inspector tools, runtime debugger, and one-time
## project seeding.
##
## `project.godot` declares the GameplayCueManager autoload directly so a clean
## checkout reaches its tests without an editor, and upstream's `_enable_plugin`
## registered the same autoload again - two authorities over one singleton. The
## registration here is idempotent, so enabling the plugin cannot produce a
## duplicate, but enabling it is a deliberate decision with its own tests, not a
## side effect.
##
## Seeding the default registry resources lives here rather than in
## project_settings.gd. Doing it there required preloading both registry
## scripts, and the tag registry preloads the generator, which preloads
## project_settings back: a preload cycle. Seeding is an editor concern anyway.
##
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0

@tool
@icon("res://addons/GAS_Engine/icons/gas_engine_asc.svg")
extends EditorPlugin

const CUE_MANAGER_NAME: String = "GameplayCueManager"
const CUE_MANAGER_PATH: String = "res://addons/GAS_Engine/managers/gameplay_cue_manager.gd"
const PLUGIN_DISPLAY_NAME: String = GASEngineProjectSettings.ADDON_NAME
const PLUGIN_ICON_PATH: String = "res://addons/GAS_Engine/icons/gas_engine.svg"


## The editor's word that something on disk is not where it was.
const FILES_MOVED: StringName = &"filesystem_changed"
const EFFECT_FILTER: String = "*.tres"
const EFFECT_FILTER_NAME: String = "GameplayEffect"
const EFFECT_MENU: String = "Create Gameplay Effect"
const NEW_EFFECT_NAME: String = "new_effect.tres"
const CREATE_EFFECT_TITLE: String = "Create Gameplay Effect asset"
const EFFECT_REFUSED: String = "GAS_Engine: no effect asset was created - %s"
## Hears what a running game says about its entities.
##
## An EditorDebuggerPlugin is the only thing that can: what is happening in a
## game is in another process, and the alternative - reading an ASC out of the
## scene being edited - answers a different question. See
## GasRuntimeDebuggerPlugin.
var _runtime_debugger: GasRuntimeDebuggerPlugin = null
var _effect_panel: GameplayEffectPanelHost = null

const GameplayTagInspectorPlugin = preload("res://addons/GAS_Engine/gameplay_tag/gameplay_tag_inspector_plugin.gd")
const GameplayAttributeInspectorPlugin = preload(
	"res://addons/GAS_Engine/editor/attributes/gameplay_attribute_inspector_plugin.gd"
)
const GameplayTagQueryInspectorPlugin = preload(
	"res://addons/GAS_Engine/editor/tags/gameplay_tag_query_inspector_plugin.gd"
)

## The autoload path as ProjectSettings stores it, for the idempotence check.
const AUTOLOAD_SETTING_PREFIX: String = "autoload/"

## The star ProjectSettings puts in front of an autoload that is switched on.
const AUTOLOAD_ENABLED_PREFIX: String = "*"
const AUTOLOAD_UID_PREFIX: String = "uid://"

## What the project is only allowed to be told once: a name taken by something
## that is not this addon's cue manager.
##
## Said for that case and no other. The warning existed for every project that
## declared the singleton itself, which is the ordinary way to use this addon -
## so the one message that means somebody has a real collision was buried under
## a message that meant nothing.
const CONFLICTING_AUTOLOAD: String = (
	"GAS_Engine: '" + CUE_MANAGER_NAME
	+ "' is already declared with a different path; leaving that declaration alone."
)


## The setting the cue manager autoload is declared in.
static func autoload_setting_name() -> String:
	return AUTOLOAD_SETTING_PREFIX + CUE_MANAGER_NAME


## Whether that setting declares this addon's cue manager as a live singleton.
##
## Public because disabling the plugin asks it too: an autoload pointing
## somewhere else is not ours to take away, however the ownership marker got
## to say otherwise.
static func declares_gas_engine_cue_manager() -> bool:
	var configured: String = ProjectSettings.get_setting(autoload_setting_name(), "")
	return configured.begins_with(AUTOLOAD_ENABLED_PREFIX) and _autoload_names_gas_engine_file()


## Whether that setting names this addon's cue manager file at all, star or no
## star. Same file declared without the star is somebody switching the
## singleton off deliberately, not a collision, so it is left alone in silence.
static func _autoload_names_gas_engine_file() -> bool:
	var configured: String = ProjectSettings.get_setting(autoload_setting_name(), "")
	var path: String = configured.trim_prefix(AUTOLOAD_ENABLED_PREFIX)
	if path.begins_with(AUTOLOAD_UID_PREFIX):
		var id: int = ResourceUID.text_to_id(path)
		if not ResourceUID.has_id(id):
			return false
		path = ResourceUID.get_id_path(id)
	return path == CUE_MANAGER_PATH


## What enabling the plugin does about the cue manager autoload.
##
## Three separate consequences, decided in one place from the project as it
## stands: whether the autoload gets added, whether this plugin then owns it -
## and so may take it away again - and what, if anything, the person is told.
class Plan extends RefCounted:
	var adds: bool = false
	var owns: bool = false
	var complaint: String = ""


## Read the project and decide. Reads only: asking must not change the answer.
static func plan_for_cue_manager() -> Plan:
	var plan: Plan = Plan.new()
	if not ProjectSettings.has_setting(autoload_setting_name()):
		plan.adds = true
		plan.owns = true
		return plan
	if not _autoload_names_gas_engine_file():
		plan.complaint = CONFLICTING_AUTOLOAD
		return plan
	plan.owns = (
		declares_gas_engine_cue_manager()
		and GASEngineProjectSettings.owns_cue_manager_autoload()
	)
	return plan


## The tags a fresh tag registry is seeded with.
const EXAMPLE_TAGS: Array[String] = [
	"Example.Ability.Arrow.Impact",
	"Example.Ability.Arrow.Shoot",
	"Example.Ability.Heal.Triggered",
	"Example.Ability.Poison.Applied",
	"Example.Ability.Poison.Cast",
	"Example.Event.Damage.Critical",
	"Example.Event.Damage.Missed",
	"Example.Event.Damage.Normal",
	"Example.Event.Defend.Hit",
	"Example.State.Cooldown.Arrow",
	"Example.State.Cooldown.Poison",
]

## Whether this plugin is the one that added the cue manager autoload.
##
## Disabling GAS_Engine must never remove an autoload the project declared for
## itself. Upstream removed it unconditionally, so a project that had wired the
## singleton by hand lost it simply by turning the plugin off.
var _owns_cue_manager_autoload: bool = false

var _tag_inspector: EditorInspectorPlugin = null
var _attribute_inspector: EditorInspectorPlugin = null
var _query_inspector: EditorInspectorPlugin = null

#region Plugin Lifecycle
## Whether enabling this plugin would have to add the autoload.
##
## False when the project already declares it: the plugin then adds nothing,
## owns nothing, and removes nothing when it is disabled. Upstream registered
## unconditionally, which left two authorities over one singleton for any
## project that had declared it itself.
static func would_add_cue_manager_autoload() -> bool:
	return plan_for_cue_manager().adds


func _enable_plugin() -> void:
	var plan: Plan = plan_for_cue_manager()
	if not plan.complaint.is_empty():
		push_warning(plan.complaint)
	if plan.adds:
		add_autoload_singleton(CUE_MANAGER_NAME, CUE_MANAGER_PATH)
		plan.owns = declares_gas_engine_cue_manager()
		if plan.owns:
			GASEngineProjectSettings.set_cue_manager_autoload_owned(true)
		else:
			push_error("GAS_Engine: cue manager registration did not establish the expected autoload.")
	_owns_cue_manager_autoload = plan.owns


func _enter_tree() -> void:
	GASEngineProjectSettings.init_project_settings()
	_owns_cue_manager_autoload = (
		GASEngineProjectSettings.owns_cue_manager_autoload()
		and declares_gas_engine_cue_manager()
	)
	ensure_project_sources()

	_tag_inspector = GameplayTagInspectorPlugin.new()
	add_inspector_plugin(_tag_inspector)

	_attribute_inspector = GameplayAttributeInspectorPlugin.new()
	add_inspector_plugin(_attribute_inspector)

	_query_inspector = GameplayTagQueryInspectorPlugin.new()
	add_inspector_plugin(_query_inspector)

	GameplayAttributeCatalog.listen_to(
		EditorInterface.get_resource_filesystem(), FILES_MOVED
	)

	add_tool_menu_item(EFFECT_MENU, _ask_for_new_effect)
	_effect_panel = GameplayEffectPanelHost.new()
	_effect_panel.attach(self, EditorInterface.get_inspector())
	_runtime_debugger = GasRuntimeDebuggerPlugin.new()
	add_debugger_plugin(_runtime_debugger)


## Take back only what this plugin added.
func _disable_plugin() -> void:
	var persisted_owner: bool = GASEngineProjectSettings.owns_cue_manager_autoload()
	if not _owns_cue_manager_autoload and not persisted_owner:
		return

	if declares_gas_engine_cue_manager():
		remove_autoload_singleton(CUE_MANAGER_NAME)

	_owns_cue_manager_autoload = false
	GASEngineProjectSettings.set_cue_manager_autoload_owned(false)


func _exit_tree() -> void:
	remove_tool_menu_item(EFFECT_MENU)
	if _effect_panel != null:
		_effect_panel.detach()
		_effect_panel = null
	if _runtime_debugger != null:
		remove_debugger_plugin(_runtime_debugger)
		_runtime_debugger = null
	GameplayAttributeCatalog.stop_listening_to(
		EditorInterface.get_resource_filesystem(), FILES_MOVED
	)
	if _tag_inspector != null:
		remove_inspector_plugin(_tag_inspector)
	if _attribute_inspector != null:
		remove_inspector_plugin(_attribute_inspector)
	if _query_inspector != null:
		remove_inspector_plugin(_query_inspector)

#endregion


func _show_picker(picker: EditorFileDialog) -> void:
	EditorInterface.get_base_control().add_child(picker)
	picker.popup_file_dialog()


## Choose where a new GameplayEffect asset will live.
##
## Nothing follows the save but a filesystem scan: the inspector edits the very
## Resource this wrote, so there is no second screen for it and no second way to
## spell what an effect is.
func _ask_for_new_effect() -> void:
	var picker: EditorFileDialog = EditorFileDialog.new()
	picker.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	picker.access = EditorFileDialog.ACCESS_RESOURCES
	picker.add_filter(EFFECT_FILTER, EFFECT_FILTER_NAME)
	picker.file_selected.connect(_create_effect_at)
	picker.canceled.connect(picker.queue_free)
	picker.title = CREATE_EFFECT_TITLE
	picker.current_file = NEW_EFFECT_NAME
	_show_picker(picker)


func _create_effect_at(asset_path: String) -> void:
	var refusal: String = GameplayEffectAsset.create(asset_path)
	if not refusal.is_empty():
		push_warning(EFFECT_REFUSED % refusal)
		return

	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.edit_resource(load(asset_path))




#region Project seeding
## Create the default registry resources when they do not exist yet.
## Make sure the project has the two files its tags and cues live in.
##
## Reads, and writes only when there is nothing to read. A startup that
## re-rendered a file it had just read would canonicalise it every time the
## editor opened - losing a comment somebody added, an order they chose, and any
## shape the printer does not happen to produce. "Safe to edit by hand" has to
## survive the next restart to mean anything.
func ensure_project_sources() -> void:
	# Saved here and nowhere else: the fold records itself in a setting, and
	# ProjectSettings.save() rewrites project.godot whole - so it happens once,
	# where the cost is expected, rather than wherever a value changed.
	if GASSourceMigration.bring_project_up_to_date(EXAMPLE_TAGS):
		if ProjectSettings.save() != OK:
			push_error("GAS_Engine: could not record that the registry fold happened.")


#endregion


func _get_plugin_name() -> String:
	return PLUGIN_DISPLAY_NAME


func _get_plugin_icon() -> Texture2D:
	return GASEditorTheme.icon(PLUGIN_ICON_PATH)


