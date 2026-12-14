## Everything a GameplayMagnitude needs to resolve itself: which spec it
## belongs to, the source and target it may capture from, and the level its
## own scaling runs at.
##
## Bundled the same way GameplayEffectEvaluator.Request is, and for the same
## reason: one typed value instead of four loose parameters every resolve()
## override would otherwise repeat.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayMagnitudeContext extends RefCounted

var spec: GameplayEffectSpec = null
var source_asc: AbilitySystemComponent = null
var target_asc: AbilitySystemComponent = null
var level: float = 1.0
var source_reader: GameplayEvaluationReadPort = null
var target_reader: GameplayEvaluationReadPort = null


## The ordinary context: a spec, the two sides, and the spec's own level.
##
## The level is not a parameter because there has never been a caller that
## wanted a different one - a magnitude scales at the level the application
## is at, and a context saying otherwise would be a magnitude resolved for
## an application that is not happening.
static func of(
	for_spec: GameplayEffectSpec,
	from_source: AbilitySystemComponent,
	on_target: AbilitySystemComponent
) -> GameplayMagnitudeContext:
	var made: GameplayMagnitudeContext = GameplayMagnitudeContext.new()
	made.spec = for_spec
	made.source_asc = from_source
	made.target_asc = on_target
	made.level = for_spec.level if for_spec != null else 1.0
	return made


## Native fields remain for source-compatible authored calculations.
func source_reads() -> GameplayEvaluationReadPort:
	return source_reader if source_reader != null else GodotEvaluationRead.new(source_asc if is_instance_valid(source_asc) else null)


func target_reads() -> GameplayEvaluationReadPort:
	return target_reader if target_reader != null else GodotEvaluationRead.new(target_asc if is_instance_valid(target_asc) else null)


func captured(definition: GameplayAttributeCaptureDefinition) -> AttributeCaptureResult:
	return spec.resolve_capture_from(definition, source_reads(), target_reads())


func reader_for(actor: GameplayAttributeCaptureDefinition.Actor) -> GameplayEvaluationReadPort:
	return source_reads() if actor == GameplayAttributeCaptureDefinition.Actor.SOURCE else target_reads()


## Source gates read captured tags, never the current source's runtime.
static func source_requirements_match(
	query: GameplayTagQuery, captured_tags: Array[StringName]
) -> bool:
	return query == null or query.is_empty() or query.matches_tags(captured_tags)


## Only a configured target query requires a live, available read port.
static func target_requirements_match(
	query: GameplayTagQuery, reader: GameplayEvaluationReadPort
) -> bool:
	if query == null or query.is_empty():
		return true
	return reader != null and reader.is_available() and query.matches_tags(reader.held_tags())
