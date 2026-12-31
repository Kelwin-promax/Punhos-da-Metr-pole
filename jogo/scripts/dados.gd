extends Node
## Progresso do jogador, loja, rivais e controles.

# os testes usam um arquivo só deles e nunca tocam no progresso real
var ARQUIVO := "user://progresso.cfg" if OS.get_cmdline_user_args().is_empty() else "user://teste_%d.cfg" % OS.get_process_id()
const CHAVES := ["forca", "vel", "treino_forca", "treino_vel", "dinheiro", "derrotados", "boost_mult", "boost_tempo", "mult_infinito", "impact_frames", "historia", "narracao"]

const TITULOS := [[1, "Iniciante"], [3, "Lutador de Rua"], [6, "Guerreiro"], [10, "Mestre"], [16, "Lenda"]]

const PODERES := [
	[1, "quebra caixotes, lixeiras, barris e bonecos"],
	[3, "arranca bancos, postes e hidrantes"],
	[4, "quebra árvores e vitrines; o fim do combo gera onda de choque"],
	[5, "destrói carros e levanta pedras"],
	[6, "levanta um CARRO; quebra o chafariz"],
	[7, "abre buracos nas paredes (maiores com mais força)"],
	[9, "o fim do combo abre crateras"],
]

const ESTEROIDES := [
	{"nome": "Soro Verde", "preco": 80, "mult": 2.0, "tempo": 90.0},
	{"nome": "Anabol X", "preco": 180, "mult": 3.0, "tempo": 120.0},
	{"nome": "Fórmula Titã", "preco": 450, "mult": 5.0, "tempo": 120.0},
]

const RIVAIS := [
	{"id": "tico", "nome": "Tico Faísca", "nivel": 1, "forca": 1, "vel": 2, "res": 1, "escala": 0.92,
		"fala": "Vou ser o mais forte do bairro!"},
	{"id": "nara", "nome": "Nara Vendaval", "nivel": 3, "forca": 3, "vel": 6, "res": 2, "escala": 0.95,
		"fala": "Você nem vai me ver chegando."},
	{"id": "brutus", "nome": "Brutus Muralha", "nivel": 6, "forca": 7, "vel": 2, "res": 7, "escala": 1.15,
		"fala": "Eu levanto carro no café da manhã."},
	{"id": "zeca", "nome": "Zeca Trovão", "nivel": 9, "forca": 8, "vel": 8, "res": 6, "escala": 1.03,
		"fala": "Essa rua é minha."},
	{"id": "vulcano", "nome": "Vulcano", "nivel": 12, "forca": 12, "vel": 7, "res": 9, "escala": 1.10,
		"fala": "Vai sobrar só poeira dessa cidade."},
	{"id": "mestre", "nome": "Mestre Aurelio", "nivel": 16, "forca": 15, "vel": 12, "res": 12, "escala": 1.02,
		"fala": "Mostre o que o treino fez de você."},
]

const EXTRAS := ["Beto Marreta", "Lia Relâmpago", "Dudu Concreto", "Caio Navalha", "Rita Trovoada", "Tonho Guindaste",
	"Sara Cometa", "Nico Asfalto", "Jura Rochedo", "Vini Faísca", "Kátia Furacão", "Bira Martelo", "Léo Sombra", "Duda Pantera",
	"Mauro Bigorna", "Iara Tempestade", "Chico Bueiro", "Zuleica Lodo", "Rato Velho", "Tião Cano", "Nina Neblina", "Jairo Ferrugem",
	"Olga Correnteza", "Barão do Esgoto"]
const FALAS := ["Você está na minha área.", "Mostra o que sabe.", "Hoje eu estava querendo briga.", "Vai se arrepender."]

## Aparece quando todos os NPCs caem. Nível acima de qualquer outro (o mais forte da rua tem 20).
const DONO := {"id": "dono", "nome": "Barão Anabol", "nivel": 60, "forca": 45, "vel": 12, "res": 55, "escala": 2.5,
	"fala": "Você quebrou meus clientes. Agora eu quebro você."}

