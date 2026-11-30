shader_type canvas_item;

// Filtro de resolução para pixel art ("sharp bilinear"): mantém cada pixel do sprite com borda firme e
// suaviza só a divisa entre pixels. Não borra e não serrilha em zoom fracionado (câmera dinâmica).
// Precisa que o nó use texture_filter = linear (o Video.gd configura).

varying vec4 cor_vertice;

void vertex() {
	cor_vertice = COLOR;
}

void fragment() {
	vec2 tam = vec2(textureSize(TEXTURE, 0));
	vec2 texel = UV * tam;
	// pixels de tela por pixel do sprite (nunca menos de 1)
	vec2 escala = max(1.0 / max(fwidth(texel), vec2(0.0001)), vec2(1.0));
	vec2 base = floor(texel);
	vec2 d = fract(texel) - 0.5;
	vec2 faixa = 0.5 - 0.5 / escala;
	vec2 f = (d - clamp(d, -faixa, faixa)) * escala + 0.5;
	COLOR = cor_vertice * texture(TEXTURE, (base + f) / tam);
}
