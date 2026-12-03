extends Node

# Atualização da Ember Engine pelo GitHub, sem apagar o que você fez no seu fork.
#
# Como funciona
# - versao.json (na raiz) descreve uma versão oficial: número, notas e o sha256 de cada engine/**/*.gd.
#   "repositorio" ("dono/repo") é o repositório OFICIAL da engine. Vazio = atualização desligada.
# - Ao abrir o app, baixa o versao.json oficial. Se for mais novo que o instalado, mostra um pop-up:
#   Atualizar agora / Lembrar depois (aparece de novo na próxima abertura) / Não mostrar novamente (esta versão).
# - Um arquivo só é atualizado se NÃO foi modificado por você: o hash dele no app tem que ser igual ao da
#   versão oficial instalada. Arquivo que você mexeu (menu próprio, por exemplo) é mantido como está.
# - Os arquivos novos ficam em user://atualizacao/pacote.zip e são montados por cima do app na próxima
#   abertura (_init, antes dos outros autoloads). Se você recompilar com uma versão igual ou mais nova, o
#   pacote é descartado sozinho.
# Este script é o PRIMEIRO autoload e não depende de nenhum outro.

const ARQ_VERSAO := "res://versao.json"
const PASTA := "user://atualizacao/"
const PACOTE := "user://atualizacao/pacote.zip"
const PACOTE_NOVO := "user://atualizacao/pacote_novo.zip"
const PACOTE_INFO := "user://atualizacao/pacote.json"
const ESTADO := "user://atualizacao/estado.cfg"
const ESPERA_INICIAL := 2.0

var _base: Dictionary = {}       # versao.json empacotado no app
var _pacote: Dictionary = {}     # {"versao", "arquivos": {caminho: hash}} do pacote já baixado (se montado)
var _remoto: Dictionary = {}
var _plano_atualizar: Array = []
var _plano_manter: Array = []
var _camada: CanvasLayer = null
var _http: HTTPRequest = null
var _baixados: Dictionary = {}
var _fila: Array = []


func _init() -> void:
	_base = _ler_json(ARQ_VERSAO)
	_pacote = _ler_json(PACOTE_INFO)
	var v_app: String = _versao_app()
	if not _pacote.is_empty() and FileAccess.file_exists(PACOTE) and _comparar(str(_pacote.get("versao", "0")), v_app) > 0:
		ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(PACOTE), true)
	elif not _pacote.is_empty():
		# o app foi recompilado com versão igual ou mais nova: o pacote antigo não vale mais
		DirAccess.remove_absolute(PACOTE)
		DirAccess.remove_absolute(PACOTE_INFO)
		_pacote = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if str(_base.get("repositorio", "")).strip_edges() == "":
		return
	get_tree().create_timer(ESPERA_INICIAL).timeout.connect(_checar)


# ---------- versões ----------

func _versao_app() -> String:
	var v: String = str(_base.get("versao", ""))
	if v == "":
		v = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	return v


func versao_instalada() -> String:
	var v: String = _versao_app()
	if not _pacote.is_empty() and _comparar(str(_pacote.get("versao", "0")), v) > 0:
		return str(_pacote["versao"])
	return v


# >0: a é mais nova que b.
static func _comparar(a: String, b: String) -> int:
	var pa: PackedStringArray = a.split(".")
	var pb: PackedStringArray = b.split(".")
	for i in range(maxi(pa.size(), pb.size())):
		var x: int = int(pa[i]) if i < pa.size() else 0
		var y: int = int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


static func _ler_json(caminho: String) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return v if typeof(v) == TYPE_DICTIONARY else {}


# ---------- verificação ----------

func _url_raw(caminho: String) -> String:
	return "https://raw.githubusercontent.com/%s/%s/%s" % [str(_base["repositorio"]).strip_edges(), str(_base.get("branch", "main")), caminho]


func _checar() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_ao_receber_versao)
	if _http.request(_url_raw("versao.json")) != OK:
		_http.queue_free()


