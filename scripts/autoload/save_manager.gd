extends Node
## Progresso do jogador (plano mestre 10.9): JSON em user://save.json, com backup e migração por
## versão. A gravação escreve primeiro num arquivo temporário e só então troca, para um app morto no
## meio da gravação não corromper o save.
##
## Origem: save_manager.gd do projeto hyakki (mesmo autor, MIT), com o perfil deste jogo.

signal saved
signal unlocked(kind: String, id: StringName)

const PATH := "user://save.json"
const BACKUP_PATH := "user://save.bak"
const TEMP_PATH := "user://save.tmp"
## Arquivos dos testes (use_test_files): o save do jogador nunca é tocado.
const TEST_PATHS := ["user://test_save.json", "user://test_save.bak", "user://test_save.tmp"]
const VERSION := 7
## Moedas do jogo (plano mestre 4.9). Pérolas de Maré só compram cosméticos.
const CURRENCIES: Array[String] = ["credits", "orichalcum", "pearls"]

var data: Dictionary = {}
var path: String = PATH
var backup_path: String = BACKUP_PATH
var temp_path: String = TEMP_PATH
## true quando o save principal estava corrompido e o backup foi usado.
var recovered_from_backup: bool = false


func _ready() -> void:
	load_profile()


static func default_profile() -> Dictionary:
	return {
		"version": VERSION,
		"wallet": {"credits": 0, "orichalcum": 0, "pearls": 0},
		"earned": {"credits": 0, "orichalcum": 0, "pearls": 0},
		"unlocked": {"ships": ["falcon"], "wings": [], "cosmetics": [], "modes": ["campaign"], "missions": []},
		"selected": {"ship": "falcon", "secondary": "", "wings": [], "difficulty": "normal", "turbo": 1.0},
		"hangar": {"ship_levels": {"falcon": 1}, "modules": {}, "fragments": {}},
		# Por missão: {"stars": [bool x4], "best_score": int, "cleared": bool, "route": ""}.
		"missions": {},
		"story": {"prologue_seen": false, "seen": [], "endings": [], "logs": [], "glyphs": [], "abyss_records": []},
		"rescued_total": 0,
		"achievements": {},
		"stats": {"missions_played": 0, "missions_cleared": 0, "deaths": 0, "kills": 0, "grazes": 0,
				"bombs_used": 0, "tide_used": 0, "time_played": 0.0, "bosses_defeated": {}},
		"daily": {"date": "", "best_score": 0, "attempted": false, "pearls_doubled": false},
		"login": {"streak": 0, "last_date": "", "shields_left": 1},
		# "turbo": compra única do Turbo (Turbo.owned); "selected.turbo" é a velocidade escolhida. As outras
		# compras da Play entram pelo id do produto (Iap); "supporter" é derivado de "support"/"starter_pack".
		"purchases": {"supporter": false, "pending": false, "turbo": false, "support": false},
		# Consumíveis e ofertas (Iap): cargas de reviver sem anúncio, tokens já creditados, pacote inicial oferecido.
		"iap": {"revive_charges": 0, "credited": [], "starter_offered": false},
		"tutorial_done": false,
		"launches": 0,
		# Avisos dos menus (Notices): aeronaves que o jogador já viu na coleção (as outras abertas acendem "!").
		# "nodes": nós da Carta que o jogador já viu abrir (MapFlight: o voo até um nó novo toca uma vez só).
		# "reveals": naves cuja cerimônia de desbloqueio (ShipReveal) já passou: toca uma vez só por nave.
		"seen": {"ships": ["falcon"], "nodes": [], "reveals": ["falcon"]},
		# Profundímetro (AscentRecord): melhor progresso e o da última derrota por missão e modo.
		"ascent": {},
		# Maestria da arma (WeaponMastery): abates de cada arma principal, para sempre ({"pulsar": 340, ...}).
		"mastery": {},
		# Bifurcação da m2 (ForkRecord): lados já feitos por missão ({"c3m2": ["calm", "deep"]}).
		"forks": {},
	}


## Testes: passa a ler e gravar nos TEST_PATHS, começando de um perfil novo.
func use_test_files() -> void:
	path = TEST_PATHS[0]
	backup_path = TEST_PATHS[1]
	temp_path = TEST_PATHS[2]
	for file: String in TEST_PATHS:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	load_profile()


func load_profile() -> void:
	recovered_from_backup = false
	var loaded := _read(path)
	if loaded.is_empty() and FileAccess.file_exists(path):
		loaded = _read(backup_path)
		recovered_from_backup = not loaded.is_empty()
	data = migrate(loaded) if not loaded.is_empty() else default_profile()
	Iap.include_premium(data, Store.is_steam())


