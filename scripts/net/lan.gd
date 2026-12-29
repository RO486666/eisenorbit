class_name Lan
extends Node
## Multiplayer im selben WLAN: Spiele finden, verbinden, Lobby und die Leitung während des Gefechts.
##
## Ein Gerät eröffnet das Spiel und ist der Gastgeber, bis zu drei andere treten bei. Wer sucht, fragt per
## UDP alle Geräte im Netz, der Gastgeber antwortet. Alles Weitere läuft über TCP. Ins Internet geht nichts.

signal changed                       ## Liste der Spiele oder Lobby ist neu
signal begun(cfg: Dictionary)        ## Mitspieler: Das Gefecht ist da, siehe link
signal lost(why: String)             ## Mitspieler: Verbindung weg

enum Role { OFF, SEEK, HOST, GUEST }

const PORT := 45454
const ASK := "EISENORBIT?"
const PATIENCE := 25000              ## so viele Millisekunden darf jemand schweigen
const MOST := 40000000               ## größer darf eine Nachricht nicht werden

static var me: Lan

var role := Role.OFF
var games := {}                      ## Adresse -> was der Gastgeber über sein Spiel sagt
var peers: Array[Peer] = []          ## Gastgeber: verbundene Mitspieler, in der Reihenfolge ihrer Plätze
var lobby := {}                      ## Mitspieler: was der Gastgeber eingestellt hat
var link: Link
var view: BattleView                 ## Gastgeber: das laufende Gefecht
var running := false
var trouble := ""                    ## warum es nicht ging

var _tcp: TCPServer
var _udp := PacketPeerUDP.new()
var _pipe: Peer                      ## Mitspieler: Leitung zum Gastgeber
var _asked := -10000
var _joining := ""

class Peer:
	var tcp: StreamPeerTCP
	var name := ""
	var id := ""
	var faction := 0
	var team := -1               ## im laufenden Gefecht
	var ack := 0                 ## so weit ist er schon
	var known := false
	var heard := 0
	var spoke := 0
	var gone := false
	var _in := PackedByteArray()
	var _out := PackedByteArray()

	func _init(t: StreamPeerTCP) -> void:
		tcp = t
		heard = Time.get_ticks_msec()

	func send(v: Variant) -> void:
		var raw := var_to_bytes(v)
		var head := PackedByteArray()
		head.resize(8)
		var pack := raw.compress(FileAccess.COMPRESSION_ZSTD) if raw.size() > 900 else raw
		head.encode_u32(0, pack.size())
		head.encode_u32(4, raw.size() if raw.size() > 900 else 0)
		_out.append_array(head)
		_out.append_array(pack)
		spoke = Time.get_ticks_msec()
		_push()

	func _push() -> void:
		if _out.is_empty() or tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return
		var r := tcp.put_partial_data(_out)
		if r[0] != OK:
			gone = true
		elif r[1] > 0:
			_out = _out.slice(r[1])

	## Alles, was seit dem letzten Mal ankam.
	func hear() -> Array:
		var out := []
		tcp.poll()
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTING:
			return out
		if st != StreamPeerTCP.STATUS_CONNECTED:
			gone = true
			return out
		var n := tcp.get_available_bytes()
		if n > 0:
			var r := tcp.get_partial_data(n)
			if r[0] != OK:
				gone = true
				return out
			_in.append_array(r[1])
			heard = Time.get_ticks_msec()
		var at := 0
		while _in.size() - at >= 8:
			var size := _in.decode_u32(at)
			var full := _in.decode_u32(at + 4)
			if size > MOST or full > MOST:
				gone = true
				return out
			if _in.size() - at - 8 < size:
				break
			var body := _in.slice(at + 8, at + 8 + size)
			at += 8 + size
			if full > 0:
				body = body.decompress(full, FileAccess.COMPRESSION_ZSTD)
			var v: Variant = bytes_to_var(body)
			if v is Array and not v.is_empty():
				out.append(v)
		if at > 0:
			_in = _in.slice(at)
		_push()
		return out


func _init() -> void:
	me = self
	process_priority = -10   # vor dem Gefecht: Was da ist, zählt schon in diesem Bild.


# ------------------------------------------------------------------ Suchen

func seek() -> void:
	close()
	role = Role.SEEK
	_udp.bind(0)
	_udp.set_broadcast_enabled(true)
	_asked = -10000


## Fragt jede Adresse im eigenen Netz. Der Rundruf allein reicht nicht, manche Handys und Router schlucken ihn.
func _ask() -> void:
	_asked = Time.get_ticks_msec()
	var q := ASK.to_utf8_buffer()
	var nets := {}
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			nets[a.substr(0, a.rfind(".") + 1)] = true
	_udp.set_dest_address("255.255.255.255", PORT)
	_udp.put_packet(q)
	_udp.set_dest_address("127.0.0.1", PORT)
	_udp.put_packet(q)
	for net: String in nets:
		for i in range(1, 255):
			_udp.set_dest_address(net + str(i), PORT)
			_udp.put_packet(q)


