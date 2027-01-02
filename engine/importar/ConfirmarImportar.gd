extends Control

# Tela que aparece ao chegar um personagem .ember (Compartilhar da Forge, Abrir com..., ou botão Importar do menu).
# Mostra o nome e o sprite parado e pergunta se adiciona. Se já existe um personagem com esse nome:
# Substituir (troca o atual pelo novo) ou Adicionar como novo (pede outro nome, para não repetir).
# Autoloads são acessados por get_node, para o script compilar sem eles.

const Pacote = preload("res://engine/formato/Pacote.gd")
const Formato = preload("res://engine/formato/Formato.gd")

signal terminou(mensagem: String)

var _caminho: String = ""
var _apagar_arquivo: bool = false
var _previa: Dictionary = {}
var _nome: String = ""
var _existente: Dictionary = {}     # item do catálogo com o mesmo nome (vazio = não existe)
var _caixa: VBoxContainer = null
var _campo: LineEdit = null
var _erro: Label = null


func abrir(caminho: String, apagar_arquivo: bool) -> void:
	_caminho = caminho
	_apagar_arquivo = apagar_arquivo
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_previa = Pacote.previa(caminho)
	if not bool(_previa["ok"]):
		_finalizar("Não deu para importar: %s" % str(_previa["erro"]))
		return
	_nome = str(_previa["nome"])
	_existente = _achar_existente(_nome)
	_montar()
	_tela_inicial()


func _catalogo() -> Node:
	return get_node("/root/Catalogo")


func _achar_existente(nome: String) -> Dictionary:
	var id_novo: String = Formato.sanitizar_id(nome)
	for it in _catalogo().lista():
		if str(it["nome"]).to_lower() == nome.to_lower() or str(it["id"]) == id_novo:
			return it
	return {}


func _nome_ocupado(nome: String) -> bool:
	return not _achar_existente(nome).is_empty()


func _montar() -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0.0, 0.0, 0.0, 0.78)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var painel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.15, 0.98)
	sb.border_color = Color(1.0, 0.45, 0.1)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	painel.add_theme_stylebox_override("panel", sb)
	painel.position = Vector2(200.0, 50.0)
	painel.custom_minimum_size = Vector2(560.0, 0.0)
	add_child(painel)
	_caixa = VBoxContainer.new()
	_caixa.add_theme_constant_override("separation", 10)
	painel.add_child(_caixa)


func _limpar() -> void:
	for c in _caixa.get_children():
		_caixa.remove_child(c)
		c.queue_free()
	_campo = null
	_erro = null


func _rotulo(texto: String, tam: int, cor: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _botao(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0.0, 46.0)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(acao)
	return b


func _imagem() -> Control:
	var tex: Texture2D = _previa.get("textura", null)
	if tex == null:
		return _rotulo("(sem imagem do sprite parado)", 14, Color(0.7, 0.68, 0.85))
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0.0, 220.0)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return tr


func _tela_inicial() -> void:
	_limpar()
	if _existente.is_empty():
		_caixa.add_child(_rotulo("Adicionar novo personagem?", 24, Color(1.0, 0.6, 0.2)))
	else:
		_caixa.add_child(_rotulo("Esse personagem já existe", 24, Color(1.0, 0.6, 0.2)))
	_caixa.add_child(_imagem())
	_caixa.add_child(_rotulo(_nome, 30))
	if _existente.is_empty():
		_caixa.add_child(_botao("Adicionar", _adicionar_normal))
	else:
		_caixa.add_child(_rotulo("Já tem um personagem chamado \"%s\". O que fazer?" % str(_existente["nome"]), 16, Color(0.8, 0.78, 0.95)))
		if not _catalogo().eh_protegido(str(_existente["id"])):
			_caixa.add_child(_botao("Substituir o atual pelo novo", _substituir))
		_caixa.add_child(_botao("Adicionar como novo personagem", _tela_renomear))
	_caixa.add_child(_botao("Cancelar", _cancelar))


func _tela_renomear() -> void:
	_limpar()
	_caixa.add_child(_rotulo("Dê outro nome ao novo personagem", 22, Color(1.0, 0.6, 0.2)))
	_caixa.add_child(_imagem())
	_campo = LineEdit.new()
	_campo.text = _sugestao_nome()
	_campo.max_length = 40
	_campo.add_theme_font_size_override("font_size", 24)
	_campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_campo.select_all_on_focus = true
	_caixa.add_child(_campo)
	_erro = _rotulo("", 15, Color(1.0, 0.5, 0.45))
	_caixa.add_child(_erro)
	_caixa.add_child(_botao("Adicionar", _confirmar_renomeado))
	_caixa.add_child(_botao("Voltar", _tela_inicial))


func _sugestao_nome() -> String:
	var n: int = 2
	while _nome_ocupado("%s %d" % [_nome, n]):
		n += 1
	return "%s %d" % [_nome, n]


func _confirmar_renomeado() -> void:
	var novo: String = _campo.text.strip_edges()
	if novo == "":
		_erro.text = "Escreva um nome."
	elif _nome_ocupado(novo):
		_erro.text = "Já existe um personagem com esse nome. Escolha outro."
	else:
		_importar({"nome": novo}, "Personagem adicionado: " + novo)


func _adicionar_normal() -> void:
	_importar({}, "Personagem adicionado: " + _nome)


func _substituir() -> void:
	var id: String = str(_existente["id"])
	# Personagem do app (user://): apaga a pasta velha antes. Um que vem dentro do jogo (res://) fica por baixo
	# e o novo, com o mesmo id, passa a valer no lugar dele.
	if str(_existente["origem"]) == "usuario":
		_catalogo()._apagar_pasta(str(_existente["pasta"]))
	_importar({"id": id}, "Personagem substituído: " + _nome)


func _importar(opcoes: Dictionary, ok_msg: String) -> void:
	var r: Dictionary = Pacote.importar_arquivo(_caminho, opcoes)
	if bool(r["ok"]):
		_catalogo().recarregar()
		_finalizar(ok_msg)
	else:
		_finalizar("Não deu para importar %s: %s" % [_nome, str(r["erro"])])


func _cancelar() -> void:
	_finalizar("Importação cancelada")


func _finalizar(msg: String) -> void:
	if _apagar_arquivo and _caminho != "":
		DirAccess.remove_absolute(_caminho)
	terminou.emit(msg)
	queue_free()
