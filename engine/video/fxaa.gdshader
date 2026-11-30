shader_type canvas_item;

// Anti-serrilhado FXAA (versão leve, uma passada) aplicado em cima da tela inteira.

uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 nw = texture(tela, uv + vec2(-1.0, -1.0) * px).rgb;
	vec3 ne = texture(tela, uv + vec2(1.0, -1.0) * px).rgb;
	vec3 sw = texture(tela, uv + vec2(-1.0, 1.0) * px).rgb;
	vec3 se = texture(tela, uv + vec2(1.0, 1.0) * px).rgb;
	vec3 m = texture(tela, uv).rgb;
	float l_nw = luma(nw);
	float l_ne = luma(ne);
	float l_sw = luma(sw);
	float l_se = luma(se);
	float l_m = luma(m);
	float l_min = min(l_m, min(min(l_nw, l_ne), min(l_sw, l_se)));
	float l_max = max(l_m, max(max(l_nw, l_ne), max(l_sw, l_se)));
	vec2 dir;
	dir.x = -((l_nw + l_ne) - (l_sw + l_se));
	dir.y = ((l_nw + l_sw) - (l_ne + l_se));
	float reduz = max((l_nw + l_ne + l_sw + l_se) * 0.03125, 0.0078125);
	float inv = 1.0 / (min(abs(dir.x), abs(dir.y)) + reduz);
	dir = clamp(dir * inv, vec2(-8.0), vec2(8.0)) * px;
	vec3 a = 0.5 * (texture(tela, uv + dir * (1.0 / 3.0 - 0.5)).rgb + texture(tela, uv + dir * (2.0 / 3.0 - 0.5)).rgb);
	vec3 b = a * 0.5 + 0.25 * (texture(tela, uv + dir * -0.5).rgb + texture(tela, uv + dir * 0.5).rgb);
	float l_b = luma(b);
	COLOR = vec4((l_b < l_min || l_b > l_max) ? a : b, 1.0);
}
