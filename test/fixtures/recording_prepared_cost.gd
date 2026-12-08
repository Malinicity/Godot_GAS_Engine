## The receipt half of RecordingCustomCost.
##
## Separate because that is the shape the engine requires: what a cost hands
## back has to know both how to take the thing and how to put it back, and the
## cost itself is a Resource an author edits.
##
## @meta_license: GAS_Engine Community Use License 1.0
class_name RecordingPreparedCost extends GameplayAbilityPreparedCustomCost

var label: StringName = &"cost"
var succeeds: bool = true
var refuses_after_mutation: bool = false


func commit() -> bool:
	RecordingCustomCost.said("commit", label)
	return succeeds


func commit_checked() -> GameplayAbilityPreparedCustomCost.CommitOutcome:
	if refuses_after_mutation:
		RecordingCustomCost.said("commit", label)
		return GameplayAbilityPreparedCustomCost.CommitOutcome.REFUSED_NEEDS_ROLLBACK
	return super.commit_checked()


func rollback() -> bool:
	RecordingCustomCost.said("rollback", label)
	return true
