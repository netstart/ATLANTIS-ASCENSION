class_name OceanBackdrop
extends Node2D
## Cenário 2,5D das missões (plano mestre 8.3; .ai/05-pesquisa-redesign-ui-gameplay.md seção 3).
## `kind` escolhe a paleta e o padrão do capítulo: ocean (1, Atlântico), atlantis (2, cidade submersa),
## storm (3, chuva), volcanic (4, lava), city (5, torres emersas), ice (6, gelo), stratosphere (7, mar de
## nuvens), orbit (8, espaço), hadal (10, fossa) e core (9, circuito). Camadas, do fundo para a frente:
##   0 abismo 0,1x · ruínas ao longe 0,3x · chão em perspectiva 0,5–1,0x: um só desenho de tela cheia
##     (shaders/seabed_floor.gdshader), com neblina por profundidade, cáusticas e raios de luz
##   1 estruturas altas no chão (colunas, basalto, agulhas de gelo, torres) projetadas na mesma
##     perspectiva e inclinadas para fora do centro da câmera (parallax de altura); crescem no Ocean Shift
##   1b espuma e ondulação do Mar na partida (SeaSwell, 1.42): mais riscos e mais largos de Calmo a Fúria
##   2 partículas do capítulo (chuva, brasas, neve, vento, estrelas, faíscas)
##   3 primeiro plano 1,5x sobre o campo: algas e bolhas só nas bordas, opacidade ≤ 0,35
## Tudo é função da rolagem da Sim (só leitura) e da posição da nave (câmera), nada volta à partida.
## A fase é uma subida (.ai/09-plano-sensacao-de-progresso.md, Pilar B1): `progress` (0 a 1, lido de
## Sim.progress, só leitura) clareia o abismo e a neblina até ~25% rumo a `lit` (um toque de `foam` no
## matiz), aumenta raios de luz e cáusticas, faz a neblina recuar, rareia a neve marinha e engrossa as
## bolhas que sobem; sem água, as nuvens se abrem e as estrelas ficam mais nítidas. O valor mostrado anda
## no máximo LIFT_RATE por segundo (o salto do chefe final vira transição) e em 0 o desenho é o de antes.
## O brilho de todo o cenário fica abaixo da luminância da cor `lit` de cada paleta, em qualquer progresso:
## as balas inimigas mantêm contraste ≥ 4,5:1 (tests/flow_tests.gd confere 0, 0,5 e 1). Só retângulos por
## quadro, nenhum polígono; a subida só troca cores e uniforms.
## Ritmo da subida (1.40, Pilar B2 e B3 e item M; regras em AscentPace), só na partida (`watch(sim)`, leitura):
##   - rolagem visual própria (`_vscroll`): soma a rolagem da Sim vezes um multiplicador suave, 1,6x no trecho IV
##     (sprint, com bolhas em riscos e linhas de velocidade nas bordas, AscentOverlay) e 0,45x por 2 s depois de
##     cada chefe intermediário (deriva); com "reduzir movimento", 1,25x e sem linhas. Sem Sim, é a rolagem dada;
##   - marcos de trecho (SectionLandmarks) no chão, um por fronteira, chegando ao meio do campo na fronteira;
##   - rompimento na vitória da última missão do capítulo: a paleta vai em 1,5 s para a do capítulo seguinte
##     (AscentPace.blend, presa ao teto de brilho), com a linha d'água ou de nuvem descendo e o som grave.
## `kind` não muda no rompimento (o clima lê a paleta no começo); a mistura é só deste nó.

