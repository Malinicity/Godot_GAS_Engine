## Connection-incarnation envelope for the authenticated peer supplied by the transport.
## This is replay isolation, not encryption or proof of an account identity.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetSessionEnvelope extends RefCounted

const PREFIX: int = 231
const VERSION: int = 1
const NONCE_BYTES: int = 16
const HEADER_BYTES: int = 3
const TOKEN_BYTES: int = NONCE_BYTES * 2
const MAX_PEERS: int = 256
const RETRY_MSEC: int = 500

enum Kind { HELLO, CHALLENGE, PROOF, READY, DATA }

class Session extends RefCounted:
	var client_nonce: PackedByteArray = PackedByteArray()
	var authority_nonce: PackedByteArray = PackedByteArray()
	var ready: bool = false
	var retry_at: int = 0

	func token() -> PackedByteArray:
		var result: PackedByteArray = client_nonce.duplicate()
		result.append_array(authority_nonce)
		return result


class Reading extends RefCounted:
	var reply: PackedByteArray = PackedByteArray()
	var payload: PackedByteArray = PackedByteArray()
	var established: bool = false


var _sessions: Dictionary[int, Session] = {}


func reset() -> void:
	_sessions.clear()


func forget(peer: int) -> void:
	_sessions.erase(peer)


func ready(peer: int) -> bool:
	var session: Session = _sessions.get(peer)
	return session != null and session.ready


## Client initiates with a new unpredictable nonce after connection replacement.
func client_hello(peer: int, now: int) -> PackedByteArray:
	var session: Session = _sessions.get(peer)
	if session == null:
		if _sessions.size() >= MAX_PEERS:
			return PackedByteArray()
		session = Session.new()
		session.client_nonce = Crypto.new().generate_random_bytes(NONCE_BYTES)
		if session.client_nonce.size() != NONCE_BYTES:
			return PackedByteArray()
		_sessions[peer] = session
	if session.ready or now < session.retry_at:
		return PackedByteArray()
	session.retry_at = now + RETRY_MSEC
	return _frame(Kind.HELLO, session.client_nonce)


func wrap(peer: int, payload: PackedByteArray) -> PackedByteArray:
	if not ready(peer) or payload.is_empty() or payload.size() > GameplayNetBitWriter.MAX_BYTES:
		return PackedByteArray()
	var packet: PackedByteArray = _frame(Kind.DATA, _sessions[peer].token())
	packet.append_array(payload)
	return packet


func read(peer: int, authority: bool, packet: PackedByteArray) -> Reading:
	var result: Reading = Reading.new()
	if peer <= 0 or packet.size() < HEADER_BYTES or packet.size() > HEADER_BYTES + TOKEN_BYTES + GameplayNetBitWriter.MAX_BYTES:
		return result
	if packet[0] != PREFIX or packet[1] != VERSION:
		return result
	var body: PackedByteArray = packet.slice(HEADER_BYTES)
	var kind: int = packet[2]
	if kind == Kind.HELLO and authority:
		result.reply = _challenge(peer, body)
		return result
	var session: Session = _sessions.get(peer)
	if session == null:
		return result
	if kind == Kind.CHALLENGE and not authority:
		if not session.ready and body.size() == TOKEN_BYTES and body.slice(0, NONCE_BYTES) == session.client_nonce:
			session.authority_nonce = body.slice(NONCE_BYTES)
			result.reply = _frame(Kind.PROOF, session.token())
		return result
	if session.authority_nonce.size() != NONCE_BYTES or body.size() < TOKEN_BYTES or body.slice(0, TOKEN_BYTES) != session.token():
		return result
	if kind == Kind.PROOF and authority and body.size() == TOKEN_BYTES:
		result.established = not session.ready
		session.ready = true
		result.reply = _frame(Kind.READY, session.token())
	elif kind == Kind.READY and not authority and body.size() == TOKEN_BYTES:
		result.established = not session.ready
		session.ready = true
	elif kind == Kind.DATA and session.ready and body.size() > TOKEN_BYTES:
		result.payload = body.slice(TOKEN_BYTES)
	return result


func _challenge(peer: int, nonce: PackedByteArray) -> PackedByteArray:
	if nonce.size() != NONCE_BYTES:
		return PackedByteArray()
	var session: Session = _sessions.get(peer)
	if session != null and session.client_nonce != nonce:
		# A live connection cannot reset its replay window using a new HELLO.
		return PackedByteArray()
	if session == null:
		if _sessions.size() >= MAX_PEERS:
			return PackedByteArray()
		session = Session.new()
		session.client_nonce = nonce.duplicate()
		session.authority_nonce = Crypto.new().generate_random_bytes(NONCE_BYTES)
		if session.authority_nonce.size() != NONCE_BYTES:
			return PackedByteArray()
		_sessions[peer] = session
	return _frame(Kind.CHALLENGE, session.token())


static func _frame(kind: GameplayNetSessionEnvelope.Kind, body: PackedByteArray) -> PackedByteArray:
	var packet: PackedByteArray = PackedByteArray([PREFIX, VERSION, int(kind)])
	packet.append_array(body)
	return packet
