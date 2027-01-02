extends Node

# Toca sons e músicas. Só olha pastas, não sabe nada sobre o seu jogo.
# Ordem de busca de um evento: som do golpe → som do personagem → comum → silêncio.
# Música: troca com fade cruzado (a atual desce e a nova sobe, 0,5 s cada).

const Eventos = preload("res://engine/sons/Eventos.gd")

const PASTA_COMUNS := "res://sons/comuns/"
const PASTA_INTERFACE := "res://sons/interface/"
const PASTA_MUSICA := "res://musica/"
const PASTAS_PERSONAGEM := ["res://personagens/", "user://personagens/"]
const EXTENSOES := ["ogg", "mp3", "wav"]
signal faixa_mudou(nome: String)

# Faixas do sistema que não entram no sorteio da luta.
const RESERVADAS := ["titulo", "selecao"]
const PASTA_MUSICA_USUARIO := "user://musica/"
const CANAIS := 8
const FADE_MUSICA := 0.5
const VOLUME_MUDO := -60.0
# Normalizador de som: música e efeitos passam por um compressor (segura os picos e levanta os trechos
# baixos) e um limitador (nada passa de -1 dB). Pode ser desligado em Configurações > Áudio.
const BUS_MUSICA := "EmberMusica"
const BUS_EFEITOS := "EmberEfeitos"
const NORM_LIMIAR_DB := -18.0
const NORM_RAZAO := 4.0
const NORM_GANHO_DB := 5.0
const NORM_TETO_DB := -1.0

var _canais: Array[AudioStreamPlayer] = []
var _tween_canal := {}   # player -> Tween de fade/corte
var _canal_arq := {}   # player -> caminho do arquivo que ele toca (para cortar por arquivo)
var _musicas: Array[AudioStreamPlayer] = []
var _ativa: int = 0
var _nome_musica: String = ""
var _cache := {}
var _fades := {}
var nome_faixa: String = ""
var musica_muda: bool = false
var _lista_atual: String = ""
var _grupo_atual: String = ""


func _ready() -> void:
	_criar_barramentos()
	for i in CANAIS:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_EFEITOS
		add_child(p)
		_canais.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = BUS_MUSICA
		m.volume_db = VOLUME_MUDO
		m.finished.connect(_ao_terminar.bind(m))
		add_child(m)
		_musicas.append(m)
	get_node("/root/Config").audio_mudou.connect(_reavaliar)
	_aplicar_normalizador()


# Cria os barramentos de música e de efeitos (cada um com compressor + limitador) e um limitador
# final no Master. Todos os players do Audio tocam nesses barramentos.
func _criar_barramentos() -> void:
	for nome in [BUS_MUSICA, BUS_EFEITOS]:
		if AudioServer.get_bus_index(nome) != -1:
			continue
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, "Master")
		var comp := AudioEffectCompressor.new()
		comp.threshold = NORM_LIMIAR_DB
		comp.ratio = NORM_RAZAO
		comp.gain = NORM_GANHO_DB
		comp.attack_us = 200.0
		comp.release_ms = 250.0
		AudioServer.add_bus_effect(i, comp)
		AudioServer.add_bus_effect(i, _novo_limitador())
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, _novo_limitador())


func _novo_limitador() -> AudioEffectLimiter:
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = NORM_TETO_DB
	lim.threshold_db = -3.0
	return lim


# Liga ou desliga todos os efeitos do normalizador conforme a opção de Configurações.
func _aplicar_normalizador() -> void:
	var ligado: bool = bool(get_node("/root/Config").normalizador_som)
	for nome in [BUS_MUSICA, BUS_EFEITOS, "Master"]:
		var i: int = AudioServer.get_bus_index(nome)
		if i == -1:
			continue
		for e in AudioServer.get_bus_effect_count(i):
			AudioServer.set_bus_effect_enabled(i, e, ligado)


# Devolve o caminho do arquivo que deve tocar, ou "" se não existir nenhum.
# som_golpe: caminho relativo à pasta do personagem (ex.: "golpes/pluviose.ogg"), opcional.
func achar_som(evento: String, personagem_id: String = "", som_golpe: String = "") -> String:
	if personagem_id != "":
		if som_golpe != "":
			var do_golpe := _achar_no_personagem(personagem_id, som_golpe)
			if do_golpe != "":
				return do_golpe
		var do_personagem := _achar_no_personagem(personagem_id, "sons/" + evento)
		if do_personagem != "":
			return do_personagem
	return _achar_base(PASTA_COMUNS + evento)


