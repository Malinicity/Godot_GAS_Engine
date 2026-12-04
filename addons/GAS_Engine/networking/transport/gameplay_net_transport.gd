## Transport port for the network runtime. Implementations report the remote
## peer identity, reliable delivery acceptance, and connection termination.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetTransport extends RefCounted

signal packet_received(packet: PackedByteArray, from_peer: int)

## The previous authenticated connection is gone. Never forward packets from
## that connection after emitting this signal, even if its peer id is reused.
signal peer_departed(peer: int)


func send(
	_packet: PackedByteArray,
	_to_peer: int,
	_reliable: bool = true,
	_channel: int = 0
) -> bool:
	return false


func local_peer() -> int:
	return GameplayNetRegistry.NO_PEER


func peers() -> Array[int]:
	return []


func is_connected_to_network() -> bool:
	return false
