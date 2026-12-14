## Rules for valid activation and networked source policies.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayGrantPolicy extends RefCounted


static func accepts_instancing(passive: bool, per_execution: bool) -> bool:
	return not (passive and per_execution)


static func accepts_source(has_scene: bool, networked: bool, has_script_path: bool) -> bool:
	return has_scene or not networked or has_script_path