# corta: "nao" | "todos" (para todos os efeitos que estão tocando) | "especifico" (para só o som corta_arq)
# | "este" (para as outras cópias do mesmo som que ainda estejam tocando, e toca de novo do começo).
# ajuste (opcional, da Forge): {ini, fim, fi, fo} em ms = começar em, terminar em (0 = até o fim), fade in, fade out.
func tocar(evento: String, personagem_id: String = "", som_golpe: String = "", vol: float = 1.0, corta: String = "nao", corta_arq: String = "", ajuste: Dictionary = {}) -> void:
	var caminho: String = achar_som(evento, personagem_id, som_golpe)
	match corta:
		"todos":
			cortar_efeitos()
		"especifico":
			if corta_arq != "":
				cortar_efeitos(achar_som("", personagem_id, corta_arq))
		"este":
			cortar_efeitos(caminho)
	_tocar_efeito(caminho, vol, ajuste)


# Para os efeitos que estão tocando. caminho "" = todos; senão só os que tocam esse arquivo.
func cortar_efeitos(caminho: String = "") -> void:
	for p in _canais:
		if p.playing and (caminho == "" or _canal_arq.get(p, "") == caminho):
			p.stop()
			_canal_arq.erase(p)


func tocar_interface(nome: String) -> void:
	_tocar_efeito(_achar_base(PASTA_INTERFACE + nome))


# Toca sons/interface/<nome>; se não existir, toca o da reserva (ex.: "start" -> "menu_confirma").
func tocar_interface_ou(nome: String, reserva: String) -> void:
	var caminho: String = _achar_base(PASTA_INTERFACE + nome)
	if caminho == "":
		caminho = _achar_base(PASTA_INTERFACE + reserva)
	_tocar_efeito(caminho)


func tocar_musica(nome: String, repetir: bool = true) -> void:
	_lista_atual = ""
	if not _permitido("menu"):
		parar_musica()
		return
	_tocar_arquivo(_achar_base(PASTA_MUSICA + nome), repetir)


# Opções de Configurações > Música. grupo: "menu" (menu, título, seleção) ou "luta".
func _permitido(grupo: String) -> bool:
	var cfg: Node = get_node("/root/Config")
	_grupo_atual = grupo
	return bool(cfg.musica_luta_ligada) if grupo == "luta" else bool(cfg.musica_menu_ligada)


func _reavaliar() -> void:
	_aplicar_normalizador()
	var cfg: Node = get_node("/root/Config")
	var ligado: bool = bool(cfg.musica_luta_ligada) if _grupo_atual == "luta" else bool(cfg.musica_menu_ligada)
	if not ligado:
		var g: String = _grupo_atual
		parar_musica()
		_grupo_atual = g
	elif _lista_atual == "#luta":
		var antes: Array = _arquivos_da_lista("#luta")
		if not antes.has(_nome_musica):
			_proxima_da_lista()


func tocar_musica_personagem(personagem_id: String) -> bool:
	var c: String = _achar_no_personagem(personagem_id, "musica")
	if c == "" or not _permitido("luta"):
		return c != ""
	_lista_atual = ""
	_tocar_arquivo(c, true)
	return true


func tocar_aleatoria(pasta: String, reserva: String = "") -> void:
	if not _permitido("luta" if pasta == "#luta" else "menu"):
		_lista_atual = ""
		parar_musica()
		return
	if not _arquivos_da_lista(pasta).is_empty():
		_lista_atual = pasta
		_proxima_da_lista()
	elif reserva != "":
		tocar_musica(reserva, true)
	else:
		_lista_atual = ""
		parar_musica()


func tocar_luta() -> void:
	tocar_aleatoria("#luta")


func _proxima_da_lista() -> void:
	var arquivos: Array = _arquivos_da_lista(_lista_atual)
	if arquivos.is_empty():
		return
	var escolha: String = str(arquivos[randi() % arquivos.size()])
	var tentativas: int = 0
	while arquivos.size() > 1 and escolha == _nome_musica and tentativas < 8:
		escolha = str(arquivos[randi() % arquivos.size()])
		tentativas += 1
	_tocar_arquivo(escolha, false)


