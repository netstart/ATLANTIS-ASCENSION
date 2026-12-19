shader_type canvas_item;
// Pintura da fase em holograma (1.41, plano .ai/09 Pilar D2; scripts/view/power_fx.gd). Desenha um quadro da tira
// <nave>_evo.png (tools/gen_livery.py) e mostra SÓ o que ele tem a mais que o casco do hangar: as peças que os níveis
// de arma ganhos na fase acenderiam. Nenhuma arte nova: a diferença de alfa entre dois quadros da mesma tira.
// O modulate leva os dados do desenho (um material por camada, os desenhos continuam no mesmo lote):
//  - r: quadro do alvo / 16 (o nível do hangar mais os ganhos na fase, menos 2);
//  - g: (quadro do casco do hangar + 1) / 16; 0 = o casco é a base (nível 1), em `base_tex`;
//  - b: calma ("reduzir flashes"): sem tremular nem varrer;
//  - a: opacidade.
// Ciano de holograma: a luminância do metal, linhas de varredura presas na peça e a borda acesa.

uniform sampler2D base_tex : filter_linear_mipmap;
// Quadros na tira (largura / altura).
uniform float frames = 9.0;
uniform vec3 holo_color = vec3(0.35, 0.95, 1.0);

varying float target_frame;
varying float hull_frame;
varying float calm;
varying float opacity;

void vertex() {
	target_frame = floor(COLOR.r * 16.0 + 0.5);
	hull_frame = floor(COLOR.g * 16.0 + 0.5) - 1.0;
	calm = COLOR.b;
	opacity = COLOR.a;
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float local_u = UV.x * frames - target_frame;
	float hull_a;
	if (hull_frame < 0.0) {
		hull_a = texture(base_tex, vec2(local_u, UV.y)).a;
	} else {
		hull_a = texture(TEXTURE, vec2((hull_frame + local_u) / frames, UV.y)).a;
	}
	float mask = clamp(t.a - hull_a * 1.15, 0.0, 1.0);
	// Borda: onde a peça encontra o vazio (alfa dos vizinhos) acende mais.
	vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
	float inner = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float rim = clamp(1.0 - inner, 0.0, 1.0);
	float lum = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	float moving = 1.0 - calm;
	// Linhas de varredura na altura da peça (sobem devagar) e um tremular leve.
	float scan = 0.72 + 0.28 * sin((UV.y * 90.0 - TIME * 6.0 * moving) * 3.14159);
	float flicker = 1.0 - 0.12 * moving * step(0.93, fract(sin(floor(TIME * 24.0) * 12.9898) * 43758.5453));
	vec3 col = holo_color * (0.55 + lum * 0.9) * scan + vec3(0.6, 1.0, 1.0) * rim * 0.6;
	COLOR = vec4(col, mask * opacity * flicker * (0.75 + 0.25 * rim));
}
