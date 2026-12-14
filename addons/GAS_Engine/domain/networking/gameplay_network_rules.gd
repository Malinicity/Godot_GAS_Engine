## Scalar network ability policies; independent of authored instances and transport.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetworkRules extends RefCounted


enum Execution { LOCAL_ONLY, LOCAL_PREDICTED, SERVER_INITIATED, SERVER_ONLY }
enum Security { CLIENT_OR_SERVER, SERVER_ONLY_EXECUTION, SERVER_ONLY_TERMINATION, SERVER_ONLY }
enum Start { RUN_NOW, PREDICT_AND_ASK, ASK_AND_WAIT, REFUSED }

const CLIENT_START: Array[GameplayNetworkRules.Start] = [
	Start.RUN_NOW,
	Start.PREDICT_AND_ASK,
	Start.ASK_AND_WAIT,
	Start.REFUSED,
]


static func start_for(authority: bool, policy: GameplayNetworkRules.Execution) -> GameplayNetworkRules.Start:
	if authority:
		return Start.RUN_NOW
	var index: int = int(policy)
	if index < 0 or index >= CLIENT_START.size():
		return Start.REFUSED
	return CLIENT_START[index]


static func honours_request(owns_entity: bool, policy: GameplayNetworkRules.Execution) -> bool:
	return owns_entity and start_for(false, policy) != Start.REFUSED


static func accepts_remote_start(policy: GameplayNetworkRules.Security) -> bool:
	return policy == Security.CLIENT_OR_SERVER or policy == Security.SERVER_ONLY_TERMINATION


static func accepts_remote_end(policy: GameplayNetworkRules.Security, respects_cancellation: bool) -> bool:
	return respects_cancellation and (
		policy == Security.CLIENT_OR_SERVER or policy == Security.SERVER_ONLY_EXECUTION
	)
