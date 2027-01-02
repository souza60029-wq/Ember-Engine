extends RefCounted

# Lê o arquivo .ember gerado pelo Ember Forge (JSON com sprites em base64, boxes por frame, ticks,
# fases, magias e condições; ver EMBER_FORMAT.md) e monta um personagem no formato da engine.
# Os sprites viram PNGs em <pasta>/sprites/. As boxes ficam em "forge.moves" (px do sprite, x+ = frente).
# Formato 2: inputs, pulos, quick, props, hit, dano, repetições e sons vêm no arquivo. O que a Forge
# NÃO manda (força, custo, física) a engine decide aqui. Arquivos v1 continuam valendo.

const Formato = preload("res://engine/formato/Formato.gd")
const Combate = preload("res://engine/nucleo/Combate.gd")

const MAX_TICKS := 220
# TAMANHO NA TELA: todos os personagens usam a mesma escala de pixel (Combate.ESCALA_PIXEL), então o
# tamanho de cada um depende da altura em px dos sprites. Para mudar o tamanho de todos: Combate.ESCALA_SPRITES (um número só).
const MAX_SPRITES := 3000

# Slot antigo da engine -> move da Forge.
const SLOTS := {
	"parado": "parado", "andando": "andando_frente", "pulando": "pulando", "defendendo": "defesa_neutra",
	"bloqueio": "defesa_neutra", "golpeado_alto": "hit_overhead", "golpeado_medio": "hit_mid",
	"golpeado_baixo": "hit_low", "caido": "caindo_frente", "rasteira": "caindo_rolando",
	"levantando": "levantando_frente", "esquiva": "roll", "ko": "caindo_frente", "parry": "parry",
	"guarda_quebrada": "guarda_quebrada",
}
const PADRAO := {"light_punch": "LP", "light_kick": "LK", "strong_punch": "SP", "strong_kick": "SK", "blow_off": "BO"}
const EM_CICLO := ["parado", "afk", "andando_frente", "andando_costas", "agachado", "defesa_neutra", "defesa_alta",
	"defesa_agachado", "defesa_aerea", "correndo", "stun"]
# Comandos dos golpes "custom" (a Forge não define): na ordem em que aparecem no arquivo.
# Estados em que os pés ficam no chão: aqui a engine nivela os pés entre os quadros da mesma animação.
const NIVELA_PES := ["parado", "afk", "andando_frente", "andando_costas", "agachado", "correndo", "defesa_neutra",
	"defesa_alta", "defesa_agachado", "parry", "guarda_quebrada", "stun", "levantando_frente", "levantando_costas", "roll"]
const COMANDOS_CUSTOM := ["236P", "236K", "623P", "623K", "214P", "214K", "2363214P", "2363214K"]


static func eh_forge(texto: String) -> bool:
	var t: String = texto.strip_edges()
	return t.begins_with("{") and t.contains("\"ember_format\"")


static func _falha(msg: String) -> Dictionary:
	return {"ok": false, "erro": msg, "personagem": {}}


static func _arq(id: String) -> String:
	var r: String = ""
	for c in id.to_lower():
		r += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" else "_"
	return r.left(60)