const TILE := 96.0
const FOREGROUND_FACTOR := 1.5
const CAM_EASE := 0.08
## Paletas por cenário. deep = abismo, mid = neblina, shoal = chão escuro, lit = chão claro (teto de
## brilho), foam = luz (cáusticas, raios, bolhas), accent = brilho próprio (ouro, lava, circuito).
## pattern: 0 areia, 1 ruínas, 3 basalto, 4 gelo, 5 circuito, 6 nuvens, 7 espaço.
## floor: onde cai o inimigo abatido (CombatFx.floor): water (padrão, espirra), solid (explode no chão) ou
## none (nuvens, espaço, circuito: não há queda, só explosão ou derretimento).
const PALETTES := {
	&"ocean": {"deep": Color(0.008, 0.027, 0.047), "mid": Color(0.04, 0.165, 0.227), "shoal": Color(0.05, 0.2, 0.27),
			"lit": Color(0.111, 0.272, 0.347), "foam": Color(0.7, 0.95, 1.0), "accent": Color(0.38, 0.29, 0.09),
			"pattern": 0, "rocks": 0.22, "base_emerge": 0.0, "ruins": &"columns", "kelp": true},
	&"atlantis": {"deep": Color(0.0, 0.03, 0.04), "mid": Color(0.03, 0.16, 0.18), "shoal": Color(0.06, 0.2, 0.2),
			"lit": Color(0.141, 0.278, 0.269), "foam": Color(0.75, 1.0, 0.9), "accent": Color(0.42, 0.32, 0.08),
			"pattern": 1, "tile": 16.0, "rocks": 0.12, "base_emerge": 0.35, "ruins": &"columns", "kelp": true},
	&"storm": {"deep": Color(0.02, 0.025, 0.04), "mid": Color(0.07, 0.09, 0.12), "shoal": Color(0.1, 0.13, 0.16),
			"lit": Color(0.221, 0.259, 0.296), "foam": Color(0.8, 0.85, 0.95), "accent": Color(0.3, 0.32, 0.36),
			"pattern": 0, "rocks": 0.45, "base_emerge": 0.0, "caustics": 0.4, "rays": 0.3, "ruins": &"columns",
			"kelp": true, "particles": &"rain"},
	&"volcanic": {"deep": Color(0.04, 0.01, 0.01), "mid": Color(0.14, 0.05, 0.04), "shoal": Color(0.17, 0.07, 0.05),
			"lit": Color(0.36, 0.2, 0.14), "foam": Color(1.0, 0.55, 0.2), "accent": Color(0.95, 0.38, 0.06),
			"pattern": 3, "rocks": 0.15, "base_emerge": 0.25, "caustics": 0.0, "rays": 0.0, "ruins": &"basalt",
			"particles": &"embers", "floor": &"solid"},
	&"city": {"deep": Color(0.02, 0.03, 0.07), "mid": Color(0.06, 0.08, 0.16), "shoal": Color(0.09, 0.12, 0.22),
			"lit": Color(0.194, 0.252, 0.387), "foam": Color(0.6, 0.8, 1.0), "accent": Color(0.3, 0.75, 1.0),
			"pattern": 1, "tile": 24.0, "rocks": 0.05, "base_emerge": 0.6, "caustics": 0.4, "rays": 0.5,
			"ruins": &"towers", "floor": &"solid"},
	&"ice": {"deep": Color(0.04, 0.07, 0.11), "mid": Color(0.1, 0.17, 0.24), "shoal": Color(0.15, 0.24, 0.32),
			"lit": Color(0.173, 0.263, 0.346), "foam": Color(0.95, 1.0, 1.0), "accent": Color(0.6, 0.9, 1.0),
			"pattern": 4, "base_emerge": 0.3, "caustics": 0.6, "ruins": &"spires", "particles": &"snow", "floor": &"solid"},
	&"stratosphere": {"deep": Color(0.05, 0.08, 0.18), "mid": Color(0.09, 0.14, 0.27), "shoal": Color(0.13, 0.2, 0.35),
			"lit": Color(0.191, 0.254, 0.382), "foam": Color(0.9, 0.95, 1.0), "accent": Color(1.0, 0.85, 0.6),
			"pattern": 6, "base_emerge": 0.0, "caustics": 0.0, "rays": 0.6, "trench": 0.0, "bubbles": false,
			"particles": &"wind", "floor": &"none"},
	&"orbit": {"deep": Color(0.01, 0.01, 0.04), "mid": Color(0.03, 0.03, 0.08), "shoal": Color(0.06, 0.05, 0.12),
			"lit": Color(0.25, 0.18, 0.4), "foam": Color(0.8, 0.8, 1.0), "accent": Color(0.35, 0.15, 0.45),
			"pattern": 7, "base_emerge": 0.0, "caustics": 0.0, "rays": 0.0, "trench": 0.0, "bubbles": false,
			"shadows": false, "particles": &"stars", "floor": &"none"},
	&"hadal": {"deep": Color(0.0, 0.03, 0.04), "mid": Color(0.01, 0.07, 0.08), "shoal": Color(0.02, 0.11, 0.11),
			"lit": Color(0.08, 0.26, 0.26), "foam": Color(0.45, 1.0, 0.85), "accent": Color(0.3, 1.0, 0.85),
			"pattern": 1, "tile": 16.0, "rocks": 0.3, "base_emerge": 0.15, "caustics": 0.25, "rays": 0.2,
			"dots": 1.0, "ruins": &"columns", "kelp": true, "particles": &"glow"},
	&"core": {"deep": Color(0.06, 0.0, 0.06), "mid": Color(0.12, 0.02, 0.1), "shoal": Color(0.19, 0.04, 0.14),
			"lit": Color(0.38, 0.12, 0.3), "foam": Color(1.0, 0.5, 0.6), "accent": Color(1.0, 0.35, 0.6),
			"pattern": 5, "base_emerge": 0.0, "caustics": 0.0, "rays": 0.0, "trench": 0.0, "bubbles": false,
			"particles": &"sparks", "floor": &"none"},
}
## Partículas de primeiro plano: cor, comprimento do risco, velocidade (x rolagem), inclinação, passo e
## `lift`, quanto o alfa muda no fim da fase (progress 1): a neve marinha luminosa da fossa e as brasas
## somem aos poucos, o vento rareia com as nuvens abertas e as estrelas ficam mais nítidas.
const PARTICLES := {
	&"rain": {"color": Color(0.75, 0.85, 1.0, 0.22), "length": 4, "speed": 3.0, "slant": 0.35, "step": 17.0},
	&"embers": {"color": Color(1.0, 0.6, 0.2, 0.45), "length": 1, "speed": -1.2, "slant": 0.1, "step": 29.0,
			"lift": -0.3},
	&"snow": {"color": Color(1.0, 1.0, 1.0, 0.4), "length": 1, "speed": 0.7, "slant": 0.25, "step": 21.0},
	&"wind": {"color": Color(1.0, 1.0, 1.0, 0.1), "length": 8, "speed": 4.0, "slant": 0.0, "step": 31.0, "lift": -0.4},
	&"stars": {"color": Color(1.0, 1.0, 1.0, 0.5), "length": 1, "speed": 0.25, "slant": 0.0, "step": 19.0, "lift": 0.3},
	&"glow": {"color": Color(0.45, 1.0, 0.85, 0.4), "length": 1, "speed": -0.5, "slant": 0.05, "step": 27.0,
			"lift": -0.5},
	&"sparks": {"color": Color(1.0, 0.6, 0.7, 0.35), "length": 2, "speed": 1.5, "slant": -0.2, "step": 23.0},
}
## Subida da fase (progress 1): quanto `deep` e `mid` andam rumo a `lit`, o toque de `foam` no matiz de `mid`,
## o ganho dos raios e das cáusticas, e a velocidade máxima do valor mostrado (fração por segundo).
const LIFT_DEEP := 0.25
const LIFT_MID := 0.22
const LIFT_FOAM := 0.03
const LIFT_RAYS := 1.0
const LIFT_CAUSTICS := 0.6
const LIFT_RATE := 0.4

