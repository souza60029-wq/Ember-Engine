extends CanvasLayer

# Troca de cena com fade preto. Também mostra o botão MENU durante a luta.

const CENA_MENU := "res://engine/menu/Menu.tscn"
const CENA_LUTA := "res://engine/luta/Luta.tscn"
const CENA_SELECAO := "res://engine/selecao/Selecao.tscn"
const CENA_EXPORTAR := "res://engine/exportar/TelaExportar.tscn"
const Fonte = preload("res://engine/nucleo/Fonte.gd")
const Recebidos = preload("res://engine/formato/Recebidos.gd")
const ConfirmarImportar = preload("res://engine/importar/ConfirmarImportar.gd")
const FADE_INICIAL := 1.2
const FADE_SAIDA := 0.35
const FADE_ENTRADA := 0.35


class BotaoVoltar extends Control:
	signal pressionado
	var _ultimo: int = -1000

	func _ready() -> void:
		# Mesmo tamanho do RESET (Luta.gd) e na mesma linha, no centro inferior da tela.
		position = Vector2(356, 500)
		size = Vector2(120, 34)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.05, 0.03, 0.92))
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.42, 0.17), false, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(0, 23), Textos.t("menu_luta"),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color.WHITE)

	func _gui_input(event: InputEvent) -> void:
		var disparou := false
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			disparou = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		elif event is InputEventScreenTouch:
			disparou = (event as InputEventScreenTouch).pressed
		if disparou:
			accept_event()
			# O toque e o mouse emulado pelo toque chegam juntos: sem isto o menu do treino abria e fechava no mesmo toque.
			var agora: int = Time.get_ticks_msec()
			if agora - _ultimo < 250:
				return
			_ultimo = agora
			pressionado.emit()


# Modo escolhido no menu e personagens escolhidos na seleção (ids do Catalogo).
var selecao: Dictionary = {"p1": "", "p2": ""}
var modo_luta: String = "treino"   # modo escolhido no menu: define o cenário da luta

var _cobertura: ColorRect
var _botao: BotaoVoltar
var _tween: Tween
var _ocupado := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	Fonte.aplicar(get_tree().root)

	_cobertura = ColorRect.new()
	_cobertura.color = Color.BLACK
	_cobertura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cobertura.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_cobertura)

	_botao = BotaoVoltar.new()
	_botao.visible = false
	_botao.pressionado.connect(_ao_apertar_menu)
	add_child(_botao)

	# Começa preto e revela.
	_tween = create_tween()
	_tween.tween_interval(0.2)
	_tween.tween_property(_cobertura, "modulate:a", 0.0, FADE_INICIAL)
	_tween.tween_callback(_liberar)

	# Personagens .ember enviados de fora (Compartilhar da Forge): importa ao abrir e ao voltar para o app.
	_checar_recebidos.call_deferred()
	# Abertura a frio por "Abrir com": o iOS pode entregar o arquivo (application:openURL) depois da primeira checagem; repete algumas vezes.
	for atraso in [0.5, 1.5, 3.0, 5.0, 8.0]:
		get_tree().create_timer(atraso, true, false, true).timeout.connect(_checar_recebidos)
	# O HUD do sistema (Configurações > Tela) é carregado depois e nunca atrapalha a abertura do app.
	_criar_hud.call_deferred()
	# Segurança: se a tela continuar preta sem nenhuma troca em andamento, libera.
	get_tree().create_timer(4.0).timeout.connect(_seguranca)


func _notification(what: int) -> void:
	# Ao sair do app (Arquivos, Home...) o áudio é silenciado; ao voltar, é reativado antes de qualquer outra coisa.
	# Tentativa de evitar o congelamento na volta (suspeita: o iOS interrompe e retoma o áudio).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_ao_voltar_android()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		AudioServer.set_bus_mute(0, false)
		# espera o iOS terminar de voltar antes de ler/importar arquivos
		get_tree().create_timer(0.5, true, false, true).timeout.connect(_checar_recebidos)


# Fila de .ember esperando confirmação: [{caminho, apagar}]. Um por vez, na tela ConfirmarImportar.
var _fila_importar: Array = []
var _confirmando: bool = false


func _checar_recebidos() -> void:
	for c in Recebidos.pendentes():
		var ja: bool = false
		for it in _fila_importar:
			if str(it["caminho"]) == str(c):
				ja = true
		if not ja:
			_fila_importar.append({"caminho": str(c), "apagar": true})
	_proxima_confirmacao()