# Converte o texto do .ember e grava os sprites em pasta/sprites/. Devolve {ok, erro, personagem}.
static func importar_texto(texto: String, pasta: String) -> Dictionary:
	var bruto: Variant = JSON.parse_string(Formato.migrar_texto(texto))
	if typeof(bruto) != TYPE_DICTIONARY:
		return _falha("O arquivo .ember não é um JSON válido.")
	var raiz: Dictionary = bruto
	if int(raiz.get("ember_format", 0)) < 1:
		return _falha("Isso não é um arquivo do Ember Forge.")
	if typeof(raiz.get("sprites", null)) != TYPE_DICTIONARY or typeof(raiz.get("moves", null)) != TYPE_DICTIONARY:
		return _falha("O arquivo não tem 'sprites' e 'moves'.")
	var olhando: String = "esquerda" if str(raiz.get("olhando", "direita")) == "esquerda" else "direita"
	var espelha: bool = olhando == "esquerda"   # a arte olha para a esquerda: a "frente" é o x negativo

	# 1) sprites: cada PNG é gravado uma vez
	var tabela: Dictionary = raiz["sprites"]
	if tabela.size() > MAX_SPRITES:
		return _falha("Sprites demais no arquivo.")
	DirAccess.make_dir_recursive_absolute(pasta + "sprites/")
	var arquivos := {}   # id -> "sprites/xxx.png"
	var tamanhos := {}   # id -> Vector2i
	var vazios := {}     # id -> linhas transparentes na base do sprite
	for id in tabela.keys():
		var info: Variant = tabela[id]
		if typeof(info) != TYPE_DICTIONARY:
			continue
		var png: String = str((info as Dictionary).get("png", ""))
		var virgula: int = png.find(",")
		if virgula >= 0:
			png = png.substr(virgula + 1)
		var bytes: PackedByteArray = Marshalls.base64_to_raw(png)
		var img := Image.new()
		if bytes.is_empty() or img.load_png_from_buffer(bytes) != OK:
			return _falha("Um sprite do arquivo está corrompido.")
		var nome_arq: String = "sprites/" + _arq(str(id)) + ".png"
		var f := FileAccess.open(pasta + nome_arq, FileAccess.WRITE)
		if f == null:
			return _falha("Não consegui gravar os sprites neste aparelho.")
		f.store_buffer(bytes)
		f.close()
		vazios[str(id)] = _vazio_embaixo(img)
		arquivos[str(id)] = nome_arq
		tamanhos[str(id)] = Vector2i(img.get_width(), img.get_height())

	# 1b) sons (tabela deduplicada): gravados em pasta/sons/. Só wav, mp3 e ogg tocam na engine.
	var sons_arq := {}   # id -> "sons/xxx.ext"
	var sons_ignorados: int = 0
	if typeof(raiz.get("sons", null)) == TYPE_DICTIONARY:
		DirAccess.make_dir_recursive_absolute(pasta + "sons/")
		for sid in (raiz["sons"] as Dictionary).keys():
			var si: Variant = raiz["sons"][sid]
			if typeof(si) != TYPE_DICTIONARY:
				continue
			var ext: String = str((si as Dictionary).get("formato", "")).to_lower()
			if not ["wav", "mp3", "ogg"].has(ext):
				sons_ignorados += 1
				continue
			var dados: String = str(si.get("dados", ""))
			var vir: int = dados.find(",")
			if vir >= 0:
				dados = dados.substr(vir + 1)
			var sb: PackedByteArray = Marshalls.base64_to_raw(dados)
			if sb.is_empty():
				continue
			var arq_som: String = "sons/" + _arq(str(sid)) + "." + ext
			var fs := FileAccess.open(pasta + arq_som, FileAccess.WRITE)
			if fs == null:
				continue
			fs.store_buffer(sb)
			fs.close()
			sons_arq[str(sid)] = arq_som

	# 2) moves
	var moves := {}
	for nome in (raiz["moves"] as Dictionary).keys():
		var m: Variant = raiz["moves"][nome]
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var mv: Dictionary = _move(str(nome), m, arquivos, tamanhos, espelha, vazios, sons_arq)
		if not (mv["frames"] as Array).is_empty() or str(mv["tipo"]) == "Golpes":
			moves[str(nome)] = mv
	if not moves.has("parado") or (moves["parado"]["frames"] as Array).is_empty():
		return _falha("O personagem precisa ter o estado 'parado' com sprites.")

	# 3) tamanho na tela
	var pf: Dictionary = moves["parado"]["frames"][0]
	var esc: float = Combate.ESCALA_PIXEL

	# 4) golpes da engine
	var golpes: Array = []
	var n_custom: int = 0
	for nome in moves.keys():
		var mv: Dictionary = moves[nome]
		var tipo: String = str(mv["tipo"])
		if tipo != "Padrao" and tipo != "Golpes":
			continue
		var g: Dictionary
		if PADRAO.has(nome):
			g = Formato.golpe_base(str(PADRAO[nome]))
		else:
			g = Formato.padrao_golpe()
			g["nome"] = str(nome).replace("_", " ").capitalize()
			g["dano"] = 80
			g["forca"] = 2
			if (mv["input"] as Dictionary).is_empty():
				# Arquivo v1 (sem input): a engine escolhe um comando.
				g["comando"] = COMANDOS_CUSTOM[n_custom % COMANDOS_CUSTOM.size()]
				g["botao"] = "LP" if str(g["comando"]).ends_with("P") else "LK"
				n_custom += 1
		g["forge_move"] = str(nome)
		if str(mv["nome"]) != "":
			g["nome"] = str(mv["nome"])
		g["categoria"] = str(mv["categoria"])
		g["grupo"] = str(mv["grupo"])
		# Barra de especial: a Forge manda % da barra (100 = cheia); a engine guarda na escala antiga (x5).
		g["custo"] = int(round(float(mv["custo_pct"]) / 0.2))
		g["custo_so_acerto"] = bool(mv["custo_so_acerto"])
		g["uma_tentativa"] = bool(mv["uma_tentativa"])
		g["barra_enche"] = bool(mv["barra_enche"])
		g["vida_max"] = float(mv["vida_max"])
		g["zoom"] = mv["zoom"]
		g["versao"] = str(mv["versao"])
		g["versao_fraca"] = str(mv["versao_fraca"])
		g["versao_forte"] = str(mv["versao_forte"])
		# Formato 2: comando, quick, propriedades, hit e dano vêm do arquivo.
		g["input"] = mv["input"]
		if not (mv["input"] as Dictionary).is_empty() and str((mv["input"] as Dictionary)["botao"]) != "" and str((mv["input"] as Dictionary)["botao"]) != "ESQ":
			g["botao"] = str((mv["input"] as Dictionary)["botao"])
		g["quick"] = mv["quick"]
		g["props"] = mv["props"]
		g["reacoes"] = mv["reacoes"]
		g["hit"] = mv["hit"]
		g["hits_extra"] = mv["hits_extra"]
		g["dano_pct"] = float(mv["dano"])
		g["nivel"] = str(mv["nivel"])
		g["condicoes"] = mv["condicoes"]
		g["so_ar"] = false
		for c in mv["condicoes"]:
			if str((c as Dictionary)["k"]) == "no_ar":
				g["so_ar"] = true
		var d: Dictionary = mv["derivado"]
		var total: int = int(mv["ticks_total"])
		var ini: int = int(d["startup"])
		var ativo: int = maxi(int(d["active"]), 1)
		var rec: int = int(d["recovery"])
		if ini + ativo + rec < total:
			rec += total - (ini + ativo + rec)
		g["startup"] = ini
		g["active"] = ativo
		g["recovery"] = rec
		g["frames"] = mv["sprites_ticks"]
		var hb: Array = _primeira_hitbox(mv)
		if not hb.is_empty():
			g["hitbox"] = {"x": hb[0], "y": hb[1], "w": hb[2], "h": hb[3]}
		golpes.append(g)

	# 5) animações antigas (slots), usadas por telas que ainda não conhecem o formato novo
	var slots := {}
	for slot in SLOTS.keys():
		var alvo: String = str(SLOTS[slot])
		if moves.has(alvo):
			var lista: Array = []
			for fr in moves[alvo]["frames"]:
				lista.append(str(fr["sprite"]))
			slots[slot] = lista

	var nome_p: String = str(raiz.get("nome", "Sem nome")).strip_edges().left(40)
	if nome_p == "":
		nome_p = "Sem nome"
	var forge_moves := {}
	for k in moves.keys():
		var mv2: Dictionary = (moves[k] as Dictionary).duplicate()
		mv2.erase("sprites_ticks")
		forge_moves[k] = mv2
	return {
		"ok": true,
		"erro": "",
		"personagem": {
			"formato": Formato.VERSAO,
			"id": Formato.sanitizar_id(nome_p),
			"nome": nome_p,
			"altura_px": Formato.ALTURA_PADRAO,
			"olhando": olhando,
			"escala_forge": esc,
			"arte_card": str(pf["sprite"]),
			"arte_selecao": str(pf["sprite"]),
			"sprites": slots,
			"magias": [],
			"golpes": golpes,
			"forge": {"moves": forge_moves, "pulos": _pulos(raiz.get("pulos", null)), "sons_ignorados": sons_ignorados,
				"config": _config(raiz.get("config", null)), "movelist": _movelist(raiz.get("movelist", null)),
				"ordem": _lista_texto(raiz.get("ordem", null))},
		},
	}


