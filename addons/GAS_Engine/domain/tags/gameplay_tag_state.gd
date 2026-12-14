## Reference-counted gameplay tag state and the queries over it.
##
## Two upstream contracts were wrong and both are fixed here:
##
##   has_all_tags([])  returned false. "The target has every tag in an empty
##                     set" is vacuously true, and returning false made every
##                     ability with no required tags fail its own gate.
##
##   has_tag(A)        matched by bare prefix, so `Damage.Fire` matched
##                     `Damage.Firestorm` and `A` matched `AB`. The separator is
##                     part of the rule, not decoration.
##
## Pure domain state. Its inputs are canonical tag names; no filesystem, scene,
## signals, redirects or project configuration are consulted.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagState extends RefCounted

## What one mutation did, so the facade knows which signal to emit without
## re-deriving it by comparing counts.
enum Change { NONE, ADDED, INCREMENTED, DECREMENTED, REMOVED }

const SEPARATOR: String = GameplayTagFamily.SEPARATOR

## Opaque local receipt identity, never serialized and never tied to ObjectID.
class ReceiptIdentity extends RefCounted:
	pass


## Immutable-by-convention publication preimage, captured at the write.
class ChangeReceipt extends RefCounted:
	var tag: StringName = &""
	var change: GameplayTagState.Change = GameplayTagState.Change.NONE
	var count_after: int = 0
	var ancestors: Dictionary[StringName, int] = {}


var _receipt_identity: GameplayTagState.ReceiptIdentity = ReceiptIdentity.new()
var _counts: Dictionary[StringName, int] = {}
var _revision: int = 0


#region Mutation
## Increment a tag's reference count, adding it at 1 if absent.
func add(tag: StringName) -> GameplayTagState.Change:
	if tag == &"":
		return Change.NONE
	var current: StringName = tag
	invalidate_receipts()
	if _counts.has(current):
		_counts[current] += 1
		return Change.INCREMENTED
	_counts[current] = 1
	return Change.ADDED


## Decrement a tag's reference count, removing it at zero.
func remove(tag: StringName) -> GameplayTagState.Change:
	var current: StringName = tag
	if not _counts.has(current):
		return Change.NONE
	invalidate_receipts()
	_counts[current] -= 1
	if _counts[current] > 0:
		return Change.DECREMENTED
	_counts.erase(current)
	return Change.REMOVED


## Drop a tag whatever its count. Used by a cleanse, not by normal removal.
func clear(tag: StringName) -> GameplayTagState.Change:
	var current: StringName = tag
	if not _counts.has(current):
		return Change.NONE
	invalidate_receipts()
	_counts.erase(current)
	return Change.REMOVED


func clear_all() -> void:
	invalidate_receipts()
	_counts.clear()


## Global, monotonic ownership revision; conservative across unrelated tags.
func receipt_identity() -> GameplayTagState.ReceiptIdentity:
	return _receipt_identity


func revision() -> int:
	return _revision


func invalidate_receipts() -> void:
	_revision += 1


## How many times this exact tag is held.
##
## What every reference count in this engine is asking: a tag granted by two
## effects is held twice, and dropping one of them leaves it held once.
## `State` is not `State.Stunned` here, however many stunned things there are.
func count_exact(tag: StringName) -> int:
	return _counts.get(tag, 0)


## How many times this tag or anything under it is held.
##
## The question a listener on `State` is actually asking. Two effects, one
## stunning and one rooting, are two things under `State` - so `State` is held
## twice, and losing one of them does not mean the character can move.
func count(tag: StringName) -> int:
	var total: int = 0
	var current: StringName = tag
	for active: StringName in _counts:
		if is_descendant_of(active, current):
			total += _counts[active]
	return total


func active_tags() -> Array[StringName]:
	var tags: Array[StringName] = []
	for tag: StringName in _counts.keys():
		tags.append(tag)
	return tags
#endregion


#region Queries
## True only for this exact tag. `Status` does not answer for `Status.Stunned`.
func has_exact(tag: StringName) -> bool:
	return _counts.has(tag)


## True for this tag or any descendant of it.
func has(tag: StringName) -> bool:
	var current: StringName = tag
	if _counts.has(current):
		return true
	return tag_set_has(_counts.keys(), current)


## Whether any tag in `active_tags` is `requested_tag` or a descendant of it.
##
## The one hierarchical matcher, so `has()` and GameplayTagQuery can never
## disagree about what "holds a tag" means - each calls this instead of
## keeping its own copy of the loop.
static func tag_set_has(
	active_tags: Array[StringName], requested_tag: StringName
) -> bool:
	var current: StringName = requested_tag
	for active: StringName in active_tags:
		if is_descendant_of(active, current):
			return true
	return false


## Whether `candidate` is `parent` or lives under it.
##
## The separator is required: `Damage.Firestorm` is not under `Damage.Fire`,
## and `AB` is not under `A`. A bare `begins_with` gets both of those wrong.
static func is_descendant_of(candidate: StringName, parent: StringName) -> bool:
	if candidate == parent:
		return true
	return String(candidate).begins_with(String(parent) + SEPARATOR)
#endregion
