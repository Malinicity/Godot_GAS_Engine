## Local animation claim value; never resolves a surface or ability itself.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAnimationClaim extends RefCounted


var _surface: int = 0
var _owner: int = 0
var _activation: int = 0
var _animation: StringName = &""


func _init(surface: int, owner: int, activation: int, animation: StringName) -> void:
	_surface = surface
	_owner = owner
	_activation = activation
	_animation = animation


func surface_identity() -> int:
	return _surface


func matches(owner: int, activation: int, animation: StringName) -> bool:
	return _owner == owner and _activation == activation and _animation == animation