# Os 4 pulos do arquivo: altura (px), ticks no ar, avanço (px) e comando. Vazio = valores da engine.
static func _pulos(v: Variant) -> Dictionary:
	var r := {}
	if typeof(v) != TYPE_DICTIONARY:
		return r
	for k in ["normal", "alto", "sombra_alto", "sombra_baixo"]:
		var p: Variant = (v as Dictionary).get(k, null)
		if typeof(p) != TYPE_DICTIONARY:
			continue
		r[k] = {"altura": clampf(float(p.get("altura", 140.0)), 10.0, 800.0),
			"ticks": clampi(int(p.get("ticks_no_ar", 50)), 10, 300),
			"avanco": clampf(float(p.get("avanco", 0.0)), 0.0, 1200.0),
			"saida": clampi(int(p.get("saida_ticks", 0)), 0, 60),   # ticks no chão (agachada) antes de sair
			"input": Formato.normalizar_input(p.get("input", {})),
			"intervalo": clampi(int(p.get("intervalo_ticks", 0)), 0, 120),
			"pins": _pins_curva(p.get("curva", null)),
			"curva": (Formato.curva_valida(p["curva"]) if typeof(p.get("curva", null)) == TYPE_ARRAY and (p["curva"] as Array).size() >= 2 else [])}
	return r


static func _lista_texto(v: Variant) -> Array:
	var r: Array = []
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			r.append(str(x).left(20))
	return r


# Config já resolvida pela Forge (padrão global ou do personagem). Vazio = a engine usa os padrões dela.
static func _config(v: Variant) -> Dictionary:
	var r := {}
	if typeof(v) != TYPE_DICTIONARY:
		return r
	var c: Dictionary = v
	if typeof(c.get("corrida", null)) == TYPE_DICTIONARY:
		r["corrida"] = {"janela": clampi(int(c["corrida"].get("janela_ticks", 15)), 1, 60), "vel": clampf(float(c["corrida"].get("velocidade_px_s", 260.0)), 0.0, 2000.0)}
	if typeof(c.get("andar", null)) == TYPE_DICTIONARY:
		r["andar"] = {"frente": clampf(float(c["andar"].get("frente_px_s", 120.0)), 0.0, 2000.0), "tras": clampf(float(c["andar"].get("tras_px_s", 90.0)), 0.0, 2000.0)}
	if typeof(c.get("backdash", null)) == TYPE_DICTIONARY:
		r["backdash"] = {"janela": clampi(int(c["backdash"].get("janela_ticks", 15)), 1, 60), "dist": clampf(float(c["backdash"].get("distancia_px", 90.0)), 0.0, 1500.0), "ticks": clampi(int(c["backdash"].get("ticks", 20)), 1, 120),
			"vel": clampf(float(c["backdash"].get("velocidade_px_s", 0.0)), 0.0, 3000.0), "altura": clampf(float(c["backdash"].get("altura_px", 0.0)), 0.0, 300.0)}
	if typeof(c.get("roll", null)) == TYPE_DICTIONARY:
		r["roll"] = {"dist": clampf(float(c["roll"].get("distancia_px", 110.0)), 0.0, 1500.0), "ticks": clampi(int(c["roll"].get("ticks", 26)), 1, 120)}
	if typeof(c.get("queda", null)) == TYPE_DICTIONARY:
		var q: Dictionary = c["queda"]
		r["queda"] = {"caido": clampi(int(q.get("caido_ticks", 36)), 1, 600), "levantando": clampi(int(q.get("levantando_ticks", 18)), 1, 600),
			"acertavel": clampi(int(q.get("acertavel_ticks", 90)), 0, 600), "parede": clampi(int(q.get("parede_ticks", 150)), 10, 900),
			"parede_vel": clampi(int(q.get("parede_vel", 0)), 0, 30000), "parede_ponto": clampi(int(q.get("parede_ponto", 0)), 0, 800), "parede_desc": clampi(int(q.get("parede_desc", 0)), 0, 30000)}
	if c.has("buffer_ticks"):
		r["buffer"] = clampi(int(c["buffer_ticks"]), 0, 30)
	if typeof(c.get("barra", null)) == TYPE_DICTIONARY:
		r["barra"] = {"ganho_fixo": clampf(float(c["barra"].get("ganho_fixo_pct", 0.0)), 0.0, 100.0)}
	return r


# Lista da movelist já pronta pela Forge (a tela de movelist usa isto). Só dados simples.
static func _movelist(v: Variant) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for e in v:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		r.append({"id": str(e.get("id", "")), "nome": str(e.get("nome", "")), "categoria": Formato.categoria(str(e.get("categoria", "normal")), e.has("custo_barra_pct")),
			"categoria_nome": str(e.get("categoria_nome", "")), "dano": float(e.get("dano", 0.0)),
			"grupo": bool(e.get("grupo", false)), "custo_pct": clampf(float(e.get("custo_barra_pct", 0.0)), 0.0, 100.0),
			"botoes": _lista_texto(e.get("botoes", null)), "quick": _lista_texto(e.get("quick", null)),
			"variantes": _lista_cmd(e.get("variantes", null)), "cadeia": _lista_cmd(e.get("cadeia", null)),
			"comando": Formato.normalizar_input(e.get("comando", {})), "comando_texto": str(e.get("comando_texto", "")),
			"versao": str(e.get("versao", "unica")), "versao_fraca": str(e.get("versao_fraca", "")), "versao_forte": str(e.get("versao_forte", ""))})
	return r


# Variações / passos de cadeia de um grupo da movelist: {id, nome, comando, comando_texto}.
static func _lista_cmd(v: Variant) -> Array:
	var r: Array = []
	if typeof(v) == TYPE_ARRAY:
		for e in v:
			if typeof(e) == TYPE_DICTIONARY:
				r.append({"id": str(e.get("id", "")), "nome": str(e.get("nome", "")), "comando": Formato.normalizar_input(e.get("comando", {})),
					"comando_texto": str(e.get("comando_texto", ""))})
	return r


# Quantas linhas de baixo para cima são totalmente transparentes (distância dos pés até a borda do PNG).
static func _vazio_embaixo(img: Image) -> int:
	for y in range(img.get_height() - 1, -1, -1):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a > 0.05:
				return img.get_height() - 1 - y
	return 0