func _seek_step() -> void:
	var now := Time.get_ticks_msec()
	if now - _asked > 2500:
		_ask()
	var news := false
	while _udp.get_available_packet_count() > 0:
		var v: Variant = bytes_to_var(_udp.get_packet())
		var ip := _udp.get_packet_ip()
		if v is Array and v.size() == 7 and v[0] == ASK and ip != "":
			var had: Dictionary = games.get(ip, {})
			var g := {"id": str(v[1]), "name": str(v[2]).left(24), "title": str(v[3]).left(60), "version": str(v[4]), "players": int(v[5]), "running": bool(v[6]), "seen": now}
			# Der eigene PC meldet sich unter mehreren Adressen, ein Eintrag reicht.
			if not games.has(ip) and games.values().any(func(o: Dictionary) -> bool: return o.id == g.id):
				continue
			news = news or had.is_empty() or had.players != g.players or had.running != g.running or had.title != g.title
			games[ip] = g
	for ip: String in games.keys():
		if now - games[ip].seen > 7000:
			games.erase(ip)
			news = true
	if news:
		changed.emit()


# ------------------------------------------------------------------ Gastgeber

## Eröffnet ein Spiel. Falsch: Der Anschluss ist belegt.
func open() -> bool:
	close()
	_tcp = TCPServer.new()
	if _tcp.listen(PORT) != OK or _udp.bind(PORT) != OK:
		trouble = "Auf diesem Gerät läuft schon ein Spiel"
		close()
		return false
	role = Role.HOST
	return true


func _host_step() -> void:
	while _udp.get_available_packet_count() > 0:
		if _udp.get_packet().get_string_from_utf8() == ASK:
			_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
			_udp.put_packet(var_to_bytes([ASK, my_id(), my_name(), lobby.get("title", ""), Updater.version, 1 + peers.size(), running]))
	while _tcp.is_connection_available():
		var t := _tcp.take_connection()
		t.set_no_delay(true)
		peers.append(Peer.new(t))
	var now := Time.get_ticks_msec()
	for p: Peer in peers.duplicate():
		for m: Array in p.hear():
			_from_guest(p, m)
		if now - p.spoke > 1000 and p.known:
			p.send(["ping"])
		if p.gone or now - p.heard > PATIENCE or not p.known and now - p.heard > 5000:
			_drop(p)


func _from_guest(p: Peer, m: Array) -> void:
	match m[0]:
		"hi" when m.size() == 5 and not p.known:
			p.name = str(m[1]).left(24)
			p.id = str(m[2])
			p.faction = clampi(int(m[3]), 0, 2)
			var why := ""
			if str(m[4]) != Updater.version:
				why = "Ihr habt verschiedene Versionen: hier %s, dort %s. Bitte beide aktualisieren" % [m[4], Updater.version]
			elif running:
				p.team = link_team(p.id)
				if p.team < 0:
					why = "Das Gefecht läuft schon"
			elif peers.filter(func(o: Peer) -> bool: return o.known).size() >= 3:
				why = "Das Spiel ist schon voll"
			if why != "":
				p.send(["no", why])
				peers.erase(p)
				_farewell.append(p)
				return
			p.known = true
			if running:
				view.hand_back(p.team)
				_start(p)
				view.hud.toast("%s ist wieder da" % p.name, Kit.GREEN, 3.0)
			else:
				changed.emit()
		"faction" when m.size() == 2 and not running:
			p.faction = clampi(int(m[1]), 0, 2)
			changed.emit()
		"ack" when m.size() == 2:
			p.ack = int(m[1])
		"call" when m.size() == 2 and m[1] is Array and running and p.team >= 0 and link != null and p.ack > 0:
			link.order(p.team, m[1])
		"bye":
			p.gone = true


var _farewell: Array[Peer] = []      ## bekommen noch gesagt, warum es nicht geht
var _teams := {}                     ## Kennung eines Mitspielers -> seine Mannschaft im laufenden Gefecht


## Mannschaft, die diesem Gerät gehört hat, bevor die Verbindung abriss. -1: keine.
func link_team(id: String) -> int:
	var t: int = _teams.get(id, -1)
	if t < 0 or view == null or not view.sim.teams[t].alive or peers.any(func(o: Peer) -> bool: return o.known and o.team == t):
		return -1
	return t


func _drop(p: Peer) -> void:
	peers.erase(p)
	p.tcp.disconnect_from_host()
	if running and p.team >= 0 and view != null and not view.over:
		view.take_over(p.team)
		view.hud.toast("%s ist weg, die KI übernimmt. Die Flotte wartet, falls die Verbindung zurückkommt" % p.name, Kit.GOLD, 5.0)
	if p.known:
		changed.emit()