## Equipe que lidera a invasão; fica na cidade depois do fim da demo.
const ALIENS := [
	{"id": "alien0", "modelo": "capitao", "nome": "Capitão Zhar", "nivel": 120, "forca": 95, "vel": 24, "res": 90, "escala": 1.45, "fala": "Encontramos você."},
	{"id": "alien1", "modelo": "alien", "nome": "Krull", "nivel": 80, "forca": 60, "vel": 16, "res": 60, "escala": 1.32, "fala": "Alvo localizado."},
	{"id": "alien2", "modelo": "alien", "nome": "Vexx", "nivel": 85, "forca": 65, "vel": 20, "res": 60, "escala": 1.25, "fala": "Resistir é inútil."},
	{"id": "alien3", "modelo": "alien", "nome": "Orgon", "nivel": 90, "forca": 72, "vel": 14, "res": 75, "escala": 1.40, "fala": "Pequeno demais."},
	{"id": "alien4", "modelo": "alien", "nome": "Threx", "nivel": 95, "forca": 78, "vel": 20, "res": 70, "escala": 1.30, "fala": "O capitão quer você vivo."},
]

var mult_infinito := 1.0 # 100 ao vencer o dono; dobra a cada vitória depois disso
var npcs: Array = [] # os 6 rivais principais e mais 24: cinco vezes mais gente
var forca := 1
var vel := 1
var treino_forca := 0.0
var treino_vel := 0.0
var dinheiro := 0
var derrotados: Array = [] # ids dos rivais já vencidos
var boost_mult := 1.0
var boost_tempo := 0.0
var impact_frames := true
var narracao := true     # voz do narrador nas cenas
var historia: Array = [] # capítulos já contados
var nivel: int:
	get:
		return 1 + int((forca - 1 + vel - 1) / 2.0) + derrotados.size()
var res: int:
	get:
		return 1 + int(nivel * 0.7)
var _sujo := 0.0


func _ready() -> void:
	_criar_npcs()
	_criar_controles()
	carregar()


func _process(delta: float) -> void:
	if boost_tempo > 0.0:
		boost_tempo -= delta
		if boost_tempo <= 0.0:
			boost_tempo = 0.0
			boost_mult = 1.0
	if _sujo > 0.0:
		_sujo -= delta
		if _sujo <= 0.0:
			salvar()


func _criar_npcs() -> void:
	npcs = RIVAIS.duplicate()
	var modelos := ["tico", "nara", "brutus", "zeca", "vulcano", "mestre"]
	for i in EXTRAS.size():
		var n := 1 + int(i * 0.85)
		var m: String = modelos[(i * 5 + 1) % 6]
		npcs.append({"id": "npc%d" % i, "modelo": m, "nome": EXTRAS[i], "nivel": n, "forca": maxi(1, roundi(n * (1.15 if m == "brutus" else 0.9))),
			"vel": maxi(1, roundi(n * (1.1 if m == "nara" else 0.6))), "res": maxi(1, roundi(n * 0.7)),
			"escala": 0.92 + (i * 7 % 10) * 0.025, "fala": FALAS[i % FALAS.size()]})


## Registra a vitória e devolve true se ela é nova.
func vencer(id: String) -> bool:
	if id in derrotados:
		return false
	derrotados.append(id)
	if id == "dono":
		mult_infinito = 100.0
	elif mult_infinito > 1.0:
		mult_infinito *= 2.0
	return true


func npcs_vencidos() -> int:
	return npcs.filter(func(d): return d.id in derrotados).size()


func venceu_todos() -> bool:
	return npcs_vencidos() == npcs.size()


func titulo(n: int) -> String:
	var t: String = TITULOS[0][1]
	for par in TITULOS:
		if n >= par[0]:
			t = par[1]
	return t


func custo_forca() -> float:
	return 8.0 + forca * 4.0


func custo_vel() -> float:
	return 12.0 + vel * 6.0