# Sprites da mesma animação com os pés em alturas diferentes fariam o personagem "pular" entre
# os quadros. Usa-se como referência o espaço vazio mais comum da animação e cada quadro é
# deslocado para casar com ele. As boxes e a magia acompanham o sprite.
# zero = true (move com "sem_bordas"): a referência é o chão (0 linhas vazias), então cada
# quadro desce exatamente o próprio espaço transparente ("descer_y" do arquivo).
static func _nivelar_pes(frames: Array, sids: Array, vazios: Dictionary, zero: bool = false) -> void:
	if frames.size() < 2 and not zero:
		return
	var cont := {}
	for sid in sids:
		var v: int = int(vazios.get(sid, 0))
		cont[v] = int(cont.get(v, 0)) + 1
	var ref: int = 0
	var melhor: int = -1
	if not zero:
		for v in cont.keys():
			if int(cont[v]) > melhor or (int(cont[v]) == melhor and int(v) < ref):
				melhor = int(cont[v])
				ref = int(v)
	for i in range(frames.size()):
		var dy: int = int(vazios.get(sids[i], 0)) - ref
		if dy == 0:
			continue
		var fr: Dictionary = frames[i]
		fr["dy"] = dy
		for tipo in (fr["boxes"] as Dictionary).keys():
			for b in fr["boxes"][tipo]:
				b[1] = int(b[1]) + dy
		if typeof(fr["magia"]) == TYPE_DICTIONARY:
			fr["magia"]["y"] = int(fr["magia"]["y"]) + dy


# Camada da magia (Forge): linha do tempo PRÓPRIA, independente dos quadros do personagem; começa no
# tick 0 do golpe. Cada quadro: sprite (arquivo), x, y (base-centro, px a partir dos pés), ticks, ocultar.
# "cron" tem o índice do quadro para cada tick. Quadro sem sprite = a camada fica vazia naquele trecho.
const MAX_TICKS_MAGIA := 1200

const FASES_MAGIA := ["surgir", "ativa", "some", "acerto"]

# meta = o próprio golpe do arquivo: "magia_ciclo", "magia_ativa_ticks".
# Com ciclo, "ciclo" traz o índice do quadro por tick de cada fase: surgir (sem dano) → ativa (loop, causa dano,
# dura "dura" ticks) → some (ninguém tocou: toca e a magia desaparece) | acerto (tocou: toca e acaba).
static func _magia_camada(v: Variant, arquivos: Dictionary, espelha: bool, meta: Dictionary = {}, sons_arq: Dictionary = {}) -> Dictionary:
	var r := {"frames": [], "cron": [], "tem_caixas": false, "ciclo": {}}
	var fases: Array = [[], [], [], []]
	var ticks_f: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for it in v:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var sid: String = str(it.get("sprite", ""))
		var tem: bool = arquivos.has(sid)
		var mx: int = int(it.get("x", 0))
		# boxes do projétil (proj_hitbox / proj_hurtbox) deste quadro da magia
		var caixas := {}
		var bq: Variant = it.get("boxes", {})
		if typeof(bq) == TYPE_DICTIONARY:
			for tipo in (bq as Dictionary).keys():
				var lista: Array = []
				if typeof(bq[tipo]) == TYPE_ARRAY:
					for b in bq[tipo]:
						var cx: Array = _caixa(b, espelha)
						if not cx.is_empty():
							lista.append(cx)
				if not lista.is_empty():
					caixas[str(tipo)] = lista
					r["tem_caixas"] = true
		(r["frames"] as Array).append({"sprite": str(arquivos[sid]) if tem else "", "x": -mx if espelha else mx, "y": int(it.get("y", 0)),
			"ocultar": bool(it.get("ocultar_personagem", false)) and tem, "boxes": caixas,
			"sons": _sons_frame(it.get("sons", null), sons_arq)})
		ticks_f.append(clampi(int(it.get("ticks", 1)), 1, 600))
		var fi: int = maxi(FASES_MAGIA.find(str(it.get("fase", "ativa"))), 0) if typeof(it.get("fase", "ativa")) == TYPE_STRING else 1
		for k in range(clampi(int(it.get("ticks", 1)), 1, 600)):
			if (r["cron"] as Array).size() < MAX_TICKS_MAGIA:
				(r["cron"] as Array).append((r["frames"] as Array).size() - 1)
			if (fases[fi] as Array).size() < MAX_TICKS_MAGIA:
				(fases[fi] as Array).append((r["frames"] as Array).size() - 1)
	if bool(meta.get("magia_ciclo", false)):
		# A Forge manda a ordem real dos quadros de cada fase (já com as repetições desenroladas).
		var sq: Variant = meta.get("magia_fases_seq", null)
		if typeof(sq) == TYPE_DICTIONARY:
			for n in range(4):
				var lista_f: Array = []
				var seq: Variant = (sq as Dictionary).get(FASES_MAGIA[n], [])
				if typeof(seq) == TYPE_ARRAY:
					for ix in seq:
						var q: int = int(ix)
						if q >= 0 and q < ticks_f.size():
							for k in range(int(ticks_f[q])):
								if lista_f.size() < MAX_TICKS_MAGIA:
									lista_f.append(q)
				fases[n] = lista_f
		var mov: Dictionary = meta.get("magia_movimento", {}) if typeof(meta.get("magia_movimento", null)) == TYPE_DICTIONARY else {}
		var ace: Dictionary = meta.get("magia_acertos", {}) if typeof(meta.get("magia_acertos", null)) == TYPE_DICTIONARY else {}
		var sai: Array = []
		if typeof(meta.get("magia_some_se", null)) == TYPE_ARRAY:
			for s in meta["magia_some_se"]:
				if ["parede", "chao", "dono_apanha"].has(str(s)):
					sai.append(str(s))
		r["ciclo"] = {"surgir": fases[0], "ativa": fases[1], "some": fases[2], "acerto": fases[3],
			"dura": clampi(int(meta.get("magia_ativa_ticks", 60)), 1, 1800),
			"viaja": str(mov.get("modo", "fica")) == "viaja", "vx": float(mov.get("vx", 400)), "vy": float(mov.get("vy", 0)),
			"alcance": float(mov.get("alcance", 0)), "hits": clampi(int(ace.get("quantos", 1)), 1, 30),
			"intervalo": clampi(int(ace.get("intervalo_ticks", 12)), 1, 120), "some_se": sai,
			"segue": bool(meta.get("magia_segue_dono", false))}
	return r