## Leva saves antigos para a versão atual e completa campos que faltam (idempotente).
## v1 -> v2: lista de missões secretas abertas e "Créditos" do hangar por nave (níveis já existiam).
## v2 -> v3: "ascent" (traços "Quase lá" do Profundímetro), vazio nos saves antigos.
## v3 -> v4: "seen.nodes" (nós da Carta já vistos abrir, MapFlight) com todos os nós já abertos: quem já jogava
## não vê o voo de nós antigos, só dos que abrirem daqui em diante.
## v4 -> v5: "mastery" (Maestria da arma, WeaponMastery), vazio: os abates antigos não tinham arma registrada, então
## toda arma começa no nível 1 (o total de abates da carreira em "stats" continua o mesmo).
## v5 -> v6: "forks" (lados da Bifurcação já feitos em cada m2, ForkRecord), vazio: a bifurcação é nova, nenhum lado
## foi feito antes dela; entrada que não seja dicionário de listas é limpa por ForkRecord.clean.
## v6 -> v7: "seen.reveals" (naves cuja cerimônia de desbloqueio já passou, ShipReveal) com todas as naves já abertas:
## quem já jogava não revê a cerimônia das naves antigas, só das que abrirem daqui em diante.
static func migrate(old: Dictionary) -> Dictionary:
	var seen_nodes: bool = old.get("seen") is Dictionary and (old["seen"] as Dictionary).has("nodes")
	var seen_reveals: bool = old.get("seen") is Dictionary and (old["seen"] as Dictionary).has("reveals")
	_fill_missing(old, default_profile())
	if not seen_reveals:
		old["seen"]["reveals"] = ((old["unlocked"]["ships"] as Array) if old["unlocked"]["ships"] is Array
				else []).duplicate()
	if not seen_nodes:
		old["seen"]["nodes"] = MapFlight.open_nodes(old)
	if not old["mastery"] is Dictionary:
		old["mastery"] = {}
	old["forks"] = ForkRecord.clean(old["forks"])
	# "consent" (1.17-1.18.0) nunca foi lido: a escolha de consentimento é guardada pelo próprio UMP do Google.
	old.erase("consent")
	# "Apoiar" simulado de antes do catálogo (só "supporter"): vira a compra "support".
	var purchases: Dictionary = old["purchases"]
	if bool(purchases["supporter"]) and not bool(purchases.get("starter_pack", false)):
		purchases["support"] = true
	for ship: Variant in (old["unlocked"]["ships"] as Array):
		if not (old["hangar"]["ship_levels"] as Dictionary).has(String(ship)):
			old["hangar"]["ship_levels"][String(ship)] = 1
	old["version"] = VERSION
	return old


static func _fill_missing(target: Dictionary, defaults: Dictionary) -> void:
	for key: String in defaults:
		if not target.has(key):
			target[key] = defaults[key]
		elif typeof(defaults[key]) == TYPE_DICTIONARY and typeof(target[key]) == TYPE_DICTIONARY:
			_fill_missing(target[key], defaults[key])


func save_profile() -> void:
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		Log.error("SaveManager: não abriu " + temp_path)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open("user://")
	if FileAccess.file_exists(path):
		dir.copy(path, backup_path)
	dir.rename(temp_path, path)
	saved.emit()


func reset_profile() -> void:
	data = default_profile()
	Iap.include_premium(data, Store.is_steam())
	save_profile()


func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	# JSON.parse (e não parse_string): um save corrompido é caso previsto, sem erro no log.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}


# --- Atalhos -----------------------------------------------------------------

func currency(kind: String) -> int:
	return int((data["wallet"] as Dictionary).get(kind, 0))


## Soma (ou tira, com valor negativo) uma moeda; nunca fica abaixo de zero.
func add_currency(kind: String, amount: int) -> void:
	if not kind in CURRENCIES:
		Log.error("SaveManager: moeda desconhecida " + kind)
		return
	data["wallet"][kind] = maxi(0, currency(kind) + amount)
	if amount > 0:
		data["earned"][kind] = int(data["earned"][kind]) + amount


func is_unlocked(kind: String, id: StringName) -> bool:
	return (data["unlocked"][kind] as Array).has(String(id))


func unlock(kind: String, id: StringName) -> bool:
	var list: Array = data["unlocked"][kind]
	if list.has(String(id)):
		return false
	list.append(String(id))
	unlocked.emit(kind, id)
	return true


## Registro de uma missão, criado na primeira consulta.
func mission_record(mission_id: StringName) -> Dictionary:
	var all: Dictionary = data["missions"]
	if not all.has(String(mission_id)):
		all[String(mission_id)] = {"stars": [false, false, false, false], "best_score": 0,
				"cleared": false, "route": ""}
	return all[String(mission_id)]


func stat(key: String) -> Variant:
	return data["stats"][key]


func add_stat(key: String, amount: float) -> void:
	data["stats"][key] = float(data["stats"][key]) + amount
