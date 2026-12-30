## Asks the router (over UPnP) to let the opponent of an online match in from the internet, and to
## say which address the opponent finds it at. Routers answer slowly, so a thread does the asking.
class_name RouterPort
extends Node

## The port is open to the internet at `address`; "" if the router does not open it.
signal answered(address: String)

const DISCOVERY_MILLISECONDS: int = 2500
## Seconds the router keeps the port open if nobody closes it; some only open ports for good.
const LEASE_SECONDS: int = 6 * 60 * 60
const MAPPING_NAME: String = "Pelota"
const PROTOCOL: String = "UDP"
## Addresses that lead no further than the own network or the provider's
const PRIVATE_NETWORKS: Array[String] = [
	"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "100.64.0.0/10", "169.254.0.0/16", "0.0.0.0/8"
]

var _upnp: UPNP
var _thread: Thread
## The port that should be open and the one that is, 0 for none
var _wanted_port: int = 0
var _open_port: int = 0
var _address: String = ""


func _exit_tree() -> void:
	if _thread:
		_thread.wait_to_finish()
	if _open_port != 0:
		_upnp.delete_port_mapping(_open_port, PROTOCOL)


## Opens `port`; `answered` says whether it worked.
func open(port: int) -> void:
	_wanted_port = port
	if _open_port == port and not _thread:
		answered.emit(_address)
		return
	_ask_next()


## Closes the port again.
func close() -> void:
	_wanted_port = 0
	_ask_next()


## Asks the router for what is wanted, one thing after the other.
func _ask_next() -> void:
	if _thread or _wanted_port == _open_port:
		return
	_thread = Thread.new()
	if _open_port != 0:
		_thread.start(_close_port.bind(_upnp, _open_port))
	else:
		_thread.start(_ask_to_open.bind(_wanted_port))


## Whether the internet leads to `address`.
static func is_public(address: String) -> bool:
	if not address.is_valid_ip_address() or ":" in address:
		return false
	return not PRIVATE_NETWORKS.any(
		func(network: String) -> bool:
			var bits: int = 32 - int(network.get_slice("/", 1))
			return _number(address) >> bits == _number(network.get_slice("/", 0)) >> bits
	)


static func _number(address: String) -> int:
	var number: int = 0
	for part in address.split("."):
		number = number << 8 | int(part)
	return number


## Runs in the thread.
func _ask_to_open(port: int) -> void:
	var upnp := UPNP.new()
	var address: String = ""
	if upnp.discover(DISCOVERY_MILLISECONDS) == UPNP.UPNP_RESULT_SUCCESS:
		var gateway: UPNPDevice = upnp.get_gateway()
		if gateway and gateway.is_valid_gateway() and _add_mapping(upnp, port):
			address = upnp.query_external_address()
			if not is_public(address):
				upnp.delete_port_mapping(port, PROTOCOL)
				address = ""
	_on_asked_to_open.call_deferred(upnp, port, address)


## Runs in the thread.
static func _add_mapping(upnp: UPNP, port: int) -> bool:
	for seconds: int in [LEASE_SECONDS, 0]:
		var result: int = upnp.add_port_mapping(port, port, MAPPING_NAME, PROTOCOL, seconds)
		if result == UPNP.UPNP_RESULT_SUCCESS:
			return true
	return false


func _on_asked_to_open(upnp: UPNP, port: int, address: String) -> void:
	_finish_thread()
	if not address.is_empty():
		_upnp = upnp
		_open_port = port
	_address = address
	if _wanted_port != port:
		_ask_next()
		return
	_wanted_port = _open_port
	answered.emit(address)


## Runs in the thread.
func _close_port(upnp: UPNP, port: int) -> void:
	upnp.delete_port_mapping(port, PROTOCOL)
	_on_closed.call_deferred()


func _on_closed() -> void:
	_finish_thread()
	_open_port = 0
	_ask_next()


func _finish_thread() -> void:
	_thread.wait_to_finish()
	_thread = null
