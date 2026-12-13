## One gameplay attribute: a durable base value and the effective value derived
## from it.
##
## `base_value` is NOT "the level stat that never changes". It is the durable
## underlying value after permanent and instant changes, with no active
## contributions applied. `current_value` is what the base becomes once the
## active contribution stack and the effective clamp are applied.
##
## Upstream's `base_value` setter assigned `current_value = new_value`, which
## made current a second source of truth: setting the base while a buff was
## active silently discarded the buff, and nothing ever recomputed it. Both
## values are stored here, with a local base revision for compensation. `GameplayAttributeRuntime` is the only thing
## allowed to derive one from the other, and it recomposes from scratch rather
## than replaying deltas.
##
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0

@tool
@icon("res://addons/GAS_Engine/icons/gas_engine_asc.svg")
class_name AttributeData extends Resource

## Monotonic local write revision, never authored or sent over the wire.
var _base_revision: int = 0
var _current_revision: int = 0

## The durable underlying value. Instant effects and execution calculations
## write here; active modifiers never do.
@export var base_value: float = 0.0:
	set(value):
		base_value = value
		_base_revision += 1

## Whether this attribute is a message rather than a store.
##
## Damage is the example. Nothing is ever "at 30 damage": an effect writes
## 30 into it so the set can read it, decide what it means - subtract armour,
## take it off health, count the hit - and then it is finished with. Left
## holding the number, the next effect that only wanted to read damage would
## read the last hit's.
##
## Two rules follow, and both are enforced rather than documented. It is
## returned to zero centrally, right after the set's own
## post_gameplay_effect_execute has had its say; and a lasting effect may not
## contribute to one at all, because a contribution that persists is exactly
## the state a meta attribute is defined as not having.
@export var is_meta: bool = false

## The effective value: the base plus every active contribution, clamped.
## Derived. Writing it directly bypasses the aggregator and the next
## recomposition will overwrite it.
@export var current_value: float = 0.0:
	set(value):
		current_value = value
		_current_revision += 1


func _init(initial_value: float = 0.0) -> void:
	base_value = initial_value
	current_value = initial_value


## The other place `current_value` may be written outside recomposition - a
## client applying the authority's own composed answer (AUD-08) rather than
## deriving one from contributions it may not even have been sent under
## `GameplayNetReplication.Mode.MIXED`. `GameplayAttributeRuntime` is still the
## only caller; this is where the write itself lives so it stays a one-line
## exception rather than a second place `current_value` is assigned from.
func write_current_from_replication(value: float) -> void:
	if is_finite(value):
		current_value = value


func base_revision() -> int:
	return _base_revision


func current_revision() -> int:
	return _current_revision


## An authoritative reading supersedes a prediction even if its value is
## numerically unchanged (and the normal write path elides that assignment).
func invalidate_base_receipts() -> void:
	_base_revision += 1


## Detached observation; changing this value does not write the attribute.
class Reading extends RefCounted:
	var base_value: float = 0.0
	var current_value: float = 0.0
	var is_meta: bool = false
	var base_revision: int = 0
	var current_revision: int = 0

	## Construct the complete observation in one step, with no live storage reference.
	func _init(
		base: float = 0.0, current: float = 0.0, meta: bool = false,
		base_version: int = 0, current_version: int = 0
	) -> void:
		base_value = base
		current_value = current
		is_meta = meta
		base_revision = base_version
		current_revision = current_version


func reading() -> Reading:
	return Reading.new(base_value, current_value, is_meta, _base_revision, _current_revision)
