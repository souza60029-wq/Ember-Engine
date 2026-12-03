extends Control

# Tela de título: espera START (ou A) no controle, ou um toque na tela.
# Texto: "TOQUE NA TELA" com toque; "APERTE START" quando o modo ativo é controle.
# Esta tela mostra também o AVISO de projeto de fã (textos aviso_titulo e aviso_s1..s4 em Textos.gd).
# Logo em ui/logo.png; fundo em ui/fundo_titulo.png (opcional); música em musica/titulo.
# Autoloads são acessados por get_node (não pelo nome), para o script compilar sem eles.

const FUNDO := "res://ui/fundo_titulo.png"
const LOGO := "res://ui/logo.png"
const VIEW_W := 960.0
const VIEW_H := 540.0
const PISCAR_VELOCIDADE := 3.0
const Y_TEXTO := 462.0

var _fundo: Texture2D = null
var _logo: Texture2D = null
var _tempo := 0.0
var _saindo := false


func _audio() -> Variant:
	return get_node("/root/Audio")


func _config() -> Variant:
	return get_node("/root/Config")


func _textos() -> Variant:
	return get_node("/root/Textos")


func _navegacao() -> Variant:
	return get_node("/root/Navegacao")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FUNDO):
		_fundo = load(FUNDO) as Texture2D
	if ResourceLoader.exists(LOGO):
		_logo = load(LOGO) as Texture2D
	_audio().tocar_musica("titulo", true)


func _process(delta: float) -> void:
	_tempo += delta
	queue_redraw()


func _texto_entrada() -> String:
	var controle: bool = str(_config().modo_efetivo()) == "controle"
	return str(_textos().t("tela_start" if controle else "tela_toque"))


func _draw() -> void:
	if _fundo != null:
		draw_texture_rect(_fundo, Rect2(0.0, 0.0, VIEW_W, VIEW_H), false)
	else:
		draw_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H), Color.BLACK)
	_desenhar_aviso()
	var fonte: Font = ThemeDB.fallback_font
	var brilho := 0.5 + 0.5 * sin(_tempo * PISCAR_VELOCIDADE)
	draw_string(fonte, Vector2(0.0, Y_TEXTO), _texto_entrada(), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(1.0, 1.0, 1.0, 0.4 + 0.6 * brilho))


# Aviso legal: painel com cabeçalho e quatro seções (título laranja + texto). O corpo cabe sempre no painel:
# a fonte diminui sozinha se o texto (ou outro idioma) for maior.
func _desenhar_aviso() -> void:
	var fonte: Font = ThemeDB.fallback_font
	var painel := Rect2(110.0, 30.0, VIEW_W - 220.0, 400.0)
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color(0.03, 0.02, 0.02, 0.82)
	caixa.border_color = Color(1.0, 0.45, 0.1, 0.9)
	caixa.set_border_width_all(2)
	caixa.set_corner_radius_all(14)
	caixa.shadow_color = Color(1.0, 0.35, 0.05, 0.25)
	caixa.shadow_size = 14
	draw_style_box(caixa, painel)
	var x: float = painel.position.x + 32.0
	var larg: float = painel.size.x - 64.0
	draw_string(fonte, Vector2(painel.position.x, painel.position.y + 42.0), str(_textos().t("aviso_titulo")), HORIZONTAL_ALIGNMENT_CENTER, painel.size.x, 26, Color(1.0, 0.8, 0.35))
	draw_rect(Rect2(painel.position.x + painel.size.x * 0.5 - 40.0, painel.position.y + 54.0, 80.0, 3.0), Color(1.0, 0.45, 0.1))
	var topo: float = painel.position.y + 78.0
	var altura: float = painel.size.y - 78.0 - 18.0
	var tam: int = 15
	var usado: float = 0.0
	while tam >= 10:
		usado = 0.0
		for i in range(1, 5):
			usado += float(tam + 4) + 4.0
			usado += fonte.get_multiline_string_size(str(_textos().t("aviso_s%d_c" % i)), HORIZONTAL_ALIGNMENT_LEFT, larg, tam).y + 12.0
		if usado <= altura:
			break
		tam -= 1
	var y: float = topo
	for i in range(1, 5):
		draw_string(fonte, Vector2(x, y + float(tam)), str(_textos().t("aviso_s%d_t" % i)), HORIZONTAL_ALIGNMENT_LEFT, larg, tam, Color(1.0, 0.55, 0.15))
		y += float(tam + 4) + 4.0
		var corpo: String = str(_textos().t("aviso_s%d_c" % i))
		draw_multiline_string(fonte, Vector2(x, y + float(tam)), corpo, HORIZONTAL_ALIGNMENT_LEFT, larg, tam, -1, Color(0.92, 0.92, 0.92))
		y += fonte.get_multiline_string_size(corpo, HORIZONTAL_ALIGNMENT_LEFT, larg, tam).y + 12.0


func _unhandled_input(ev: InputEvent) -> void:
	var st := ev as InputEventScreenTouch
	var bt := ev as InputEventJoypadButton
	var entrou := false
	if st != null and st.pressed:
		entrou = true
	if bt != null and bt.pressed and (bt.button_index == JOY_BUTTON_START or bt.button_index == JOY_BUTTON_A):
		entrou = true
	if entrou:
		get_viewport().set_input_as_handled()
		_entrar()


func _entrar() -> void:
	if _saindo:
		return
	_saindo = true
	_audio().tocar_interface_ou("start", "menu_confirma")
	_navegacao().ir_para_menu()
