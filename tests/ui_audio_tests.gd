extends RefCounted
## Testes dos sons de emoção dos menus (1.46, tools/mix_ui_audio.py): comprar, melhorar, nível máximo, escolher e
## desbloquear nave, recusa, hover, moedas voando e revelação. Cada id existe em assets/audio/sfx, carrega como
## AudioStream e dura o esperado (curtos para não embolar na rajada de toques; os épicos até ~2,2 s).
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const SFX_DIR := "res://assets/audio/sfx/"
## id -> [duração mínima, máxima] em segundos.
const SOUNDS := {
	"ui_buy": [0.6, 1.1], "ui_buy_big": [1.2, 1.9], "ui_upgrade": [0.9, 1.45], "ui_upgrade_max": [1.4, 2.1],
	"ui_select_ship": [0.55, 1.0], "ui_unlock": [1.7, 2.5], "ui_deny": [0.12, 0.35], "ui_hover": [0.025, 0.06],
	"ui_coin_fly_1": [0.08, 0.26], "ui_coin_fly_2": [0.08, 0.26], "ui_coin_fly_3": [0.08, 0.26],
	"ui_reveal": [0.45, 0.9],
}


func run_unit(check: Callable) -> void:
	for id: String in SOUNDS:
		var range_s: Array = SOUNDS[id]
		var stream := load(SFX_DIR + id + ".ogg") as AudioStream
		check.call(stream != null, "Áudio de menu: %s existe e carrega" % id)
		if stream == null:
			continue
		var length := stream.get_length()
		check.call(length >= float(range_s[0]) and length <= float(range_s[1]),
				"Áudio de menu: %s dura %.2f s (esperado %.2f a %.2f)" % [id, length, range_s[0], range_s[1]])