var view_size := Vector2(305, 678)
## Campo de jogo na tela (Playfield.layout); sem ele, um campo centrado na vista.
var field := Rect2()
var scroll: float = 0.0
var emerge: float = 0.0
var tilt := Vector2.ZERO
var detail: int = 2
var kind: StringName = &"ocean"
## Corrente ou vento atual (unidades/s): as partículas derivam junto.
var drift := Vector2.ZERO
## Desenhar algas e bolhas por cima do campo (z_index 1); a partida liga, a história não.
var foreground_on_top: bool = false
## Partículas próprias do cenário (chuva, neve...). A partida desliga quando o clima já cai do céu
## (WeatherView): duas chuvas ao mesmo tempo nunca.
var particles_on: bool = true
## Quanto da fase já passou (0 a 1), lido da Sim antes de `apply` (só leitura; a história deixa em 0).
var progress: float = 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)

var _floor: ColorRect
var _material: ShaderMaterial
var _pillars: PillarLayer
var _front: ForegroundLayer
var _rain: ParticleLayer
## Espuma e ondulação do Mar (SeaSwell, 1.42): só na partida acompanhada.
var _swell: SeaSwell
var _drift_offset := Vector2.ZERO
var _cam_x: float = 0.0
## Progresso mostrado (anda até `progress` no máximo LIFT_RATE por segundo) e o último enviado ao shader.
var _lift: float = 0.0
var _lift_sent: float = 0.0
var _lift_started: bool = false
## Partida acompanhada (só leitura) e o ritmo da subida.
var _sim: Sim
var _landmarks: SectionLandmarks
var _overlay: AscentOverlay
var _vscroll: float = 0.0
var _last_scroll: float = 0.0
var _vs_started: bool = false
var _mult: float = 1.0
var _bounds: Array[float] = []
var _drift_left: float = 0.0
var _kills: int = 0
var _boss_final: bool = false
var _breach_target: StringName = &""
## Rompimento: −1 antes; 0 a 1 durante; 1 depois (a paleta nova fica).
var _breach_u: float = -1.0
var _breach_palette: Dictionary = {}


func _ready() -> void:
	var palette := palette_of(kind)
	_floor = ColorRect.new()
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/seabed_floor.gdshader") as Shader
	_floor.material = _material
	add_child(_floor)
	_pillars = PillarLayer.new()
	_pillars.setup(palette)
	add_child(_pillars)
	_landmarks = SectionLandmarks.new()
	_landmarks.visible = false
	_landmarks.detail = detail
	add_child(_landmarks)
	_swell = SeaSwell.new()
	add_child(_swell)
	_rain = ParticleLayer.new()
	add_child(_rain)
	_front = ForegroundLayer.new()
	_front.kelp = bool(palette.get("kelp", false))
	_front.z_index = 1 if foreground_on_top else 0
	add_child(_front)
	_overlay = AscentOverlay.new()
	_overlay.z_index = 1 if foreground_on_top else 0
	_overlay.visible = false
	_overlay.detail = detail
	add_child(_overlay)
	_set_palette(palette)
	if _sim != null:
		_start_watch()
	set_view(view_size)


## Cores, padrão e ganhos da paleta no shader, nas colunas e nas algas (no começo e durante o rompimento).
func _set_palette(palette: Dictionary) -> void:
	var m := _material
	m.set_shader_parameter("floor_dark", palette["shoal"])
	m.set_shader_parameter("floor_lit", palette["lit"])
	m.set_shader_parameter("foam", palette["foam"])
	m.set_shader_parameter("accent", palette["accent"])
	m.set_shader_parameter("pattern", int(palette["pattern"]))
	m.set_shader_parameter("tile", float(palette.get("tile", 16.0)))
	m.set_shader_parameter("rocks", float(palette.get("rocks", 0.2)))
	m.set_shader_parameter("dots", float(palette.get("dots", 0.0)))
	m.set_shader_parameter("trench", float(palette.get("trench", 1.0)))
	m.set_shader_parameter("persp", ParallaxRig.FLOOR_PERSP)
	# Teto de brilho com 4% de folga para a quantização de cor do shader.
	m.set_shader_parameter("luma_cap", luminance(palette["lit"]) * 0.96)
	_send_lift(palette)
	_pillars.setup(palette)
	_front.kelp = bool(palette.get("kelp", false))


static func palette_of(p_kind: StringName) -> Dictionary:
	return PALETTES.get(p_kind, PALETTES[&"ocean"])


## Acompanha a partida (só leitura): trechos, sprint, deriva e rompimento. Chamar antes ou depois de entrar na árvore.
func watch(sim: Sim) -> void:
	_sim = sim
	if _landmarks != null:
		_start_watch()