# Faixas de uma lista. "#luta" = raiz de musica/ + menu/ + luta/; outro nome = a pasta musica/<nome>/.
# Também lê user://musica/ (pasta do app no aparelho) com a mesma estrutura.
func _arquivos_da_lista(nome: String, incluir_banidas: bool = false) -> Array:
	var r: Array = []
	for base in [PASTA_MUSICA, PASTA_MUSICA_USUARIO]:
		if nome == "#luta":
			r.append_array(_listar_musicas(str(base), true))
			r.append_array(_listar_musicas(str(base) + "menu/"))
			r.append_array(_listar_musicas(str(base) + "luta/"))
		else:
			r.append_array(_listar_musicas(str(base) + nome + "/"))
	if nome == "#luta" and not incluir_banidas:
		var cfg: Node = get_node("/root/Config")
		var ok: Array = []
		for f in r:
			if not cfg.musica_banida(str(f)):
				ok.append(f)
		r = ok
	return r


# Todas as faixas que podem tocar na luta (para a lista "músicas que não tocam na luta").
func faixas_de_luta() -> Array:
	return _arquivos_da_lista("#luta", true)


func _ao_terminar(p: AudioStreamPlayer) -> void:
	if p == _musicas[_ativa] and _lista_atual != "":
		_proxima_da_lista()


func _listar_musicas(pasta: String, sem_reservadas: bool = false) -> Array:
	var r: Array = []
	var dir := DirAccess.open(pasta)
	if dir == null:
		return r
	for f in dir.get_files():
		var nome: String = str(f).trim_suffix(".import").trim_suffix(".remap")
		if not EXTENSOES.has(nome.get_extension().to_lower()) or r.has(pasta + nome):
			continue
		if sem_reservadas and RESERVADAS.has(nome.get_basename().to_lower()):
			continue
		r.append(pasta + nome)
	return r


func _tocar_arquivo(caminho: String, repetir: bool) -> void:
	if caminho != "" and caminho == _nome_musica and _musicas[_ativa].playing:
		return
	var stream = _carregar(caminho)
	var saindo: AudioStreamPlayer = _musicas[_ativa]
	_ativa = 1 - _ativa
	var entrando: AudioStreamPlayer = _musicas[_ativa]
	_nome_musica = caminho if stream != null else ""
	if saindo.playing:
		_fade(saindo, VOLUME_MUDO, true)
	if stream == null:
		nome_faixa = ""
		faixa_mudou.emit("")
		return
	_definir_loop(stream, repetir)
	entrando.stream = stream
	entrando.volume_db = VOLUME_MUDO
	entrando.play()
	_fade(entrando, VOLUME_MUDO if musica_muda else 0.0, false)
	nome_faixa = _nome_bonito(caminho)
	faixa_mudou.emit(nome_faixa)


func _nome_bonito(caminho: String) -> String:
	return caminho.get_file().get_basename().replace("_", " ").replace("-", " ").capitalize()


# Silencia só a música (os efeitos continuam).
func definir_mudo(m: bool) -> void:
	musica_muda = m
	var p: AudioStreamPlayer = _musicas[_ativa]
	if _fades.has(p):
		_fades[p].kill()
	if p.playing:
		p.volume_db = VOLUME_MUDO if m else 0.0


func parar_musica() -> void:
	_nome_musica = ""
	var p: AudioStreamPlayer = _musicas[_ativa]
	if p.playing:
		_fade(p, VOLUME_MUDO, true)


func _fade(p: AudioStreamPlayer, alvo: float, parar_no_fim: bool) -> void:
	if _fades.has(p):
		_fades[p].kill()
	var t := create_tween()
	_fades[p] = t
	t.tween_property(p, "volume_db", alvo, FADE_MUSICA)
	if parar_no_fim:
		t.tween_callback(p.stop)


