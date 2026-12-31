class_name Narrador
## Lê as legendas da história com a voz em português do próprio aparelho, quando existe uma.

static var _voz := ""
static var _procurou := 0


static func _tem() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


static func voz() -> String:
	if _voz == "" and _tem() and _procurou < 20: # no navegador a lista de vozes demora a chegar
		_procurou += 1
		var pt := DisplayServer.tts_get_voices_for_language("pt")
		for v in DisplayServer.tts_get_voices():
			if v.id in pt and String(v.language).replace("-", "_").to_lower().begins_with("pt_br"):
				_voz = v.id
				return _voz
		if not pt.is_empty():
			_voz = pt[0]
	return _voz


static func falar(texto: String) -> bool:
	if not Dados.narracao or voz() == "":
		return false
	DisplayServer.tts_speak(texto, _voz, 90, 1.0, 1.15, 0, true)
	return true


static func falando() -> bool:
	return _voz != "" and DisplayServer.tts_is_speaking()


static func calar() -> void:
	if _voz != "":
		DisplayServer.tts_stop()