func _start_watch() -> void:
	var mission := _sim.mission
	var ascent := AscentPace.has_ascent(mission)
	_bounds = AscentPace.section_bounds(mission) if ascent else ([] as Array[float])
	_breach_target = AscentPace.breach_target(mission)
	_kills = _sim.bosses_killed
	_landmarks.setup(palette_of(kind), kind, _bounds, _sim.progress())
	_overlay.reduce_flashes = bool(Settings.get_value("reduce_flashes"))


## Paleta mostrada: a do cenário ou, no rompimento, a mistura com a do capítulo seguinte.
func _palette() -> Dictionary:
	if _breach_u < 0.0:
		return palette_of(kind)
	if _breach_u >= 1.0:
		if _breach_palette.is_empty():
			_breach_palette = AscentPace.blend(palette_of(kind), palette_of(_breach_target), 1.0)
		return _breach_palette
	var e := _breach_u * _breach_u * (3.0 - 2.0 * _breach_u)
	return AscentPace.blend(palette_of(kind), palette_of(_breach_target), e)


## Rompimento em andamento (0 a 1), −1 se não começou (testes e capturas).
func breach_progress() -> float:
	return _breach_u


## Multiplicador atual da rolagem visual (testes).
func scroll_mult() -> float:
	return _mult


## Hora do rompimento: na saída vitoriosa, quando a nave arranca para o topo (a explosão do chefe final já passou;
## sem chefe final, logo no começo da saída) ou, nos replays antigos sem saída, no fim.
func _breach_due() -> bool:
	return _sim.outro.active() and (_sim.boss == null or _sim.outro.rise >= 0) or _sim.cleared


## Ritmo da subida num quadro: deriva depois do chefe intermediário, sprint no trecho IV, rompimento na vitória.
func _pace(reduce_motion: bool) -> void:
	var dt := get_process_delta_time()
	if _sim.boss != null:
		_boss_final = _sim.boss.is_final
	if _sim.bosses_killed > _kills:
		if not _boss_final:
			_drift_left = AscentPace.DRIFT_S
		_kills = _sim.bosses_killed
	_drift_left = maxf(0.0, _drift_left - dt)
	var p := _sim.progress()
	var target := AscentPace.target_mult(p, _bounds, _drift_left, reduce_motion) if not _bounds.is_empty() else 1.0
	_mult = move_toward(_mult, target, AscentPace.EASE_RATE * dt * (3.0 if _drift_left > 0.0 else 1.0))
	if _breach_u < 0.0 and _breach_target != &"" and _breach_due():
		_breach_u = 0.0
		var surface := AscentPace.breach_style(kind) == &"surface"
		AudioManager.play("fx_breach_surface" if surface else "fx_breach_cloud", 1.0, 0.0, -3.0)
	elif _breach_u >= 0.0 and _breach_u < 1.0:
		_breach_u = minf(1.0, _breach_u + dt / AscentPace.BREACH_S)
	if _breach_u >= 0.0 and (_breach_u < 1.0 or _breach_palette.is_empty()):
		var palette := _palette()
		_set_palette(palette)
		_overlay.style = AscentPace.breach_style(kind)
		_overlay.breach_light = palette_of(_breach_target)["foam"]
		_overlay.breach_body = palette_of(kind)["mid"]
		_overlay.breach = _breach_u
	if _bounds.is_empty():
		return
	_landmarks.vscroll = _vscroll
	_landmarks.cam_x = _cam_x
	_landmarks.field = field
	_landmarks.view_size = view_size
	_landmarks.lift = _lift
	_landmarks.fog_color = tones(palette_of(kind), _lift)["mid"]
	_landmarks.visible = _breach_u < 0.0
	if _landmarks.visible:
		_landmarks.track(p, float(_sim.mission.get("length_s", 0.0)), _sim.scroll_speed * _mult)


## Cores e ganhos do cenário em `p` (0 a 1) da fase: `deep` e `mid` clareados rumo a `lit` e presos ao teto
## de brilho (luminância de `lit` com a folga do shader), `caustics` e `rays` já multiplicados. Em 0, a paleta.
static func tones(palette: Dictionary, p: float) -> Dictionary:
	var u := clampf(p, 0.0, 1.0)
	var cap := luminance(palette["lit"]) * 0.96
	var lit: Color = palette["lit"]
	var deep: Color = palette["deep"]
	var mid: Color = palette["mid"]
	if u > 0.0:
		deep = capped(deep.lerp(lit, LIFT_DEEP * u), cap)
		mid = capped(mid.lerp(lit, LIFT_MID * u).lerp(palette["foam"], LIFT_FOAM * u), cap)
	return {"deep": deep, "mid": mid, "caustics": float(palette.get("caustics", 1.0)) * (1.0 + LIFT_CAUSTICS * u),
			"rays": float(palette.get("rays", 1.0)) * (1.0 + LIFT_RAYS * u)}


## Luminância relativa WCAG 2 (a mesma de tests/flow_tests.gd).
static func luminance(c: Color) -> float:
	var lin := Vector3.ZERO
	for i: int in range(3):
		var v: float = [c.r, c.g, c.b][i]
		lin[i] = v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * lin.x + 0.7152 * lin.y + 0.0722 * lin.z


## A cor `c` escurecida até a luminância `cap` (mantém o matiz). Alfa preservado.
static func capped(c: Color, cap: float) -> Color:
	var l := luminance(c)
	if l <= cap or l <= 0.0:
		return c
	var k := pow(cap / l, 1.0 / 2.4)
	return Color(c.r * k, c.g * k, c.b * k, c.a)


