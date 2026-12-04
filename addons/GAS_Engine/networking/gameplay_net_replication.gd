## Reading a component's state, working out what changed, and writing it back.
##
## Three jobs that belong together because they are three views of one shape:
## what a snapshot contains decides what a delta can say, and what a delta can
## say decides what applying one is able to do.
##
## The client does not re-simulate. What arrives is the authority's answer, and
## a client that ran the same effects again to arrive at its own would get a
## second answer that drifts from the first the moment a tick lands on a
## different frame. So attributes arrive as values, tags as counts, and effects
## as a reading - which definition, how many, how long left - for a game to show
## rather than to run. The authority is the one machine that simulates.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetReplication extends RefCounted

## How much of an entity's state a given peer is told.
##
## FULL: everything, to everybody. What a co-op game wants, where every player's
##     UI shows every other player's buffs.
## MIXED: the effects go to the owner alone; everyone else gets the attributes,
##     the tags and the cues. The competitive default - what a character is
##     doing is public, the twelve modifiers behind it are not, and it is also
##     most of the bandwidth.
## MINIMAL: nobody gets the effects, not even the owner. For entities whose
##     buffs are nobody's business at all - large numbers of them, mostly.
enum Mode {
	FULL = GameplayReplicationUseCase.Mode.FULL,
	MIXED = GameplayReplicationUseCase.Mode.MIXED,
	MINIMAL = GameplayReplicationUseCase.Mode.MINIMAL,
}


## Native compatibility entry: only the adapter receives the registry.
static func snapshot_of(
	asc: AbilitySystemComponent,
	registry: GameplayNetRegistry,
	mode: GameplayNetReplication.Mode = Mode.FULL,
	for_owner: bool = true
) -> GameplayNetState:
	return snapshot_from(GodotReplicationEntity.new(asc, registry), mode, for_owner)


static func snapshot_from(
	entity: GameplayReplicationEntityPort,
	mode: GameplayNetReplication.Mode = Mode.FULL,
	for_owner: bool = true
) -> GameplayNetState:
	return GameplayReplicationUseCase.snapshot_from(
		entity, int(mode) as GameplayReplicationUseCase.Mode, for_owner
	)


static func delta_between(before: GameplayNetState, after: GameplayNetState) -> GameplayNetState:
	return GameplayReplicationUseCase.delta_between(before, after)


static func apply(state: GameplayNetState, asc: AbilitySystemComponent) -> bool:
	return apply_to(state, GodotReplicationEntity.new(asc))


static func apply_to(state: GameplayNetState, entity: GameplayReplicationEntityPort) -> bool:
	return GameplayReplicationUseCase.apply_to(state, entity)
