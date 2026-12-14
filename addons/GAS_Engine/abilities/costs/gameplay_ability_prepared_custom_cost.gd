## A custom cost that has been worked out and not yet taken.
##
## The unit the whole transaction is built on. A cost that could only be told
## "pay" would leave the engine with nothing to undo it by, so what a cost hands
## back is an object that already knows both - what it is about to take, and how
## to put it back.
##
## There is deliberately no `pay()` that returns a bool and nothing else. A path
## like that is exactly the state this class exists to make unreachable: paid,
## and nobody holding the receipt.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityPreparedCustomCost extends RefCounted

## Explicit settlement for adapters that can fail after external mutation.
enum CommitOutcome { REFUSED_UNCHANGED, COMMITTED, REFUSED_NEEDS_ROLLBACK }

## Set by the engine when compensation is owed, including partial refusal.
var committed: bool = false


## Take it. False means nothing was taken - a commit that half-took something
## and answered false has broken the contract this object exists to keep.
func commit() -> bool:
	return false


## Compatibility for existing atomic custom costs. An adapter that can mutate
## before refusing must override this method and return REFUSED_NEEDS_ROLLBACK.
func commit_checked() -> GameplayAbilityPreparedCustomCost.CommitOutcome:
	return CommitOutcome.COMMITTED if commit() else CommitOutcome.REFUSED_UNCHANGED


## Put back exactly what was taken. Called once for either committed or
## explicitly dirty-refused costs. False becomes ROLLBACK_FAILED.
func rollback() -> bool:
	return false