func set_drift(value: Vector2) -> void:
	drift = value


## Clima sobre o chão (WeatherView): `grade` muda o matiz (quantidade no alfa), `dim` escurece
## (negativo clareia), cáusticas e raios multiplicados e o clarão do relâmpago em `flash_pos` (tela).
## Tudo passa pelo teto de brilho do shader: a leitura das balas não muda.
func set_weather(grade: Color, dim: float, caustics: float, rays: float, flash: float, flash_pos: Vector2) -> void:
	if _material == null:
		return
	_material.set_shader_parameter("weather_grade", grade)
	_material.set_shader_parameter("weather_dim", dim)
	_material.set_shader_parameter("weather_caustics", caustics)
	_material.set_shader_parameter("weather_rays", rays)
	_material.set_shader_parameter("weather_flash", flash)
	_material.set_shader_parameter("weather_flash_pos", flash_pos)


## Deslocamento atual da câmera que segue a nave (o clima anda junto, em parallax).
func cam() -> float:
	return _cam_x


## Teto de brilho do cenário (luminância WCAG): o clima desenhado por cima respeita o mesmo.
func luma_cap() -> float:
	return luminance(palette_of(kind)["lit"]) * 0.96


func set_view(size: Vector2) -> void:
	view_size = size
	if field.size == Vector2.ZERO or not Rect2(Vector2.ZERO, size).encloses(field):
		var fs := Playfield.FIELD
		field = Rect2(((size - fs) * 0.5).floor(), fs)
	if _floor != null:
		_floor.size = size
		_apply_field()


## Campo de jogo na tela (o chão anda a 1,0x na linha de baixo do campo, onde a nave voa).
func set_field(rect: Rect2) -> void:
	field = rect
	if _floor != null:
		_apply_field()


func _apply_field() -> void:
	_material.set_shader_parameter("view_size", view_size)
	_material.set_shader_parameter("field", Vector4(field.position.x, field.position.y, field.size.x, field.size.y))


## Um quadro do cenário. `p_tilt.x` (-1..1) é a posição da nave no campo: a câmera a acompanha.
func apply(p_scroll: float, p_emerge: float, p_tilt: Vector2 = Vector2.ZERO, reduce_motion: bool = false) -> void:
	scroll = p_scroll
	# Rolagem visual: sem partida acompanhada é a dada; com ela, soma os passos da Sim vezes o ritmo (sprint e
	# deriva). Volta para trás ou salto grande (troca de cena, replay) alinha de novo.
	var ds := p_scroll - _last_scroll
	_last_scroll = p_scroll
	if _sim == null or not _vs_started or ds < 0.0 or ds > 400.0:
		_vscroll = p_scroll if _sim == null or not _vs_started else _vscroll
		_vs_started = true
	else:
		_vscroll += ds * _mult
	if _sim != null:
		_pace(reduce_motion)
	var vs := _vscroll
	var palette := _palette()
	var base := float(palette["base_emerge"])
	emerge = clampf(base + p_emerge * (1.0 - base), 0.0, 1.0)
	if not reduce_motion:
		_drift_offset += drift * 0.02
	tilt = Vector2.ZERO if reduce_motion else p_tilt.limit_length(1.0)
	_cam_x = lerpf(_cam_x, tilt.x * ParallaxRig.CAM_SHIFT * Playfield.FIELD.x, CAM_EASE)
	# Subida: o primeiro quadro já mostra o progresso atual; depois anda devagar (sem saltos).
	if _lift_started:
		_lift = move_toward(_lift, progress, LIFT_RATE * get_process_delta_time())
	else:
		_lift = progress
		_lift_started = true
	if absf(_lift - _lift_sent) > 1.0 / 512.0 or (_lift != _lift_sent and (_lift == 0.0 or _lift == 1.0)):
		_send_lift(palette)
	# A precisão dos padrões do shader cai com números grandes: a rolagem volta a cada 32768 unidades.
	_material.set_shader_parameter("scroll", fposmod(vs, 32768.0))
	_material.set_shader_parameter("emerge", emerge)
	_material.set_shader_parameter("detail", float(detail))
	_material.set_shader_parameter("cam_x", _cam_x)
	_pillars.visible = palette.has("ruins")
	if _pillars.visible:
		_pillars.scroll = vs
		_pillars.emerge = emerge
		_pillars.cam_x = _cam_x
		_pillars.field = field
		_pillars.view_size = view_size
		_pillars.lift = _lift
		_pillars.queue_redraw()
	_front.visible = detail >= 1
	if _front.visible:
		_front.offset = vs * FOREGROUND_FACTOR
		_front.cam = -_cam_x * FOREGROUND_FACTOR
		_front.field = field
		_front.view_size = view_size
		_front.bubbles = detail >= 2 and bool(palette.get("bubbles", true))
		_front.reduce_motion = reduce_motion
		# Mais bolhas subindo perto da superfície; com movimento reduzido, nenhum movimento a mais.
		_front.bubble_extra = 0.0 if reduce_motion else _lift
		# Sprint: as bolhas passam em riscos (sem riscos com movimento reduzido).
		_front.streak = 0.0 if reduce_motion else _sprint()
		_front.queue_redraw()
	var kind_p := StringName(String(palette.get("particles", "")))
	_rain.visible = PARTICLES.has(kind_p) and detail >= 1 and particles_on
	if _rain.visible:
		var cfg: Dictionary = PARTICLES[kind_p]
		_rain.position = ParallaxRig.layer_offset(0.0, 1.0, 0.0, tilt, 1.2, reduce_motion)
		_rain.position.x += fposmod(_drift_offset.x, 24.0) - 12.0
		var tint: Color = cfg["color"]
		tint.a = clampf(tint.a * (1.0 + float(cfg.get("lift", 0.0)) * _lift), 0.0, 1.0)
		_rain.color = tint
		_rain.length = int(cfg["length"])
		_rain.step = float(cfg["step"])
		_rain.offset = vs * float(cfg["speed"])
		_rain.slant = float(cfg["slant"]) + drift.x * 0.01
		_rain.view_size = view_size
		_rain.queue_redraw()
	if _sim != null:
		_swell.field = field
		_swell.view_size = view_size
		_swell.apply(_sim.sea_state(), vs, palette, detail, reduce_motion, get_process_delta_time())
		_overlay.vscroll = vs
		_overlay.sprint = _sprint()
		_overlay.light = palette["foam"]
		_overlay.field = field
		_overlay.view_size = view_size
		_overlay.detail = detail
		_overlay.reduce_motion = reduce_motion
		_overlay.refresh()