## Ganho de treino (os esteroides multiplicam). Devolve o que subiu.
func treinar(f: float, v: float) -> Array:
	var subiu := []
	treino_forca += f * boost_mult * mult_infinito
	treino_vel += v * boost_mult * mult_infinito
	while treino_forca >= custo_forca():
		treino_forca -= custo_forca()
		forca += 1
		subiu.append("FORÇA %d!" % forca)
	while treino_vel >= custo_vel():
		treino_vel -= custo_vel()
		vel += 1
		subiu.append("VELOCIDADE %d!" % vel)
	if not subiu.is_empty():
		salvar()
	elif _sujo <= 0.0:
		_sujo = 3.0
	return subiu


## As doses se somam: x2 e depois x3 dão x5, e o tempo de uma soma com o da outra.
func comprar(i: int) -> bool:
	var item: Dictionary = ESTEROIDES[i]
	if dinheiro < item.preco:
		return false
	dinheiro -= item.preco
	boost_mult = boost_mult + item.mult if boost_tempo > 0.0 else item.mult
	boost_tempo += item.tempo
	salvar()
	return true


func salvar() -> void:
	var c := ConfigFile.new()
	for chave in CHAVES:
		c.set_value("jogador", chave, get(chave))
	c.save(ARQUIVO)


func carregar() -> void:
	var c := ConfigFile.new()
	if c.load(ARQUIVO) != OK:
		return
	for chave in CHAVES:
		set(chave, c.get_value("jogador", chave, get(chave)))


func apagar() -> void:
	forca = 1
	vel = 1
	treino_forca = 0.0
	treino_vel = 0.0
	dinheiro = 0
	derrotados = []
	boost_mult = 1.0
	boost_tempo = 0.0
	mult_infinito = 1.0
	historia = []
	salvar()


func _criar_controles() -> void:
	var teclas := {
		"cima": [KEY_W, KEY_UP], "baixo": [KEY_S, KEY_DOWN], "esq": [KEY_A, KEY_LEFT], "dir": [KEY_D, KEY_RIGHT],
		"soco": [KEY_J], "bloqueio": [KEY_E], "agarrar": [KEY_K], "pulo": [KEY_SPACE], "emote": [KEY_F], "cravar": [KEY_C],
		"usar": [KEY_G], "esquiva": [KEY_SHIFT], "travar": [KEY_TAB], "pausa": [KEY_ESCAPE, KEY_P],
	}
	var mouse := {"soco": MOUSE_BUTTON_LEFT, "agarrar": MOUSE_BUTTON_RIGHT}
	var botoes := {
		"soco": JOY_BUTTON_X, "agarrar": JOY_BUTTON_Y, "emote": JOY_BUTTON_DPAD_DOWN, "usar": JOY_BUTTON_DPAD_UP,
		"bloqueio": JOY_BUTTON_LEFT_SHOULDER, "pulo": JOY_BUTTON_A, "esquiva": JOY_BUTTON_B,
		"travar": JOY_BUTTON_RIGHT_STICK, "cravar": JOY_BUTTON_RIGHT_SHOULDER, "pausa": JOY_BUTTON_START,
	}
	var eixos := {
		"esq": [JOY_AXIS_LEFT_X, -1.0], "dir": [JOY_AXIS_LEFT_X, 1.0], "cima": [JOY_AXIS_LEFT_Y, -1.0],
		"baixo": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for acao in teclas:
		if not InputMap.has_action(acao):
			InputMap.add_action(acao, 0.25)
		for k in teclas[acao]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(acao, e)
		if mouse.has(acao):
			var m := InputEventMouseButton.new()
			m.button_index = mouse[acao]
			InputMap.action_add_event(acao, m)
		if botoes.has(acao):
			var b := InputEventJoypadButton.new()
			b.button_index = botoes[acao]
			InputMap.action_add_event(acao, b)
		if eixos.has(acao):
			var j := InputEventJoypadMotion.new()
			j.axis = eixos[acao][0]
			j.axis_value = eixos[acao][1]
			InputMap.action_add_event(acao, j)