## Erzählt allen, was gerade eingestellt ist.
func show(info: Dictionary) -> void:
	lobby = info
	for i in peers.size():
		if peers[i].known:
			peers[i].send(["lobby", info, i + 1])


func guests() -> Array[Peer]:
	return peers.filter(func(p: Peer) -> bool: return p.known)


## Das Gefecht steht: Jeder Mitspieler bekommt es ganz, danach Schritt für Schritt.
func launch(v: BattleView) -> void:
	view = v
	link = v.link
	running = true
	link.sim = v.sim
	v.sim.link = link
	link.send = func(packet: Array) -> void:
		for p in peers:
			if p.team >= 0:
				p.send(["step", packet])
	link.lag = func() -> int:
		var least := v.sim.tick
		for p in peers:
			if p.team >= 0:
				least = mini(least, p.ack)
		return least
	_teams.clear()
	var i := 0
	for p in guests():
		i += 1
		p.team = i
		_teams[p.id] = i
		_start(p)


func _start(p: Peer) -> void:
	p.ack = view.sim.tick
	p.send(["start", link.picture(view.cfg), p.team, view.sim.tick])


## Das Gefecht ist vorbei, alle kommen zurück in die Lobby.
func rest() -> void:
	running = false
	view = null
	link = null
	for p in peers:
		p.team = -1


# ------------------------------------------------------------------ Mitspieler

func join(ip: String) -> void:
	close()
	role = Role.GUEST
	_joining = ip
	var t := StreamPeerTCP.new()
	if t.connect_to_host(ip, PORT) != OK:
		_fail("Keine Verbindung")
		return
	_pipe = Peer.new(t)


func _guest_step() -> void:
	if _pipe == null:
		return
	var now := Time.get_ticks_msec()
	var list := _pipe.hear()
	if not _pipe.known and _pipe.tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		_pipe.known = true
		_pipe.tcp.set_no_delay(true)
		_pipe.send(["hi", my_name(), my_id(), clampi(App.settings.faction, 0, 2), Updater.version])
	for m: Array in list:
		match m[0]:
			"no":
				_fail(str(m[1]))
				return
			"lobby":
				lobby = m[1]
				lobby.you = m[2]
				changed.emit()
			"start":
				link = Link.new()
				var cfg := link.build(m[1], m[2])
				link.send = func(call: Array) -> void: _pipe.send(["call", call])
				link.sim.tick = m[3]
				running = true
				_pipe.send(["ack", maxi(1, m[3])])
				begun.emit(cfg)
			"step":
				if link != null:
					link.inbox.append(m[1])
			"end":
				_fail("Der Gastgeber hat das Spiel beendet")
				return
	if running and link != null and now - _pipe.spoke > 150:
		_pipe.send(["ack", maxi(1, link.sim.tick)])
	elif now - _pipe.spoke > 1000 and _pipe.known:
		_pipe.send(["ping"])
	if _pipe.gone or now - _pipe.heard > (PATIENCE if _pipe.known else 6000):
		_fail("Die Verbindung zum Gastgeber ist abgerissen" if _pipe.known else "Das andere Gerät antwortet nicht. Am PC muss die Firewall das Spiel zulassen")


func choose(faction: int) -> void:
	if _pipe != null:
		_pipe.send(["faction", faction])


func _fail(why: String) -> void:
	trouble = why
	close()
	lost.emit(why)


# ------------------------------------------------------------------ Allgemein

func _process(_dt: float) -> void:
	match role:
		Role.SEEK:
			_seek_step()
		Role.HOST:
			_host_step()
		Role.GUEST:
			_guest_step()
	for p: Peer in _farewell.duplicate():
		p.hear()
		if p.gone or Time.get_ticks_msec() - p.spoke > 1500:
			p.tcp.disconnect_from_host()
			_farewell.erase(p)


func close() -> void:
	for p in peers:
		p.send(["end"])
		_farewell.append(p)
	if _pipe != null and not _pipe.gone:
		_pipe.send(["bye"])
		_farewell.append(_pipe)
	_pipe = null
	peers = []
	if _tcp != null:
		_tcp.stop()
		_tcp = null
	_udp.close()
	games.clear()
	lobby = {}
	link = null
	view = null
	running = false
	_teams.clear()
	role = Role.OFF


## So heißt dieses Gerät bei den anderen.
static func my_name() -> String:
	var who := OS.get_environment("USERNAME") if Desk.on else OS.get_model_name()
	if who == "" or who == "GenericDevice":
		who = "PC" if Desk.on else "Handy"
	return who.left(1).to_upper() + who.substr(1, 17)


## Zufällige Kennung, solange das Spiel offen ist. Damit findet nach einem Abriss jeder seine Flotte wieder.
static func my_id() -> String:
	if _id == "":
		_id = "%08x%08x" % [randi(), randi()]
	return _id

static var _id := ""