func _ao_receber_versao(resultado: int, codigo: int, _cab: PackedStringArray, corpo: PackedByteArray) -> void:
	_http.request_completed.disconnect(_ao_receber_versao)
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		return                          # sem internet ou repositório sem versao.json: segue sem avisar
	var v: Variant = JSON.parse_string(corpo.get_string_from_utf8())
	if typeof(v) != TYPE_DICTIONARY or not (v as Dictionary).has("versao"):
		return
	_remoto = v
	var nova: String = str(_remoto["versao"])
	if _comparar(nova, versao_instalada()) <= 0:
		return
	var cfg := ConfigFile.new()
	cfg.load(ESTADO)
	if str(cfg.get_value("estado", "ignorar_versao", "")) == nova:
		return
	_montar_plano()
	_mostrar_novidade()


# Decide o que atualizar e o que manter. Arquivo só é trocado se o conteúdo atual é o da versão oficial instalada.
func _montar_plano() -> void:
	_plano_atualizar = []
	_plano_manter = []
	var base_arq: Dictionary = _base.get("arquivos", {})
	var pac_arq: Dictionary = _pacote.get("arquivos", {})
	var novos: Dictionary = _remoto.get("arquivos", {})
	for caminho in novos.keys():
		var c: String = str(caminho)
		if not c.begins_with("engine/") or not c.ends_with(".gd") or c.contains(".."):
			continue
		var h_novo: String = str(novos[c])
		var h_local: String = FileAccess.get_sha256("res://" + c) if FileAccess.file_exists("res://" + c) else ""
		var h_oficial: String = str(pac_arq.get(c, base_arq.get(c, "")))
		if h_local == h_novo:
			continue
		if h_local == "" and h_oficial == "":
			_plano_atualizar.append(c)           # arquivo novo da engine
		elif h_local != "" and h_local == h_oficial:
			_plano_atualizar.append(c)           # intacto: pode atualizar
		else:
			_plano_manter.append(c)              # você modificou (ou apagou): não mexe


# ---------- pop-ups ----------

func _mostrar_novidade() -> void:
	var notas: String = ""
	for n in _remoto.get("notas", []):
		notas += "•  %s\n" % str(n)
	var corpo: String = "Ember Engine %s está disponível (você usa a %s).\n\n" % [str(_remoto["versao"]), versao_instalada()]
	if notas != "":
		corpo += "NOVIDADES\n" + notas + "\n"
	corpo += "%d arquivo(s) serão atualizados.\n" % _plano_atualizar.size()
	if not _plano_manter.is_empty():
		corpo += "%d arquivo(s) que você modificou no seu fork serão MANTIDOS como estão.\n" % _plano_manter.size()
	corpo += "\nAVISO: uma atualização pode quebrar algo que já funciona (principalmente se o seu fork depende de partes da engine que mudaram). Faça um backup do seu fork antes."
	var botoes: Array = []
	if not _plano_atualizar.is_empty():
		botoes.append({"texto": "Atualizar agora", "acao": _baixar_tudo})
	botoes.append({"texto": "Lembrar depois", "acao": _fechar})
	botoes.append({"texto": "Não mostrar novamente", "acao": _nao_mostrar})
	_janela("Atualização disponível", corpo, botoes)


func _nao_mostrar() -> void:
	var cfg := ConfigFile.new()
	cfg.load(ESTADO)
	cfg.set_value("estado", "ignorar_versao", str(_remoto.get("versao", "")))
	DirAccess.make_dir_recursive_absolute(PASTA)
	cfg.save(ESTADO)
	_fechar()


func _fechar() -> void:
	if _camada != null:
		_camada.queue_free()
		_camada = null


func _janela(titulo: String, corpo: String, botoes: Array) -> void:
	_fechar()
	_camada = CanvasLayer.new()
	_camada.layer = 200
	add_child(_camada)
	var fundo := ColorRect.new()
	fundo.color = Color(0.0, 0.0, 0.0, 0.7)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	_camada.add_child(fundo)
	var painel := PanelContainer.new()
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color(0.06, 0.05, 0.05, 0.98)
	caixa.border_color = Color(1.0, 0.45, 0.1)
	caixa.set_border_width_all(2)
	caixa.set_corner_radius_all(14)
	caixa.set_content_margin_all(20)
	painel.add_theme_stylebox_override("panel", caixa)
	painel.custom_minimum_size = Vector2(620.0, 0.0)
	fundo.add_child(painel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	painel.add_child(col)
	var t := Label.new()
	t.text = titulo
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35))
	col.add_child(t)
	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(580.0, 250.0)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(rolagem)
	var c := Label.new()
	c.text = corpo
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.custom_minimum_size = Vector2(570.0, 0.0)
	c.add_theme_font_size_override("font_size", 16)
	rolagem.add_child(c)
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 10)
	col.add_child(linha)
	var primeiro: Button = null
	for b in botoes:
		var bt := Button.new()
		bt.text = str(b["texto"])
		bt.custom_minimum_size = Vector2(170.0, 44.0)
		bt.add_theme_font_size_override("font_size", 16)
		bt.pressed.connect(b["acao"])
		linha.add_child(bt)
		if primeiro == null:
			primeiro = bt
	painel.position = Vector2((960.0 - 620.0) * 0.5, 70.0)
	if primeiro != null:
		primeiro.grab_focus.call_deferred()