func _tocar_efeito(caminho: String, vol: float = 1.0, ajuste: Dictionary = {}) -> void:
	var stream = _carregar(caminho)
	if stream == null:
		return
	var livre: AudioStreamPlayer = _canais[0]
	for p in _canais:
		if not p.playing:
			livre = p
			break
	livre.stream = stream
	var alvo_db: float = linear_to_db(clampf(vol, 0.001, 1.0))
	livre.volume_db = alvo_db
	var ini: float = maxf(float(ajuste.get("ini", 0)), 0.0) / 1000.0
	var fim: float = maxf(float(ajuste.get("fim", 0)), 0.0) / 1000.0
	var fade_in: float = maxf(float(ajuste.get("fi", 0)), 0.0) / 1000.0
	var fade_out: float = maxf(float(ajuste.get("fo", 0)), 0.0) / 1000.0
	if _tween_canal.has(livre) and _tween_canal[livre] != null:
		(_tween_canal[livre] as Tween).kill()
	_tween_canal.erase(livre)
	if ini > 0.0 and ini < stream.get_length():
		livre.play(ini)
	else:
		ini = 0.0
		livre.play()
	_canal_arq[livre] = caminho
	if fade_in > 0.0:
		livre.volume_db = -80.0
	if fade_in > 0.0 or fade_out > 0.0 or fim > ini:
		# Tween único por canal: fade in, espera, fade out e para no "terminar em".
		var total: float = (fim if fim > ini else stream.get_length()) - ini
		var tw: Tween = create_tween()
		_tween_canal[livre] = tw
		if fade_in > 0.0:
			tw.tween_property(livre, "volume_db", alvo_db, minf(fade_in, total))
		var espera: float = maxf(total - maxf(fade_in, 0.0) - fade_out, 0.0) if fade_in > 0.0 else maxf(total - fade_out, 0.0)
		tw.tween_interval(espera)
		if fade_out > 0.0:
			tw.tween_property(livre, "volume_db", -80.0, minf(fade_out, total))
		tw.tween_callback(livre.stop)


func _achar_no_personagem(personagem_id: String, relativo: String) -> String:
	for raiz in PASTAS_PERSONAGEM:
		var achado := _achar_base(raiz + personagem_id + "/" + relativo)
		if achado != "":
			return achado
	return ""


# Aceita o caminho com extensão ou sem extensão (testa ogg, mp3, wav).
# Em exportações, os arquivos de áudio de res:// são importados e não existem como arquivo solto:
# FileAccess.file_exists dá falso. Por isso res:// é conferido com ResourceLoader.exists.
func _existe(caminho: String) -> bool:
	if caminho.begins_with("res://"):
		return ResourceLoader.exists(caminho) or FileAccess.file_exists(caminho)
	return FileAccess.file_exists(caminho)


func _achar_base(base: String) -> String:
	if base.get_extension().to_lower() in EXTENSOES and _existe(base):
		return base
	for ext in EXTENSOES:
		if _existe(base + "." + ext):
			return base + "." + ext
	return ""


func _definir_loop(stream, repetir: bool) -> void:
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = repetir
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if repetir else AudioStreamWAV.LOOP_DISABLED


# res:// passa pelo importador do Godot (a exportação já importa tudo).
# user:// não tem importador: lê os bytes direto.
func _carregar(caminho: String):
	if caminho == "":
		return null
	if _cache.has(caminho):
		return _cache[caminho]
	var stream = null
	if caminho.begins_with("res://"):
		stream = load(caminho)
	else:
		stream = _carregar_de_bytes(caminho)
	_cache[caminho] = stream
	return stream


func _carregar_de_bytes(caminho: String):
	var bytes := FileAccess.get_file_as_bytes(caminho)
	if bytes.is_empty():
		return null
	match caminho.get_extension().to_lower():
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3
		"wav":
			return _wav_de_bytes(bytes)
		"ogg":
			push_warning("OGG de pasta do usuário ainda não é suportado: " + caminho + " (use WAV ou MP3)")
			return null
	return null


# Lê um WAV PCM de 16 bits direto dos bytes (formato 1, sem compressão).
func _wav_de_bytes(b: PackedByteArray) -> AudioStreamWAV:
	if b.size() < 12 or b.slice(0, 4).get_string_from_ascii() != "RIFF" or b.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var pos := 12
	var formato := -1
	var canais := 1
	var taxa := 44100
	var bits := 16
	var dados := PackedByteArray()
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var tam := b.decode_u32(pos + 4)
		var ini := pos + 8
		if id == "fmt " and ini + 16 <= b.size():
			formato = b.decode_u16(ini)
			canais = b.decode_u16(ini + 2)
			taxa = b.decode_u32(ini + 4)
			bits = b.decode_u16(ini + 14)
		elif id == "data":
			dados = b.slice(ini, mini(ini + tam, b.size()))
		pos = ini + tam + (tam & 1)
	if formato != 1 or bits != 16 or dados.is_empty():
		return null
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = taxa
	s.stereo = canais == 2
	s.data = dados
	return s