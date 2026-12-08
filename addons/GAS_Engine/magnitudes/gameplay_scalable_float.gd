## A single number that may optionally scale with level via a curve.
##
## Shared by ability costs now and gameplay magnitudes in a later task. It
## knows nothing about attributes, an ASC, or what the number pays for - only
## how to turn a level into a value.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayScalableFloat extends Resource

var _frozen: bool = false

@export var value: float = 0.0:
	set(next):
		if not _frozen:
			value = next

## The X axis is level; the Y axis multiplies `value`. Null means no scaling:
## the result is `value` at every level.
##
## A fresh `Curve` clamps both axes to [0, 1]: a point added beyond either
## bound is silently pulled back to it. A curve meant to be sampled past
## level 1, or to multiply past 1.0, needs its `max_domain`/`max_value`
## widened first - Godot's default, not a rule of this class.
var _curve: Curve = null

@export var scaling_curve: Curve:
	get:
		if _frozen and _curve != null:
			return _curve.duplicate(true) as Curve
		return _curve
	set(next):
		if not _frozen:
			_curve = next


## `value` at `level`, or `value` unscaled when there is no curve. Never
## mutates `scaling_curve`.
func evaluate(level: float) -> float:
	if _curve != null:
		return _curve.sample(level) * value
	return value


## Seal a detached definition copy; ordinary authoring stays editable.
func freeze_definition() -> void:
	if _frozen:
		return
	if _curve != null:
		_curve = _curve.duplicate(true) as Curve
	_frozen = true

## One native identity check for both comparison and detached capture.
static func is_builtin_definition(candidate: GameplayScalableFloat) -> bool:
	if candidate == null:
		return false
	var script: Script = candidate.get_script() as Script
	return script != null and script.get_global_name() == &"GameplayScalableFloat"


## Compare captured built-in scalar definitions rather than detached identity.
## Custom scalar subclasses retain opaque identity.
static func same_definition(left: GameplayScalableFloat, right: GameplayScalableFloat) -> bool:
	if left == right:
		return true
	if left == null or right == null or left.get_script() != right.get_script():
		return false
	if not is_builtin_definition(left):
		return false
	return left.value == right.value and _same_curve(left._curve, right._curve)


static func _same_curve(left: Curve, right: Curve) -> bool:
	if left == right:
		return true
	if left == null or right == null or left.point_count != right.point_count:
		return false
	if left.min_domain != right.min_domain or left.max_domain != right.max_domain:
		return false
	if left.min_value != right.min_value or left.max_value != right.max_value:
		return false
	for index: int in left.point_count:
		if left.get_point_position(index) != right.get_point_position(index):
			return false
		if left.get_point_left_tangent(index) != right.get_point_left_tangent(index):
			return false
		if left.get_point_right_tangent(index) != right.get_point_right_tangent(index):
			return false
		if left.get_point_left_mode(index) != right.get_point_left_mode(index):
			return false
		if left.get_point_right_mode(index) != right.get_point_right_mode(index):
			return false
	return true