# ---------- baixar e preparar ----------

func _baixar_tudo() -> void:
	_baixados = {}
	_fila = _plano_atualizar.duplicate()
	_janela("Atualizando…", "Baixando os arquivos da Ember Engine %s.\nNão feche o app." % str(_remoto["versao"]), [])
	_proximo_download()


func _proximo_download() -> void:
	if _fila.is_empty():
		_gravar_pacote()
		return
	var caminho: String = str(_fila[0])
	_http.request_completed.connect(_ao_baixar, CONNECT_ONE_SHOT)
	if _http.request(_url_raw(caminho)) != OK:
		_falhar("Não consegui iniciar o download de %s." % caminho)


func _ao_baixar(resultado: int, codigo: int, _cab: PackedStringArray, corpo: PackedByteArray) -> void:
	var caminho: String = str(_fila.pop_front())
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		_falhar("Falha ao baixar %s (código %d)." % [caminho, codigo])
		return
	var esperado: String = str((_remoto["arquivos"] as Dictionary)[caminho])
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(corpo)
	if ctx.finish().hex_encode() != esperado:
		_falhar("O arquivo %s veio diferente do esperado. Nada foi alterado." % caminho)
		return
	_baixados[caminho] = corpo
	_proximo_download()


func _falhar(msg: String) -> void:
	_janela("Não foi possível atualizar", msg + "\n\nNada foi alterado no seu app. Tente de novo mais tarde.", [{"texto": "Fechar", "acao": _fechar}])


# Junta o pacote anterior (se houver) com os arquivos novos e grava pacote.zip + pacote.json.
func _gravar_pacote() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	var conteudo: Dictionary = {}
	if FileAccess.file_exists(PACOTE):
		var leitor := ZIPReader.new()
		if leitor.open(PACOTE) == OK:
			for f in leitor.get_files():
				conteudo[str(f)] = leitor.read_file(str(f))
			leitor.close()
	var hashes: Dictionary = (_pacote.get("arquivos", {}) as Dictionary).duplicate()
	for c in _baixados.keys():
		conteudo[c] = _baixados[c]
		hashes[c] = str((_remoto["arquivos"] as Dictionary)[c])
	var z := ZIPPacker.new()
	if z.open(ProjectSettings.globalize_path(PACOTE_NOVO)) != OK:
		_falhar("Não consegui gravar o pacote no aparelho.")
		return
	for c in conteudo.keys():
		z.start_file(str(c))
		z.write_file(conteudo[c])
		z.close_file()
	z.close()
	DirAccess.remove_absolute(PACOTE)
	DirAccess.rename_absolute(PACOTE_NOVO, PACOTE)
	var j := FileAccess.open(PACOTE_INFO, FileAccess.WRITE)
	if j == null:
		_falhar("Não consegui gravar o pacote no aparelho.")
		return
	j.store_string(JSON.stringify({"versao": str(_remoto["versao"]), "arquivos": hashes}, "\t"))
	j.close()
	var corpo: String = "Ember Engine %s baixada: %d arquivo(s) atualizados.\n" % [str(_remoto["versao"]), _baixados.size()]
	if not _plano_manter.is_empty():
		corpo += "Mantidos como estão (você modificou): %d arquivo(s).\n" % _plano_manter.size()
	corpo += "\nFeche o Ember por completo e abra de novo para a atualização começar a valer."
	_janela("Atualização pronta", corpo, [{"texto": "OK", "acao": _fechar}])