# "deslocamentos" do Forge: lista de {k: quadros|ao_acertar|ao_bloquear, ...}.
# Distâncias em px de sprite (a engine multiplica por escala_sprite e pela direção).
static func _desloc(v: Variant, mapa: Dictionary) -> Dictionary:
	var r := {"quadros": [], "ao_acertar": {"recuo_px": 0.0, "ticks": 0}, "ao_bloquear": {"recuo_px": 0.0, "ticks": 0}}
	if typeof(v) != TYPE_ARRAY:
		return r
	for it in v:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var k: String = str(it.get("k", ""))
		if k == "quadros":
			var de: int = int(it.get("de", 0))
			var ate: int = int(it.get("ate", de))
			if de > ate:
				var t: int = de
				de = ate
				ate = t
			var dist: float = float(it.get("dist_px", 0.0))
			var dist_y: float = float(it.get("dist_y_px", 0.0))   # + = para cima
			if (dist == 0.0 and dist_y == 0.0) or not mapa.has(de) or not mapa.has(ate):
				continue
			r["quadros"].append({"de": int(mapa[de]), "ate": int(mapa[ate]), "dist_px": dist, "dist_y_px": dist_y, "se": _se(it.get("se", ""))})
		elif k == "ao_acertar" or k == "ao_bloquear":
			r[k] = {"recuo_px": maxf(float(it.get("recuo_px", 0.0)), 0.0), "ticks": maxi(int(it.get("ticks", 1)), 1)}
	return r