# Chamado pelo botão Importar do menu (arquivo escolhido): mostra a mesma tela de confirmação.
func receber_ember(caminho: String, apagar_depois: bool = false) -> void:
	_fila_importar.append({"caminho": caminho, "apagar": apagar_depois})
	_proxima_confirmacao()


func _proxima_confirmacao() -> void:
	if _confirmando or _fila_importar.is_empty():
		return
	var it: Dictionary = _fila_importar.pop_front()
	_confirmando = true
	var tela: Control = ConfirmarImportar.new()
	add_child(tela)
	tela.terminou.connect(_ao_confirmar_terminar)
	tela.abrir(str(it["caminho"]), bool(it["apagar"]))
	Fonte.aplicar(get_tree().root)


func _ao_confirmar_terminar(msg: String) -> void:
	_confirmando = false
	aviso_rapido(msg)
	_proxima_confirmacao.call_deferred()


# Mensagem curta no topo da tela (some sozinha).
func aviso_rapido(texto: String) -> void:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.add_theme_font_size_override("font_size", 18)
	rotulo.add_theme_color_override("font_color", Color.WHITE)
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color(0.08, 0.08, 0.1, 0.92)
	caixa.border_color = Color(1.0, 0.45, 0.1)
	caixa.set_border_width_all(2)
	caixa.set_corner_radius_all(8)
	caixa.set_content_margin_all(10)
	rotulo.add_theme_stylebox_override("normal", caixa)
	rotulo.position = Vector2(240.0, 24.0)
	rotulo.size = Vector2(480.0, 0.0)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(rotulo)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(rotulo, "modulate:a", 0.0, 0.5)
	tw.tween_callback(rotulo.queue_free)


func _criar_hud() -> void:
	var scr = load("res://engine/sistema/HudSistema.gd")
	if scr != null and scr.can_instantiate():
		add_child(scr.new())


func _seguranca() -> void:
	if _cobertura.modulate.a > 0.5 and (_tween == null or not _tween.is_running()):
		_cobertura.modulate.a = 0.0
		_liberar()


func ir_para_luta() -> void:
	_ir(CENA_LUTA, true)


# Todo modo que leva a uma luta passa antes pela seleção de personagens.
func ir_para_selecao(modo: String) -> void:
	modo_luta = modo
	_ir(CENA_SELECAO, false)


func ir_para_exportar() -> void:
	_ir(CENA_EXPORTAR, false)


# Botão MENU da luta: no modo treino abre o menu de pausa; nos outros modos volta ao menu principal.
func _ao_apertar_menu() -> void:
	var cena: Node = get_tree().current_scene
	if modo_luta == "treino" and cena != null and cena.has_method("alternar_menu_treino"):
		if cena.alternar_menu_treino():
			return
	ir_para_menu()


# Botão voltar do Android: na luta faz o mesmo que o botão MENU; em outras telas volta ao menu; no menu, sai.
func _ao_voltar_android() -> void:
	if _ocupado:
		return
	var cena: Node = get_tree().current_scene
	if _botao != null and _botao.visible:
		_ao_apertar_menu()
	elif cena != null and cena.scene_file_path != CENA_MENU:
		ir_para_menu()
	else:
		get_tree().quit()


func ir_para_menu() -> void:
	_ir(CENA_MENU, false)


func _ir(caminho: String, em_luta: bool) -> void:
	if _ocupado:
		return
	_ocupado = true
	_cobertura.mouse_filter = Control.MOUSE_FILTER_STOP
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_cobertura, "modulate:a", 1.0, FADE_SAIDA)
	_tween.tween_callback(_trocar.bind(caminho, em_luta))


func _trocar(caminho: String, em_luta: bool) -> void:
	Config.em_luta = em_luta
	_botao.visible = em_luta
	var erro: int = get_tree().change_scene_to_file(caminho)
	if erro != OK:
		push_error("Ember: não consegui abrir a cena " + caminho)
	_tween = create_tween()
	_tween.tween_interval(0.05)
	_tween.tween_property(_cobertura, "modulate:a", 0.0, FADE_ENTRADA)
	_tween.tween_callback(_liberar)


func _liberar() -> void:
	_ocupado = false
	_cobertura.mouse_filter = Control.MOUSE_FILTER_IGNORE