class_name Musica
extends Node
## Trilha de fundo. Basta colocar os arquivos em res://musicas/ com o nome da faixa (.ogg, .mp3 ou .wav);
## o que ainda não existe usa a faixa reserva ou fica em silêncio. Lista em musicas/LEIA-ME.md.

const PASTA := "res://musicas/"
const VOLUME := -9.0
const BAIXO := -17.0        # enquanto o narrador fala
const RESERVA := {
	"luta": "cidade", "chefe": "luta", "invasao": "cidade", "abertura": "historia", "primeiro": "historia", "dez": "historia",
	"vinte": "historia", "dono": "historia", "final": "historia", "captura": "final",
}

var faixa := ""             # caminho do que está tocando ("" = silêncio)
var _pedida := ""
var _toca: AudioStreamPlayer


func pedir(nome: String) -> void:
	if nome == _pedida:
		return
	_pedida = nome
	var arquivo := achar(nome)
	if arquivo == faixa:
		return
	faixa = arquivo
	if _toca:
		var velha := _toca
		_toca = null
		var t := create_tween()
		t.tween_property(velha, "volume_db", -50.0, 0.8)
		t.tween_callback(velha.queue_free)
	if arquivo == "":
		return
	_toca = AudioStreamPlayer.new()
	_toca.stream = load(arquivo)
	_toca.volume_db = -40.0
	_toca.finished.connect(_toca.play) # recomeça quando acaba
	add_child(_toca)
	_toca.play()


static func achar(nome: String) -> String:
	while nome != "":
		for tipo in [".ogg", ".mp3", ".wav"]:
			if ResourceLoader.exists(PASTA + nome + tipo):
				return PASTA + nome + tipo
		nome = RESERVA.get(nome, "")
	return ""


func _process(delta: float) -> void:
	if _toca:
		_toca.volume_db = move_toward(_toca.volume_db, BAIXO if Narrador.falando() else VOLUME, delta * 40.0)