## Força do sprint (0 a 1) pelo multiplicador atual.
func _sprint() -> float:
	return clampf((_mult - 1.0) / (AscentPace.SPRINT - 1.0), 0.0, 1.0)


## Manda ao shader (e às colunas) as cores e ganhos do progresso mostrado.
func _send_lift(palette: Dictionary) -> void:
	_lift_sent = _lift
	var t := tones(palette, _lift)
	_material.set_shader_parameter("abyss", t["deep"])
	_material.set_shader_parameter("fog", t["mid"])
	_material.set_shader_parameter("caustics", t["caustics"])
	_material.set_shader_parameter("rays", t["rays"])
	_material.set_shader_parameter("lift", _lift)
	_pillars.fog_color = t["mid"]


## Estruturas altas no chão em perspectiva: cada uma é a base projetada no chão (mesma conta do
## shader) e um topo que se afasta do centro da câmera conforme a altura, desenhados como fatias
## empilhadas (lado sombreado de baixo para cima), tampa clara e sombra no chão. Sorteadas por hash
## do bloco de TILE unidades: o mesmo bloco é sempre igual, em qualquer aparelho.
class PillarLayer:
	extends Node2D

	## Inclinação por unidade de altura (fração da distância ao centro da câmera).
	const LEAN := 0.0012
	const SHADOW := Color(0.0, 0.01, 0.03, 0.35)
	## Estilos: pegada (largura, profundidade), altura mínima e variação, chance de uma segunda peça,
	## largura do topo (afunilar), capitel e base largos (colunas) e peças por grupo (órgão de basalto).
	const STYLES := {
		&"columns": {"size": Vector2(12, 10), "height": 26.0, "vary": 30.0, "pair": 0.45, "taper": 1.0,
				"capital": true, "cluster": 1},
		&"basalt": {"size": Vector2(11, 10), "height": 10.0, "vary": 22.0, "pair": 0.5, "taper": 1.0,
				"capital": false, "cluster": 3},
		&"spires": {"size": Vector2(14, 12), "height": 24.0, "vary": 34.0, "pair": 0.35, "taper": 0.25,
				"capital": false, "cluster": 2},
		&"towers": {"size": Vector2(26, 22), "height": 30.0, "vary": 40.0, "pair": 0.3, "taper": 1.0,
				"capital": false, "cluster": 1},
	}

	var scroll: float = 0.0
	var emerge: float = 0.0
	## Progresso mostrado da fase: a neblina sobre as colunas recua junto com a do chão.
	var lift: float = 0.0
	## Cor da neblina (a `mid` da paleta, clareada pela subida).
	var fog_color := Color()
	var cam_x: float = 0.0
	var field := Rect2(17, 114, 270, 450)
	var view_size := Vector2(305, 678)
	var _style: Dictionary = STYLES[&"columns"]
	var _side := Color()
	var _side_dark := Color()
	var _cap := Color()
	var _trim := Color()
	var _windows: bool = false

	func setup(palette: Dictionary) -> void:
		_style = STYLES.get(StringName(String(palette.get("ruins", "columns"))), STYLES[&"columns"])
		var cap := OceanBackdrop.luminance(palette["lit"]) * 0.96
		var lit: Color = palette["lit"]
		var shoal: Color = palette["shoal"]
		_side = OceanBackdrop.capped(shoal.lerp(lit, 0.55), cap)
		_side_dark = OceanBackdrop.capped(shoal.lerp(palette["deep"], 0.35), cap)
		_cap = OceanBackdrop.capped(lit.lightened(0.15), cap)
		_trim = OceanBackdrop.capped(palette["accent"], cap)
		fog_color = palette["mid"]
		_windows = StringName(String(palette.get("ruins", ""))) == &"towers"

	func _draw() -> void:
		var y_ref := field.end.y
		var cx := field.get_center().x
		var center := field.get_center()
		var persp := ParallaxRig.FLOOR_PERSP
		var z_top := ParallaxRig.floor_depth(-40.0, y_ref)
		var far := (z_top - 1.0) / persp
		var near := (ParallaxRig.floor_depth(view_size.y + 60.0, y_ref) - 1.0) / persp
		var first := floori((scroll + near) / OceanBackdrop.TILE) - 1
		var last := floori((scroll + far) / OceanBackdrop.TILE) + 1
		var rise := 0.4 + 0.6 * emerge
		var size: Vector2 = _style["size"]
		var spread := view_size.x * z_top + 60.0
		var items: Array[Vector4] = []
		# Do mais longe para o mais perto: o de perto cobre o de longe.
		for tile: int in range(last, first - 1, -1):
			var h := absi(hash(tile * 7919 + 13))
			var count := 1 + (1 if float(h % 100) / 100.0 < float(_style["pair"]) else 0)
			for k: int in range(count):
				var hk := absi(hash(h + k * 104729))
				var wx := cx + (float(hk % 1000) / 1000.0 - 0.5) * spread
				var ahead := tile * OceanBackdrop.TILE + float((hk >> 10) % int(OceanBackdrop.TILE)) - scroll
				for c: int in range(int(_style["cluster"])):
					# Grupo: peças vizinhas, mais baixas para os lados (órgão de basalto, agulhas de gelo).
					var hc := absi(hash(hk + c * 7907))
					var off := Vector2.ZERO if c == 0 else Vector2(float(hc % 15) - 7.0, float((hc >> 5) % 11) - 5.0) * 1.4
					var height := (float(_style["height"]) + float((hc >> 17) % int(_style["vary"]))) * rise
					height *= 1.0 if c == 0 else 0.6
					items.append(Vector4(wx + off.x, ahead - off.y, height, float(hk % 7)))
		for it: Vector4 in items:
			_shadow(it, cx, y_ref, center, size)
		for it: Vector4 in items:
			_pillar(it, cx, y_ref, center, size)

	func _shadow(it: Vector4, cx: float, y_ref: float, _center: Vector2, size: Vector2) -> void:
		var p := ParallaxRig.floor_to_screen(it.x, it.y, cx, y_ref, cam_x)
		if p.z <= 0.0:
			return
		var s := p.z
		var reach := it.z * 0.35 * s
		var foot := size * s
		draw_rect(Rect2(Vector2(p.x, p.y) - foot * 0.5 + Vector2(2.0, 1.0) * s,
				foot + Vector2(reach, reach * 0.4)), SHADOW)

	func _pillar(it: Vector4, cx: float, y_ref: float, center: Vector2, size: Vector2) -> void:
		var p := ParallaxRig.floor_to_screen(it.x, it.y, cx, y_ref, cam_x)
		if p.z <= 0.0:
			return
		var s := p.z
		var base := Vector2(p.x, p.y)
		if base.y < -80.0 or base.y > view_size.y + 120.0:
			return
		var lean := LEAN * it.z
		var top := base + (base - center) * lean - Vector2(0.0, it.z * 0.75 * s)
		var fog := clampf((1.0 / s - 1.0) * 1.7, 0.0, 1.0) * (0.82 - 0.35 * emerge) * (1.0 - 0.3 * lift)
		var foot := (size * s).round()
		var taper := float(_style["taper"])
		var capital := bool(_style["capital"])
		if capital:
			# Base (plinto) mais larga.
			var plinth := (foot + Vector2(4.0, 2.0) * s).round()
			draw_rect(Rect2((base - plinth * 0.5 + Vector2(0.0, 1.0)).round(), plinth), _side_dark.lerp(fog_color, fog))
		var slices := clampi(int(base.distance_to(top) / 2.0) + 2, 2, 16)
		for i: int in range(slices):
			var u := float(i) / float(slices - 1)
			var at := base.lerp(top, u)
			var col := _side_dark.lerp(_side, u).lerp(fog_color, fog)
			var fu := (foot * lerpf(1.0, taper, u)).round().max(Vector2(1.0, 1.0))
			var r := Rect2((at - fu * 0.5).round(), fu)
			draw_rect(r, col)
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.66, 0.0), Vector2(ceilf(r.size.x * 0.34), r.size.y)),
					col.darkened(0.3))
			if _windows and i % 3 == 1 and int(it.w + i) % 2 == 0:
				draw_rect(Rect2(r.position + Vector2(2.0, r.size.y * 0.4), Vector2(maxf(1.0, foot.x * 0.25), 1.0)),
						_trim.lerp(fog_color, fog))
		var top_foot := (foot * taper).round().max(Vector2(1.0, 1.0))
		if capital:
			top_foot = (foot + Vector2(5.0, 3.0) * s).round()
		var cap_rect := Rect2((top - top_foot * 0.5).round(), top_foot)
		draw_rect(cap_rect, _cap.lerp(fog_color, fog))
		draw_rect(Rect2(cap_rect.position, Vector2(cap_rect.size.x, 1.0)), _trim.lerp(fog_color, fog))
		draw_rect(Rect2(cap_rect.position + Vector2(0.0, cap_rect.size.y - 1.0), Vector2(cap_rect.size.x, 1.0)),
				_side_dark.lerp(fog_color, fog))