# Reações por situação de quem apanha: {pe, agachado, ar: {anim, sobe}}. Vazio = sem reações próprias.
static func _reacoes(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in ["pe", "agachado", "ar"]:
		var r: Variant = (v as Dictionary).get(k, null)
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var anim: String = str(r.get("anim", "")).left(60)
		var sobe: float = clampf(float(r.get("sobe", 0)), 0.0, 600.0)
		if anim != "" or sobe > 0.0:
			out[k] = {"anim": anim, "sobe": sobe}
	return out


# Tremida da câmera: {forca (px do mundo), ticks (duração), de (quadro da Forge em que começa)}. Vazio = sem tremida.
static func _tremida(v: Variant) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	return {"forca": clampf(float(v.get("forca", 8.0)), 0.0, 200.0), "ticks": clampi(int(v.get("ticks", 12)), 1, 600), "de": maxi(int(v.get("de", 0)), 0)}


# Zoom da câmera do golpe: {modo 0 in / 1 out, intens (fração: 0,3 = 30%), de, ate (quadros da engine), mantem, curva}. Vazio = sem zoom.
static func _zoom(v: Variant, mapa: Dictionary) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	var ult: int = -1
	for k in mapa.keys():
		ult = maxi(ult, int(mapa[k]))
	var de: int = int(mapa.get(int(v.get("de", 0)), 0))
	var ate_f: int = int(v.get("ate", -1))
	var ate: int = ult if ate_f < 0 else int(mapa.get(ate_f, ult))
	var saida: bool = str(v.get("modo", "in")) == "out"
	# Zoom out só desfaz o zoom in: não tem intensidade própria (sempre remove tudo, seguindo a curva).
	return {"modo": 1 if saida else 0, "intens": 1.0 if saida else clampf(float(v.get("intensidade_pct", 30.0)), 1.0, 300.0) / 100.0,
		"de": de, "ate": maxi(ate, de), "mantem": bool(v.get("mantem", false)), "curva": Formato.curva_valida(v.get("curva", null))}


# Trava de movimento: {modo "ticks"/"quadros"/"recovery", ticks, de, ate (quadros da engine; -1 = último), quebra: [golpes]}. Vazio = sem trava.
# Condições "parar/soltar se…": [{k, valor}] com os tipos conhecidos (inclui "estado": pousou, no_ar, agachado, parado).
static func _lista_parar(v: Variant) -> Array:
	var parar: Array = []
	if typeof(v) == TYPE_ARRAY:
		for c in v:
			if typeof(c) == TYPE_DICTIONARY and ["analogico_igual", "analogico_diferente", "botao_apertado", "botao_solto", "colisao", "acertou", "estado", "antes_de_pousar"].has(str(c.get("k", ""))):
				parar.append({"k": str(c["k"]), "valor": str(c.get("valor", ""))})
	return parar


static func _trava(v: Variant, mapa: Dictionary) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	var modo: String = str(v.get("modo", "recovery"))
	if not ["ticks", "quadros", "recovery", "golpe"].has(modo):
		modo = "recovery"
	var ate_f: int = int(v.get("ate", -1))
	var q: Array = []
	if typeof(v.get("quebra", null)) == TYPE_ARRAY:
		for n in v["quebra"]:
			q.append(str(n).left(60))
	return {"modo": modo, "ticks": clampi(int(v.get("ticks", 20)), 1, 600), "de": int(mapa.get(int(v.get("de", 0)), 0)),
		"ate": -1 if ate_f < 0 else int(mapa.get(ate_f, -1)), "quebra": q, "solta": _lista_parar(v.get("solta", []))}


static func _primeira_hitbox(mv: Dictionary) -> Array:
	for fr in mv["frames"]:
		if str(fr["fase"]) == "active":
			var l: Array = (fr["boxes"] as Dictionary).get("hitbox", [])
			if not l.is_empty():
				return l[0]
	return []


# Converte x/w de uma box para "frente positiva" (se a arte olha para a esquerda, espelha).
static func _caixa(b: Variant, espelha: bool) -> Array:
	if typeof(b) != TYPE_DICTIONARY:
		return []
	var x: int = int((b as Dictionary).get("x", 0))
	var y: int = int(b.get("y", 0))
	var w: int = maxi(1, int(b.get("w", 1)))
	var h: int = maxi(1, int(b.get("h", 1)))
	if espelha:
		x = -(x + w)
	return [x, y, w, h]


# "Próximo sprite se...": {se, sub, espera (ticks)}. Vazio = só pelo tempo.
static func _proximo(v: Variant) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY or not ["colisao", "acertou", "botao"].has(str(v.get("se", ""))):
		return {}
	return {"se": str(v["se"]), "sub": str(v.get("sub", "")), "espera": clampi(int(round(float(v.get("espera_ms", 0)) * 60.0 / 1000.0)), 0, 600)}


# Hits 2, 3… de um golpe com vários blocos active: cada um com o seu dano, nível, hit, propriedades e reações.
static func _hits_extra(v: Variant) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for e in v:
		if typeof(e) == TYPE_DICTIONARY and r.size() < 30:
			var nv: String = str(e.get("nivel", "mid"))
			r.append({
				"dano_pct": clampf(float(e.get("dano", 0.0)), 0.0, 100.0),
				"nivel": nv if ["mid", "low", "overhead"].has(nv) else "mid",
				"hit": Formato._hit(e.get("hit", {})) if e.has("hit") else {},
				"props": Formato._props(e.get("props", [])),
				"reacoes": _reacoes(e.get("reacoes", null)),
			})
	return r


# Condições "se" genéricas (sons, deslocamentos…). Vazio = sempre. Lista branca: valor desconhecido vira "".
const SE_OK: Array = ["acertou", "errou", "no_ar", "no_chao", "em_pe", "agachado", "adv_no_ar", "adv_agachado"]


static func _se(v: Variant) -> String:
	var s: String = str(v)
	return s if SE_OK.has(s) else ""


# Sons do frame: [{arquivo, vol (0-1), canal (sfx|voz), quando (inicio|acertar|bloqueado), corta (nao|todos|especifico|este), corta_arq}].
static func _sons_frame(v: Variant, sons_arq: Dictionary) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for s in v:
		if typeof(s) == TYPE_DICTIONARY and sons_arq.has(str(s.get("id", ""))):
			var q: String = str(s.get("quando", "inicio"))
			r.append({"arquivo": sons_arq[str(s["id"])], "vol": clampf(float(s.get("vol", 100)) / 100.0, 0.0, 1.0),
				"canal": "voz" if str(s.get("canal", "sfx")) == "voz" else "sfx",
				"quando": q if ["inicio", "acertar", "bloqueado"].has(q) else "inicio",
				"se": _se(s.get("se", "")),
				"corta": str(s.get("corta", "nao")) if ["todos", "especifico", "este"].has(str(s.get("corta", "nao"))) else "nao",
				"corta_arq": str(sons_arq.get(str(s.get("corta_id", "")), "")),
				"ini": clampi(int(s.get("ini_ms", 0)), 0, 600000), "fim": clampi(int(s.get("fim_ms", 0)), 0, 600000),
				"fi": clampi(int(s.get("fade_in_ms", 0)), 0, 60000), "fo": clampi(int(s.get("fade_out_ms", 0)), 0, 60000)})
	return r


# Repetições do move já com os índices desta lista de frames:
# [{de, ate, vezes, modo (normal|vai_e_volta), saida (fim_do_ciclo|imediata), parar: [{k, valor}]}].
static func _trechos(v: Variant, mapa: Dictionary) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for t in v:
		if typeof(t) == TYPE_DICTIONARY and mapa.has(int(t.get("de", -1))) and mapa.has(int(t.get("ate", -1))):
			var parar: Array = _lista_parar(t.get("parar_se", []))
			r.append({"de": int(mapa[int(t["de"])]), "ate": int(mapa[int(t["ate"])]), "vezes": maxi(int(t.get("vezes", 1)), 0),
				"modo": "vai_e_volta" if str(t.get("modo", "normal")) == "vai_e_volta" else "normal",
				"saida": "imediata" if str(t.get("saida", "fim_do_ciclo")) == "imediata" else "fim_do_ciclo", "parar": parar})
	return r


# Um índice de frame por tick, já com as repetições (sem olhar o analógico: "parar_se" é resolvido na hora,
# pela engine, nos moves "dinamico"). "loop" é a parte que repete para sempre (vezes 0); travar_em segura o
# último frame. Ver "Repetições e fim da animação" no EMBER_FORMAT.md e o adendo de loop e fases.
static func _linha_do_tempo(frames: Array, trechos: Array, travar: int) -> Dictionary:
	var cron: Array = []
	var estado := {"pass": {}, "dir": {}}
	var i: int = 0
	var visitas: int = 0
	while i >= 0 and i < frames.size() and visitas < 800 and cron.size() < 1200:
		visitas += 1
		var k: int = Formato.trecho_de(trechos, i)
		if k >= 0 and int(trechos[k]["vezes"]) == 0 and i == int(trechos[k]["de"]):
			# entrou num trecho infinito: um ciclo dele repete para sempre
			var t: Dictionary = trechos[k]
			var ordem: Array = range(int(t["de"]), int(t["ate"]) + 1)
			if str(t["modo"]) == "vai_e_volta":
				for j in range(int(t["ate"]) - 1, int(t["de"]), -1):
					ordem.append(j)
			var lp: Array = []
			for j in ordem:
				for q in range(int(frames[j]["ticks"])):
					lp.append(j)
			return {"cron": cron, "loop": lp}
		for q in range(int(frames[i]["ticks"])):
			cron.append(i)
		if i == travar:
			break
		i = Formato.proximo_frame(i, frames.size(), trechos, estado, false)
	return {"cron": cron, "loop": []}


# Sprites fixados nos pontos da curva do pulo: pontos [t, v, quadro (1 = primeiro)] com quadro > 0.
static func _pins_curva(v: Variant) -> Array:
	var r: Array = []
	if typeof(v) == TYPE_ARRAY:
		for p in v:
			if typeof(p) == TYPE_ARRAY and (p as Array).size() >= 3 and int(p[2]) > 0:
				r.append({"t": clampf(float(p[0]), 0.0, 1.0), "i": int(p[2]) - 1})
	r.sort_custom(func(a, b): return float(a["t"]) < float(b["t"]))
	return r


static func _move(nome: String, m: Dictionary, arquivos: Dictionary, tamanhos: Dictionary, espelha: bool, vazios: Dictionary, sons_arq: Dictionary = {}) -> Dictionary:
	var frames: Array = []
	var cron: Array = []         # um índice de frame por tick
	var sprites_ticks: Array = []
	var sids: Array = []
	var offsets: Array = []   # Vector2i por quadro: ajuste manual de centro (Forge: "Alinhar quadro"), já na convenção da engine
	var mapa := {}               # índice do frame no arquivo -> índice nesta lista
	var lista: Variant = m.get("frames", [])
	if typeof(lista) == TYPE_ARRAY:
		for pos_fr in range((lista as Array).size()):
			var fr: Variant = lista[pos_fr]
			if typeof(fr) != TYPE_DICTIONARY:
				continue
			var cam: Dictionary = fr.get("camadas", {}) if typeof(fr.get("camadas", {})) == TYPE_DICTIONARY else {}
			var pers: Dictionary = cam.get("personagem", {}) if typeof(cam.get("personagem", {})) == TYPE_DICTIONARY else {}
			var sid: String = str(pers.get("sprite", ""))
			if not arquivos.has(sid):
				continue
			var tam: Vector2i = tamanhos[sid]
			var ticks: int = clampi(int(fr.get("ticks", 1)), 1, 120)
			var boxes := {}
			var bx: Dictionary = cam.get("boxes", {}) if typeof(cam.get("boxes", {})) == TYPE_DICTIONARY else {}
			for tipo in bx.keys():
				var out: Array = []
				if typeof(bx[tipo]) == TYPE_ARRAY:
					for b in bx[tipo]:
						var cx: Array = _caixa(b, espelha)
						if not cx.is_empty():
							out.append(cx)
				boxes[str(tipo)] = out
			var magia: Variant = null
			var mg: Variant = cam.get("magia", null)
			if typeof(mg) == TYPE_DICTIONARY and arquivos.has(str((mg as Dictionary).get("sprite", ""))):
				var mx: int = int(mg.get("x", 0))
				magia = {"sprite": arquivos[str(mg["sprite"])], "x": -mx if espelha else mx, "y": int(mg.get("y", 0)),
					"ocultar": bool(mg.get("ocultar_personagem", false))}
			var tags: Array = []
			var lista_tags: Variant = fr.get("tags", [])
			if typeof(lista_tags) == TYPE_ARRAY:
				for t in lista_tags:
					if typeof(t) == TYPE_DICTIONARY:
						tags.append({"k": str(t.get("k", "")), "modo": "fica" if str(t.get("modo", "atravessa")) == "fica" else "atravessa",
							"vx": float(t.get("vx", 0)), "vy": float(t.get("vy", 0)), "alcance": float(t.get("alcance", 0)),
							"dur_ticks": clampi(int(t.get("dur_ticks", 90)), 1, 600)})
			var idx: int = frames.size()
			mapa[int(fr.get("i", pos_fr))] = idx
			sids.append(sid)
			var of: Variant = fr.get("offset", null)
			var off_x: int = 0
			var off_y: int = 0
			if typeof(of) == TYPE_DICTIONARY:
				off_x = clampi(int((of as Dictionary).get("x", 0)), -2000, 2000)
				off_y = clampi(int((of as Dictionary).get("y", 0)), -2000, 2000)
			offsets.append(Vector2i(-off_x if espelha else off_x, off_y))
			frames.append({"i": idx, "dy": 0, "dx": 0, "sprite": arquivos[sid], "w": tam.x, "h": tam.y, "ticks": ticks, "fase": ("caido" if str(fr.get("fase", "")) == "acertavel" else str(fr.get("fase", ""))), "imune": bool(fr.get("imune", false)), "acertavel_ticks": clampi(int(fr.get("acertavel_ticks", 0)), 0, 900), "fi": int(fr.get("i", idx)), "acertavel": (bool(fr.get("acertavel", false)) or str(fr.get("fase", "")) == "acertavel"), "impacto": bool(fr.get("impacto_parede", false)),
				"boxes": boxes, "magia": magia, "tags": tags, "proximo": _proximo(fr.get("proximo", null)),
				"sons": _sons_frame(fr.get("sons", null), sons_arq)})
			for k in range(ticks):
				if cron.size() < MAX_TICKS:
					cron.append(idx)
					sprites_ticks.append(arquivos[sid])
	# Cada bloco "active" SEPARADO por startup/recovery é um hit: numera ("run") os quadros active (0, 1, 2…).
	var run_n: int = -1
	var ant_ativo: bool = false
	for fr2 in frames:
		var ativo: bool = str(fr2["fase"]) == "active"
		if ativo and not ant_ativo:
			run_n += 1
		fr2["run"] = run_n if ativo else -1
		ant_ativo = ativo
	var tipo_m: String = str(m.get("tipo", "Basicos"))
	var no_ar: bool = false
	if typeof(m.get("condicoes", [])) == TYPE_ARRAY:
		for c0 in m.get("condicoes", []):
			if typeof(c0) == TYPE_DICTIONARY and str(c0.get("k", "")) == "no_ar":
				no_ar = true
	# "sem_bordas" (Forge, por move): true = ignora a parte transparente da folha (pé no chão em
	# cada quadro); false = usa a folha inteira, sem nivelar. Ausente = regra antiga (por nome/tipo).
	var sem_bordas: bool = false
	if m.has("sem_bordas"):
		sem_bordas = bool(m["sem_bordas"])
		if sem_bordas:
			_nivelar_pes(frames, sids, vazios, true)
	elif NIVELA_PES.has(nome) or ((tipo_m == "Padrao" or tipo_m == "Golpes") and not no_ar):
		_nivelar_pes(frames, sids, vazios)
	# Ajuste de centro por quadro: move o sprite, as boxes e a magia juntos (como uma camada). Vem depois de
	# nivelar os pés, que mexe no "dy" por conta própria.
	for i in range(mini(frames.size(), offsets.size())):
		var o: Vector2i = offsets[i]
		if o == Vector2i.ZERO:
			continue
		var fq: Dictionary = frames[i]
		fq["dx"] = o.x
		fq["dy"] = int(fq["dy"]) + o.y
		for tipo in (fq["boxes"] as Dictionary).keys():
			if tipo == "pushbox" or tipo == "proxguard":
				continue   # caixas "do corpo" (física/sensor) não acompanham o alinhamento do desenho
			for b in fq["boxes"][tipo]:
				b[0] = int(b[0]) + o.x
				b[1] = int(b[1]) + o.y
		if typeof(fq["magia"]) == TYPE_DICTIONARY:
			fq["magia"]["x"] = int(fq["magia"]["x"]) + o.x
			fq["magia"]["y"] = int(fq["magia"]["y"]) + o.y
	var nivel: String = str(m.get("nivel", "mid"))
	if not ["mid", "low", "overhead"].has(nivel):
		nivel = "mid"
	var conds: Array = []
	var lista_conds: Variant = m.get("condicoes", [])
	if typeof(lista_conds) == TYPE_ARRAY:
		for c in lista_conds:
			if typeof(c) == TYPE_DICTIONARY and ["no_ar", "no_chao", "em_pe", "agachado", "depois_de", "depois_de_acertar", "distancia"].has(str(c.get("k", ""))):
				conds.append({"k": str(c["k"]), "golpe": str(c.get("golpe", "")), "de": maxi(int(c.get("de", 0)), 0),
					"ate": int(c.get("ate", -1)), "apos_ticks": maxi(int(c.get("apos_ticks", 0)), 0)})
	var der: Dictionary = {"startup": 0, "active": 0, "recovery": 0}
	if typeof(m.get("derivado_60fps", null)) == TYPE_DICTIONARY:
		for k in der.keys():
			der[k] = clampi(int((m["derivado_60fps"] as Dictionary).get(k, 0)), 0, 200)
	var anc: Variant = null
	if typeof(m.get("ancora", null)) == TYPE_DICTIONARY:
		var ax: int = int(m["ancora"].get("x", 0))
		anc = {"x": -ax if espelha else ax, "y": int(m["ancora"].get("y", 0))}
	var solta: int = -1
	for fr2 in frames:
		for t2 in fr2["tags"]:
			if solta < 0 and str(t2["k"]) == "solta":
				solta = int(fr2["i"])
	# Repetições (trechos), travar_em e loop infinito. Sem esses campos: padrão do formato (EM_CICLO).
	var loop_tudo: bool = bool(m.get("loop_tudo", false))
	var tem_rep: bool = m.has("trechos") or m.has("travar_em") or m.has("repeticao") or loop_tudo
	var trechos: Array = _trechos(m.get("trechos", []), mapa)
	var dinamico: bool = false
	for tr in trechos:
		if not (tr["parar"] as Array).is_empty():
			dinamico = true
	for fr2 in frames:
		if not (fr2.get("proximo", {}) as Dictionary).is_empty():
			dinamico = true
	var nao_quebra: Array = []
	if typeof(m.get("nao_quebra", [])) == TYPE_ARRAY:
		for nq in m.get("nao_quebra", []):
			nao_quebra.append(str(nq))
	var linha: Dictionary = {"cron": cron, "loop": []}
	if tem_rep:
		linha = _linha_do_tempo(frames, trechos, -1 if loop_tudo else int(mapa.get(int(m.get("travar_em", -1)), -1)))
		if loop_tudo and (linha["loop"] as Array).is_empty() and not (linha["cron"] as Array).is_empty():
			# "Repete tudo": a animação inteira (com as repetições de dentro) volta ao começo para sempre.
			linha = {"cron": [], "loop": linha["cron"]}
	var props: Array = Formato._props(m.get("props", []))
	# Legado: tempos numéricos de arquivos antigos (a Forge nova não tem mais essa tela; as fases por sprite têm prioridade).
	var tempos: Dictionary = {}
	if typeof(m.get("tempos", null)) == TYPE_DICTIONARY:
		for kt in ["caido", "acertavel", "levantando"]:
			if (m["tempos"] as Dictionary).has(kt):
				tempos[kt] = clampi(int(m["tempos"][kt]), 0, 900)
	var dano: float = clampf(float(m.get("dano", -1.0)), -1.0, 100.0)
	return {
		"solta": solta,
		"tipo": tipo_m,
		"retoma": clampi(int(m.get("retoma_sprite", 0)), 0, 999) - 1,   # -1 = recomeça do zero
		"loop": EM_CICLO.has(nome) and not tem_rep,
		"ticks_total": cron.size(),
		"frames": frames,
		"cron": linha["cron"],
		"cron_loop": linha["loop"],
		"usa_trechos": tem_rep,
		"loop_tudo": loop_tudo,
		"trava": str(m.get("repeticao", "")) == "trava" or m.has("travar_em"),
		"trava_solta": _lista_parar(m.get("trava_solta", [])),   # ao fim, fica no último quadro (golpe no ar: até pousar)
		"trechos": trechos,
		"dinamico": dinamico,           # tem "parar_se": a engine anda frame a frame (cursor)
		"fases": bool(m.get("fases", false)),
		"nome": str(m.get("nome", "")),
		"categoria": Formato.categoria(str(m.get("categoria", "normal")), m.has("custo_barra_pct")),
		"grupo": str(m.get("grupo", "")).left(60),
		"cadeia_do_grupo": bool(m.get("cadeia_do_grupo", false)),
		"custo_pct": clampf(float(m.get("custo_barra_pct", 0.0)), 0.0, 100.0),
		"custo_so_acerto": bool(m.get("gasta_so_ao_acertar", false)),
		"uma_tentativa": bool(m.get("uma_tentativa", false)),
		"barra_enche": bool(m.get("barra_enche", false)),
		"vida_max": clampf(float(m.get("vida_max_pct", 100.0)), 1.0, 100.0),
		"zoom": _zoom(m.get("zoom", null), mapa),
		"trava_mov": _trava(m.get("trava_mov", null), mapa),
		"versao": str(m.get("versao", "unica")),
		"versao_fraca": str(m.get("versao_fraca", "")),
		"versao_forte": str(m.get("versao_forte", "")),
		"nao_quebra": nao_quebra,
		"input": Formato.normalizar_input(m.get("input", {})),
		"quick": Formato._quick(m.get("quick", {})),
		"props": props,
		"tempos": tempos,
		"tremida": _tremida(m.get("tremida", null)),
		"reacoes": _reacoes(m.get("reacoes", null)),
		"termina": str(m.get("termina", "")) if ["frente", "costas"].has(str(m.get("termina", ""))) else "",
		"hit": Formato._hit(m.get("hit", {})),
		"hits_extra": _hits_extra(m.get("hits_extra", null)),
		"dano": dano,
		"sprites_ticks": sprites_ticks,
		"nivel": nivel,
		"condicoes": conds,
		"derivado": der,
		"magia": bool(m.get("magia", false)),
		"ancora": anc,
		"magia_cam": _magia_camada(m.get("magia_camada", null), arquivos, espelha, m, sons_arq),
		# quadro do golpe em que a magia começa e em que passa a causar dano (índices já da engine)
		"magia_ini": int(mapa.get(int(m.get("magia_inicio_quadro", 0)), 0)),
		"magia_dano": int(mapa.get(int(m.get("magia_dano_quadro", m.get("magia_inicio_quadro", 0))), 0)),
		"sem_bordas": sem_bordas,
		"desloc": _desloc(m.get("deslocamentos", []), mapa),
	}