## Primeiro plano a 1,5x, por cima do campo: fitas de alga ondulando e bolhas subindo, só nas bordas do
## campo e nas laterais da tela (nunca no miolo, onde as balas precisam de leitura). Opacidade ≤ 0,35.
class ForegroundLayer:
	extends Node2D

	const KELP := Color(0.01, 0.07, 0.06, 0.34)
	const KELP_LIGHT := Color(0.2, 0.5, 0.4, 0.22)
	const BUBBLE := Color(0.75, 0.95, 1.0, 0.3)
	## Faixa do campo (de cada borda para dentro) onde o primeiro plano pode entrar.
	const EDGE := 14.0

	var offset: float = 0.0
	var cam: float = 0.0
	var field := Rect2(17, 114, 270, 450)
	var view_size := Vector2(305, 678)
	var kelp: bool = true
	var bubbles: bool = true
	## Bolhas a mais na subida (0 a 1): até o dobro no fim da fase, sorteadas entre as linhas vazias.
	var bubble_extra: float = 0.0
	## Sprint do trecho IV (0 a 1): cada bolha deixa um risco para cima (ela passa rápido por nós).
	var streak: float = 0.0
	var reduce_motion: bool = false
	var _time: float = 0.0

	func _process(delta: float) -> void:
		_time += delta * (0.4 if reduce_motion else 1.0)

	func _draw() -> void:
		var anchors: Array[float] = []
		var left := field.position.x + cam
		var right := field.end.x + cam
		anchors.append_array([left - 7.0, left + 6.0, right - 6.0, right + 7.0])
		# Laterais largas (paisagem): mais algas espaçadas.
		var margin := field.position.x
		var n := mini(5, int(margin / 26.0))
		for i: int in range(n):
			anchors.append(left - 22.0 - i * 26.0)
			anchors.append(right + 22.0 + i * 26.0)
		if kelp:
			for i: int in range(anchors.size()):
				_strand(anchors[i], i)
		if bubbles:
			_bubbles(anchors)

	func _strand(x0: float, idx: int) -> void:
		var period := view_size.y + 260.0
		var length := 150.0 + float(absi(hash(idx * 31)) % 110)
		var phase := float(absi(hash(idx * 17)) % 628) / 100.0
		var y0 := fposmod(offset + idx * 211.0, period) - length - 40.0
		var seg := 4.0
		var count := int(length / seg)
		for k: int in range(count):
			var y := y0 + k * seg
			if y < -seg or y > view_size.y:
				continue
			var u := float(k) / float(count)
			var sway := sin(y * 0.045 + _time * 1.3 + phase) * (2.0 + 5.0 * u)
			var w := roundf(lerpf(6.0, 2.0, u))
			var x := roundf(x0 + sway - w * 0.5)
			draw_rect(Rect2(x, y, w, seg), KELP)
			if k % 5 == 2:
				var side := -1.0 if (k / 5) % 2 == 0 else 1.0
				draw_rect(Rect2(x + (w if side > 0.0 else -4.0), y + 1.0, 4.0, 2.0), KELP)
				draw_rect(Rect2(x + 1.0, y, 1.0, seg), KELP_LIGHT)

	func _bubbles(anchors: Array[float]) -> void:
		var step := 37.0
		var first := floori(-offset / step) - 1
		var last := first + ceili(view_size.y / step) + 2
		for i: int in range(first, last + 1):
			var h := absi(hash(i * 7907 + 3))
			if h % 3 != 0 and (h % 3 != 1 or float((h >> 12) % 100) >= bubble_extra * 100.0):
				continue
			var x := anchors[h % anchors.size()] + float((h >> 4) % 13) - 6.0
			x += sin(_time * 2.0 + i) * 2.0
			var y := i * step + offset - fposmod(_time * 14.0 + float(h % 50), 60.0)
			var big := (h >> 8) % 3 == 0
			var r := 3.0 if big else 2.0
			var p := Vector2(roundf(x), roundf(y))
			draw_rect(Rect2(p + Vector2(-r + 1.0, -r), Vector2(r * 2.0 - 2.0, 1.0)), BUBBLE)
			draw_rect(Rect2(p + Vector2(-r + 1.0, r - 1.0), Vector2(r * 2.0 - 2.0, 1.0)), BUBBLE)
			draw_rect(Rect2(p + Vector2(-r, -r + 1.0), Vector2(1.0, r * 2.0 - 2.0)), BUBBLE)
			draw_rect(Rect2(p + Vector2(r - 1.0, -r + 1.0), Vector2(1.0, r * 2.0 - 2.0)), BUBBLE)
			draw_rect(Rect2(p + Vector2(-r + 1.0, -r + 1.0), Vector2(1.0, 1.0)), Color(1, 1, 1, 0.35))
			if streak > 0.05:
				var tail := roundf(streak * (10.0 if big else 6.0))
				draw_rect(Rect2(p + Vector2(-0.5, -r - tail), Vector2(1.0, tail)), Color(BUBBLE, 0.18 * streak))


## Partículas de primeiro plano (chuva, brasas, neve, vento, estrelas, faíscas): riscos de 1 px em
## colunas sorteadas por hash da linha, como as outras camadas (iguais em qualquer aparelho).
class ParticleLayer:
	extends Node2D

	var color := Color(0.75, 0.85, 1.0, 0.22)
	var length: int = 4
	var step: float = 17.0
	var offset: float = 0.0
	var slant: float = 0.35
	var view_size := Vector2(305, 678)

	func _draw() -> void:
		var first := floori(-offset / step) - 1
		var last := first + ceili(view_size.y / step) + 2
		for i: int in range(first, last):
			var h := absi(hash(i * 7907))
			for k: int in range(3):
				var x := float((h >> (k * 6)) % maxi(1, int(view_size.x) + 40)) - 20.0
				var y := i * step + offset + float((h >> (k * 4 + 3)) % int(step))
				for s: int in range(length):
					draw_rect(Rect2(x + slant * s * 3.0, y + s * 3.0, 1.0, 3.0 if length > 1 else 1.0), color)
