extends RefCounted

# Valida e completa o personagem.json. Não depende de cena nem de nó.
# Campos que faltam recebem o padrão, então arquivos antigos continuam funcionando.

const VERSAO := 2
const BOTOES := ["LP", "LK", "SP", "SK", "BO"]
const MAX_QUADROS := 220

# Nomes que mudaram: arquivos antigos (.ember, personagem.json, configurações) são lidos com os nomes novos.
const NOMES_ANTIGOS := {
	"\"low_punch\"": "\"light_punch\"", "\"low_kick\"": "\"light_kick\"",
	"\"high_punch\"": "\"strong_punch\"", "\"high_kick\"": "\"strong_kick\"",
	"\"HP\"": "\"SP\"", "\"HK\"": "\"SK\"",
	"\"rebatido_parede\"": "\"arremessado_parede\"", "\"caindo_imposing\"": "\"caindo_indefeso\"",
}


static func migrar_texto(texto: String) -> String:
	var t: String = texto
	for k in NOMES_ANTIGOS.keys():
		if t.find(str(k)) >= 0:
			t = t.replace(str(k), str(NOMES_ANTIGOS[k]))
	return t
const ALTURA_PADRAO: int = 120

# Animações do personagem (cada uma é uma lista de arquivos de sprite).
# Os golpes têm os próprios quadros, dentro de cada golpe.
const SLOTS := [
	"parado", "andando", "pulando", "defendendo", "bloqueio", "parry",
	"guarda_quebrada", "esquiva", "golpeado_alto", "golpeado_medio",
	"golpeado_baixo", "rasteira", "caido", "levantando", "ko", "vitoria", "derrota",
]
const ROTULOS_SLOT := {
	"parado": "Parado", "andando": "Andando", "pulando": "Pulando",
	"defendendo": "Defendendo", "bloqueio": "Defendeu um golpe",
	"parry": "Just defense (parry)", "guarda_quebrada": "Guarda quebrada",
	"esquiva": "Esquiva", "golpeado_alto": "Apanhando (alto)",
	"golpeado_medio": "Apanhando (meio)", "golpeado_baixo": "Apanhando (baixo)",
	"rasteira": "Caindo de rasteira", "caido": "Caído", "levantando": "Levantando",
	"ko": "K.O.", "vitoria": "Vitória", "derrota": "Derrota",
}
# Animações que repetem em ciclo. As outras acompanham a duração do estado.
const SLOTS_EM_CICLO := ["parado", "andando", "pulando", "defendendo"]
const FRAMES_POR_SPRITE_CICLO: int = 8

# Golpes que todo personagem tem. Só os quadros e o som deles podem ser trocados.
# Blocos de comportamento do golpe (estilo Pocket Code). Cada bloco: [parâmetro, padrão, mín, máx, passo].
# "quadro" é o frame do golpe em que o bloco acontece (0 = começo).
const BLOCOS_MAX := 24
const BLOCOS_SPEC := {
	"mover": [["quadro", 0, 0, 199, 1], ["vx", 250, -600, 600, 25], ["frames", 10, 1, 120, 1]],
	"pular": [["quadro", 0, 0, 199, 1], ["vy", 600, 50, 1500, 50]],
	"parar": [["quadro", 0, 0, 199, 1]],
	"projetil": [["quadro", 8, 0, 199, 1], ["ox", 40, -100, 300, 10], ["oy", -70, -200, 0, 10], ["vx", 320, -900, 900, 20],
		["w", 30, 5, 200, 5], ["h", 30, 5, 200, 5], ["dano", 60, 0, 999, 10], ["forca", 1, 1, 3, 1], ["vida", 90, 10, 600, 10]],
	"comecar_de": [],
	"ao_fim": [["vy", 600, 50, 1500, 50]],
}
const BLOCOS_ROTULOS := {
	"mover": "Mover", "pular": "Subir / pular", "parar": "Parar de mover", "projetil": "Lancar magia",
	"comecar_de": "So comeca depois do golpe", "ao_fim": "Quando o golpe terminar",
}
const BLOCOS_PARAM_ROTULOS := {
	"quadro": "No frame", "vx": "Velocidade (px/s)", "frames": "Duracao (frames)", "vy": "Impulso",
	"ox": "Posicao X", "oy": "Posicao Y", "w": "Largura", "h": "Altura", "dano": "Dano", "forca": "Forca", "vida": "Duracao (frames)",
}
const MAX_SONS_QUADROS := 32
const QUANDOS := ["acertar", "sempre"]
const ACOES_FIM := ["ir_para", "subir"]

const BASE := {
	"LP": {"nome": "Light Punch", "forca": 1, "startup": 5, "active": 3, "recovery": 8, "dano": 40,
		"blowoff": false, "hitbox": {"x": 30, "y": -100, "w": 40, "h": 30}},
	"LK": {"nome": "Light Kick", "forca": 1, "startup": 6, "active": 3, "recovery": 10, "dano": 40,
		"blowoff": false, "hitbox": {"x": 25, "y": -50, "w": 50, "h": 30}},
	"SP": {"nome": "Strong Punch", "forca": 2, "startup": 10, "active": 4, "recovery": 18, "dano": 90,
		"blowoff": false, "hitbox": {"x": 30, "y": -105, "w": 60, "h": 35}},
	"SK": {"nome": "Strong Kick", "forca": 3, "startup": 14, "active": 4, "recovery": 24, "dano": 110,
		"blowoff": false, "hitbox": {"x": 30, "y": -60, "w": 70, "h": 40}},
	"BO": {"nome": "Blow Off", "forca": 3, "startup": 12, "active": 4, "recovery": 26, "dano": 100,
		"blowoff": true, "hitbox": {"x": 20, "y": -100, "w": 70, "h": 60}},
}
const CARGAS := ["", "tras", "baixo"]
const MAX_GOLPES := 40


static func padrao_golpe() -> Dictionary:
	return {
		"nome": "Golpe novo",
		"botao": "LP",
		"carga": "",
		"carga_seg": 0.5,
		"forca": 1,
		"startup": 6,
		"active": 3,
		"recovery": 10,
		"dano": 50,
		"custo": 0,
		"energia_ganha": 0,
		"antichao": false,
		"blowoff": false,
		"so_ar": false,
		"hitbox": {"x": 30, "y": -100, "w": 40, "h": 30},
		"base": false,
		"nivel": "mid",
		"comando": "",
		"condicoes": [],
		"input": {},
		"quick": {},
		"props": [],
		"hit": {},
		"dano_pct": -1.0,
		"categoria": "normal",
		"versao": "unica",
		"versao_fraca": "",
		"versao_forte": "",
		"forge_move": "",
		"sprite_impacto": -1,
		"sons_quadros": [],
		"blocos": [],
		"frames": [],
		"sons": {"uso": ""},
		"efeitos": {
			"acerto": {"frames": [], "som": ""},
			"bloqueio": {"frames": [], "som": ""}
		}
	}


# ---------- Dados que vêm do .ember (Forge v2) ----------

const BOTOES_INPUT := ["", "LP", "LK", "SP", "SK", "BO", "ESQ"]
const BOTOES_QUICK := ["QP", "QK"]
const DIRS_CHARGE := [1, 2, 3, 4, 6, 7, 8, 9]
# Do mais fraco ao mais forte. Arquivos antigos usavam padrao / comando / super_move / especial / super_especial.
const CATEGORIAS := ["normal", "comando", "especial", "super", "max", "final"]
const CATEGORIAS_LEGADO := {"padrao": "normal", "comando": "comando", "super_move": "especial", "especial": "super", "super_especial": "max"}


# Categoria válida. novo=false: o arquivo é antigo e os nomes seguem a lista antiga.
static func categoria(c: String, novo: bool) -> String:
	if novo:
		return c if CATEGORIAS.has(c) else "normal"
	return str(CATEGORIAS_LEGADO.get(c, "normal"))


# Curva de intensidade [[t, v], ...] (t e v de 0 a 1), ordenada por t. Inválida = montanha padrão.
static func curva_valida(v: Variant) -> Array:
	var r: Array = []
	if typeof(v) == TYPE_ARRAY:
		for p in v:
			if typeof(p) == TYPE_ARRAY and (p as Array).size() >= 2:
				r.append([clampf(float(p[0]), 0.0, 1.0), clampf(float(p[1]), 0.0, 1.0)])
	if r.size() < 2:
		return [[0.0, 0.0], [0.5, 1.0], [1.0, 0.0]]
	r.sort_custom(func(a, b): return a[0] < b[0])
	return r


# Valor da curva em u (0 a 1): passa por todos os pontos e só fica "chata" (inclinação zero) no topo ou no
# fundo de uma montanha. Entre dois pontos que sobem (ou descem) a curva continua subindo (ou descendo):
# nenhum ponto vira patamar. Interpolação cúbica de Hermite com inclinações monótonas (estilo PCHIP).
static func _inclinacao(curva: Array, i: int) -> float:
	var n: int = curva.size()
	var d_ant: float = INF
	var d_prox: float = INF
	if i > 0:
		var h: float = float(curva[i][0]) - float(curva[i - 1][0])
		d_ant = (float(curva[i][1]) - float(curva[i - 1][1])) / h if h > 0.00001 else 0.0
	if i < n - 1:
		var h2: float = float(curva[i + 1][0]) - float(curva[i][0])
		d_prox = (float(curva[i + 1][1]) - float(curva[i][1])) / h2 if h2 > 0.00001 else 0.0
	if d_ant == INF:
		return d_prox
	if d_prox == INF:
		return d_ant
	if d_ant * d_prox <= 0.0:
		return 0.0
	return 2.0 * d_ant * d_prox / (d_ant + d_prox)


static func curva_valor(curva: Array, u: float) -> float:
	if curva.is_empty():
		return 0.0
	if u <= float(curva[0][0]):
		return float(curva[0][1])
	for i in range(1, curva.size()):
		var t1: float = float(curva[i][0])
		if u <= t1:
			var t0: float = float(curva[i - 1][0])
			var h: float = t1 - t0
			if h <= 0.00001:
				return float(curva[i][1])
			var k: float = clampf((u - t0) / h, 0.0, 1.0)
			var y0: float = float(curva[i - 1][1])
			var y1: float = float(curva[i][1])
			var m0: float = _inclinacao(curva, i - 1) * h
			var m1: float = _inclinacao(curva, i) * h
			var k2: float = k * k
			var k3: float = k2 * k
			return (2.0 * k3 - 3.0 * k2 + 1.0) * y0 + (k3 - 2.0 * k2 + k) * m0 + (-2.0 * k3 + 3.0 * k2) * y1 + (k3 - k2) * m1
	return float(curva[curva.size() - 1][1])

const VERSOES := ["unica", "fraca", "forte"]
const PROPS_VALIDAS := ["wall", "ricochete", "stun", "imposing", "no_recovery", "queda"]
# Animações que a Forge deixa escolher como "hit" de quem cai.
const ANIMS_HIT := ["hit_overhead", "hit_mid", "hit_low", "caindo_frente", "caindo_tras", "caindo_indefeso", "caindo_rolando", "arremessado_parede", "rebatido", "stun"]


# Comando de um move: {seq: [1-9], botao, janela (ticks), tol (ticks)}. Vazio = a engine decide.
static func normalizar_input(v) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	var seq: Array = []
	var bruto = v.get("seq", [])
	if typeof(bruto) == TYPE_ARRAY:
		for d in bruto:
			var n: int = int(d)
			if n >= 1 and n <= 9 and seq.size() < 8:
				seq.append(n)
	var botao: String = str(v.get("botao", ""))
	if not BOTOES_INPUT.has(botao):
		botao = ""
	# Charge: segurar uma direção por "tempo" ticks e soltar para outra (a seq é ignorada).
	var charge: Dictionary = {}
	var ch: Variant = v.get("charge", null)
	if typeof(ch) == TYPE_DICTIONARY:
		var segurar: int = int(ch.get("segurar", 0))
		var soltar: int = int(ch.get("soltar", 0))
		if DIRS_CHARGE.has(segurar) and DIRS_CHARGE.has(soltar):
			var tempo: int = int(ch["tempo"]) if ch.has("tempo") else (int(ch["tempo_ticks"]) if ch.has("tempo_ticks") else int(round(float(ch.get("tempo_ms", 0)) * 0.06)))
			charge = {"segurar": segurar, "soltar": soltar, "tempo": clampi(tempo, 1, 600)}
			seq = []
	if seq.is_empty() and botao == "" and charge.is_empty():
		return {}
	var r := {"seq": seq, "botao": botao,
		"janela": clampi(int(v.get("janela", v.get("janela_ticks", 24))), 1, 120),
		"tol": clampi(int(v.get("tol", v.get("tolerancia_ticks", 6))), 0, 30)}
	if not charge.is_empty():
		r["charge"] = charge
	return r


# Quick do golpe: {botao: QP|QK, corta: startup|recovery, pulse: % da barra}.
static func _quick(v) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY or not BOTOES_QUICK.has(str(v.get("botao", ""))):
		return {}
	return {"botao": str(v["botao"]), "corta": "recovery" if str(v.get("corta", "startup")) == "recovery" else "startup",
		"pulse": clampf(float(v.get("pulse", 0.0)), 0.0, 100.0)}


# Propriedades do golpe: [{k, estagio}].
static func _props(v) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for p in v:
		if typeof(p) == TYPE_DICTIONARY and PROPS_VALIDAS.has(str(p.get("k", ""))):
			var lev: String = str(p.get("levantar", ""))
			var ah: String = str(p.get("anim_hit", ""))
			r.append({"k": str(p["k"]), "estagio": "tras" if str(p.get("estagio", "frente")) == "tras" else "frente",
				"levantar": lev if ["frente", "costas"].has(lev) else "",
				"anim_hit": ah if ANIMS_HIT.has(ah) else ""})
	return r


# Bloco Hit: {dx, dy, tempo (ticks)}. Vazio = padrões da engine.
static func _hit(v) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY or (v as Dictionary).is_empty():
		return {}
	return {"dx": clampf(float(v.get("dx", 0.0)), -600.0, 600.0), "dy": clampf(float(v.get("dy", 0.0)), -300.0, 600.0),
		"tempo": clampi(int(v.get("tempo", v.get("tempo_ticks", 16))), 1, 300)}


# ---------- Trechos (repetições) da animação ----------

# Índice, em "trechos", do trecho que contém o frame i (-1 = nenhum).
static func trecho_de(trechos: Array, i: int) -> int:
	for k in range(trechos.size()):
		if i >= int(trechos[k]["de"]) and i <= int(trechos[k]["ate"]):
			return k
	return -1


# Próximo frame depois de terminar os ticks do frame i (-1 = fim da animação). "estado" guarda as
# passadas e a direção de cada trecho ({"pass": {}, "dir": {}}) e zera quando o move começa.
# parar = alguma condição "parar_se" verdadeira; forcar = sair do loop na hora (nao_quebra, troca de estado).
static func proximo_frame(i: int, n: int, trechos: Array, estado: Dictionary, parar: bool, forcar: bool = false) -> int:
	var k: int = trecho_de(trechos, i)
	if k < 0:
		return i + 1 if i + 1 < n else -1
	var t: Dictionary = trechos[k]
	var de: int = int(t["de"])
	var ate: int = int(t["ate"])
	var vezes: int = int(t["vezes"])
	var saida: int = ate + 1 if ate + 1 < n else -1
	if forcar or (parar and str(t["saida"]) == "imediata"):
		estado["dir"][k] = 1
		return saida
	var passadas: Dictionary = estado["pass"]
	var dirs: Dictionary = estado["dir"]
	if str(t["modo"]) == "vai_e_volta" and ate > de:
		if int(dirs.get(k, 1)) == 1:
			if i < ate:
				return i + 1
			if parar:
				return saida
			dirs[k] = -1
			return i - 1
		if i > de:
			return i - 1
		passadas[k] = int(passadas.get(k, 0)) + 1
		dirs[k] = 1
		if parar or (vezes > 0 and int(passadas[k]) >= vezes):
			return saida
		return i + 1
	if i < ate:
		return i + 1
	passadas[k] = int(passadas.get(k, 0)) + 1
	if parar or (vezes > 0 and int(passadas[k]) >= vezes):
		return saida
	return de


# Golpe fixo de um botão (LP, LK, SP, SK ou BO).
static func golpe_base(botao: String) -> Dictionary:
	if not BASE.has(botao):
		return padrao_golpe()
	var g: Dictionary = padrao_golpe()
	var b: Dictionary = BASE[botao]
	for k in b.keys():
		g[k] = (b[k] as Dictionary).duplicate(true) if typeof(b[k]) == TYPE_DICTIONARY else b[k]
	g["botao"] = botao
	g["base"] = true
	return normalizar_golpe(g)


static func normalizar_golpe(g_in: Dictionary) -> Dictionary:
	var g: Dictionary = g_in
	if str(g.get("botao", "")) == "CD":
		g = g_in.duplicate()
		g["botao"] = "BO"
	var r := padrao_golpe()
	for chave in r.keys():
		if g.has(chave):
			r[chave] = g[chave]
	# Extras que vêm da Forge (não fazem parte do padrão): sem isto eram descartados aqui.
	for ch in ["uma_tentativa", "custo_so_acerto", "barra_enche"]:
		if g.has(ch):
			r[ch] = bool(g[ch])
	if g.has("grupo"):
		r["grupo"] = str(g["grupo"])
	if g.has("vida_max"):
		r["vida_max"] = clampf(float(g["vida_max"]), 1.0, 100.0)
	if g.has("zoom") and typeof(g["zoom"]) == TYPE_DICTIONARY:
		r["zoom"] = g["zoom"]
	# Reações por situação e hits 2, 3… (cada um com dano/nível/hit/props/reações próprios): também eram descartados aqui.
	if g.has("reacoes") and typeof(g["reacoes"]) == TYPE_DICTIONARY:
		r["reacoes"] = g["reacoes"]
	if g.has("hits_extra") and typeof(g["hits_extra"]) == TYPE_ARRAY:
		r["hits_extra"] = g["hits_extra"]

	r["nome"] = str(r["nome"]).strip_edges().left(40)
	if r["nome"] == "":
		r["nome"] = "Sem nome"
	if not BOTOES.has(r["botao"]):
		r["botao"] = "LP"
	if not CARGAS.has(r["carga"]):
		r["carga"] = ""
	r["carga_seg"] = clampf(float(r["carga_seg"]), 0.0, 2.0)
	r["forca"] = clampi(int(r["forca"]), 1, 3)
	r["startup"] = clampi(int(r["startup"]), 0, 60)
	r["active"] = clampi(int(r["active"]), 1, 60)
	r["recovery"] = clampi(int(r["recovery"]), 0, 90)
	r["dano"] = clampi(int(r["dano"]), 0, 999)
	r["custo"] = clampi(int(r["custo"]), 0, 300)
	r["energia_ganha"] = clampi(int(r["energia_ganha"]), 0, 300)
	r["antichao"] = bool(r["antichao"])
	r["blowoff"] = bool(r["blowoff"])
	r["so_ar"] = bool(r["so_ar"])
	r["base"] = bool(r["base"])
	r["nivel"] = str(r["nivel"]) if ["mid", "low", "overhead"].has(str(r["nivel"])) else "mid"
	r["comando"] = str(r["comando"]).left(12)
	r["forge_move"] = str(r["forge_move"]).left(40)
	var conds: Array = []
	if typeof(r["condicoes"]) == TYPE_ARRAY:
		for c in r["condicoes"]:
			if typeof(c) == TYPE_DICTIONARY and ["no_ar", "no_chao", "em_pe", "agachado", "depois_de", "depois_de_acertar", "distancia"].has(str(c.get("k", ""))):
				conds.append({"k": str(c["k"]), "golpe": str(c.get("golpe", "")), "de": maxi(int(c.get("de", 0)), 0),
					"ate": int(c.get("ate", -1)), "apos_ticks": maxi(int(c.get("apos_ticks", 0)), 0)})
	r["condicoes"] = conds
	r["input"] = normalizar_input(r["input"])
	r["quick"] = _quick(r["quick"])
	r["props"] = _props(r["props"])
	r["hit"] = _hit(r["hit"])
	r["dano_pct"] = clampf(float(r["dano_pct"]), -1.0, 100.0)
	r["categoria"] = categoria(str(r["categoria"]), true)
	r["versao"] = str(r["versao"]) if VERSOES.has(str(r["versao"])) else "unica"
	r["versao_fraca"] = str(r["versao_fraca"]).left(60)
	r["versao_forte"] = str(r["versao_forte"]).left(60)
	r["sprite_impacto"] = clampi(int(r["sprite_impacto"]), -1, MAX_QUADROS)

	var hb = r["hitbox"] if typeof(r["hitbox"]) == TYPE_DICTIONARY else {}
	r["hitbox"] = {
		"x": clampi(int(hb.get("x", 30)), -200, 200),
		"y": clampi(int(hb.get("y", -100)), -200, 0),
		"w": clampi(int(hb.get("w", 40)), 1, 300),
		"h": clampi(int(hb.get("h", 30)), 1, 300)
	}

	r["frames"] = _lista_texto(r["frames"]).slice(0, MAX_QUADROS)
	r["sons_quadros"] = _sons_quadros(r["sons_quadros"])
	r["blocos"] = _blocos(r["blocos"])

	var sons = r["sons"] if typeof(r["sons"]) == TYPE_DICTIONARY else {}
	r["sons"] = {"uso": str(sons.get("uso", ""))}
	var sons_ant: Dictionary = r["sons"]
	if str(sons_ant.get("uso", "")) != "" and (r["sons_quadros"] as Array).is_empty():
		(r["sons_quadros"] as Array).append({"quadro": 0, "arquivo": str(sons_ant["uso"])})
		sons_ant["uso"] = ""

	var efeitos = r["efeitos"] if typeof(r["efeitos"]) == TYPE_DICTIONARY else {}
	r["efeitos"] = {
		"acerto": _efeito(efeitos.get("acerto", {})),
		"bloqueio": _efeito(efeitos.get("bloqueio", {}))
	}
	return r


# Valida um personagem já lido do JSON. Devolve {ok, erro, personagem}.
static func normalizar(dados) -> Dictionary:
	if typeof(dados) != TYPE_DICTIONARY:
		return _erro("O arquivo não é um objeto JSON.")
	if int(dados.get("formato", 1)) > VERSAO:
		return _erro("Este personagem é de uma versão mais nova da engine.")
	if typeof(dados.get("golpes", null)) != TYPE_ARRAY:
		return _erro("Falta a lista 'golpes'.")

	var lista: Array = dados["golpes"]
	if lista.size() > MAX_GOLPES:
		return _erro("Máximo de %d golpes." % MAX_GOLPES)

	var golpes := []
	for g in lista:
		if typeof(g) != TYPE_DICTIONARY:
			return _erro("Há um golpe que não é objeto.")
		golpes.append(normalizar_golpe(g))

	if int(dados.get("formato", 1)) < 2:
		_marcar_base(golpes)

	var nome := str(dados.get("nome", "Sem nome")).strip_edges().left(40)
	if nome == "":
		nome = "Sem nome"
	var magias = dados.get("magias", [])
	if typeof(magias) != TYPE_ARRAY:
		magias = []

	return {
		"ok": true,
		"erro": "",
		"personagem": {
			"formato": VERSAO,
			"id": sanitizar_id(str(dados.get("id", nome))),
			"nome": nome,
			"altura_px": clampi(int(dados.get("altura_px", ALTURA_PADRAO)), 40, 600),
			"olhando": "esquerda" if str(dados.get("olhando", "direita")) == "esquerda" else "direita",
			"arte_selecao": str(dados.get("arte_selecao", "")),
			"arte_card": str(dados.get("arte_card", "")),
			"sprites": _sprites(dados.get("sprites", {})),
			"magias": magias,
			"golpes": golpes,
			"escala_forge": clampf(float(dados.get("escala_forge", 0.0)), 0.0, 8.0),
			"forge": dados["forge"] if typeof(dados.get("forge", null)) == TYPE_DICTIONARY else {}
		}
	}


static func ler(caminho: String) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return _erro("Arquivo não encontrado.")
	return ler_texto(FileAccess.get_file_as_string(caminho))


static func ler_texto(texto: String) -> Dictionary:
	var dados = JSON.parse_string(migrar_texto(texto))
	if dados == null:
		return _erro("JSON inválido.")
	return normalizar(dados)


# Lista pronta para mostrar no menu e no editor.
static func moveset(personagem: Dictionary) -> Array:
	var lista := []
	for g in personagem["golpes"]:
		lista.append({
			"nome": g["nome"],
			"comando": comando_texto(g),
			"dano": g["dano"],
			"startup": g["startup"],
			"active": g["active"],
			"recovery": g["recovery"],
			"custo": g["custo"],
			"forca": g["forca"]
		})
	return lista


# Texto de comando para exibição. Só ASCII, para a fonte padrão mostrar certo.
static func comando_texto(g: Dictionary) -> String:
	var texto: String = g["botao"]
	if g["carga"] == "tras":
		texto = "Carga tras + " + texto
	elif g["carga"] == "baixo":
		texto = "Carga baixo + " + texto
	if g["so_ar"]:
		texto += " (no ar)"
	if g["blowoff"]:
		texto += " (BO)"
	return texto


static func sanitizar_id(texto: String) -> String:
	var base := texto.strip_edges().to_lower().replace(" ", "_")
	var saida := ""
	for c in base:
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_":
			saida += c
	if saida == "":
		saida = "personagem"
	return saida.left(40)


# ---------- Quadros e tempo (60 FPS) ----------

# Sons por sprite: [{"quadro": índice do sprite, "arquivo": caminho relativo}].
static func _sons_quadros(v) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for it in v:
		if typeof(it) == TYPE_DICTIONARY and str(it.get("arquivo", "")) != "" and r.size() < MAX_SONS_QUADROS:
			r.append({"quadro": clampi(int(it.get("quadro", 0)), 0, MAX_QUADROS), "arquivo": str(it["arquivo"])})
	return r


static func bloco_padrao(tipo: String) -> Dictionary:
	var b := {"tipo": tipo}
	for p in BLOCOS_SPEC.get(tipo, []):
		b[str(p[0])] = int(p[1])
	if tipo == "comecar_de":
		b["golpe"] = ""
		b["quando"] = "acertar"
	if tipo == "ao_fim":
		b["acao"] = "ir_para"
		b["golpe"] = ""
	return b


static func _blocos(v) -> Array:
	var r: Array = []
	if typeof(v) != TYPE_ARRAY:
		return r
	for it in v:
		if typeof(it) != TYPE_DICTIONARY or not BLOCOS_SPEC.has(str(it.get("tipo", ""))) or r.size() >= BLOCOS_MAX:
			continue
		var tipo: String = str(it["tipo"])
		var b: Dictionary = bloco_padrao(tipo)
		for p in BLOCOS_SPEC[tipo]:
			b[str(p[0])] = clampi(int(it.get(str(p[0]), p[1])), int(p[2]), int(p[3]))
		if tipo == "comecar_de" or tipo == "ao_fim":
			b["golpe"] = str(it.get("golpe", "")).left(40)
		if tipo == "comecar_de":
			var q: String = str(it.get("quando", "acertar"))
			b["quando"] = q if QUANDOS.has(q) else "acertar"
		if tipo == "ao_fim":
			var a: String = str(it.get("acao", "ir_para"))
			b["acao"] = a if ACOES_FIM.has(a) else "ir_para"
		r.append(b)
	return r


static func total_frames(g: Dictionary) -> int:
	return int(g["startup"]) + int(g["active"]) + int(g["recovery"])


# Divide [de, ate) em "quantos" partes iguais. Devolve [{"de", "ate"}].
static func _repartir(de: int, ate: int, quantos: int) -> Array:
	var r: Array = []
	var tam: int = maxi(0, ate - de)
	for i in range(quantos):
		r.append({"de": de + (tam * i) / quantos, "ate": de + (tam * (i + 1)) / quantos})
	return r


# Automatiza o tempo de cada sprite de um golpe dentro dos frames do golpe.
# Sem sprite de impacto: todos os sprites dividem o golpe por igual.
# Com sprite de impacto: os de antes dividem o startup, o de impacto cobre o active,
# e os de depois dividem o recovery. Devolve um item {"de", "ate"} por sprite (frames [de, ate)).
static func cronograma(g: Dictionary) -> Array:
	var n: int = (g["frames"] as Array).size()
	var total: int = total_frames(g)
	if n == 0 or total <= 0:
		return []
	var imp: int = int(g.get("sprite_impacto", -1))
	if imp < 0 or imp >= n:
		return _repartir(0, total, n)
	var st: int = int(g["startup"])
	var fim_ativo: int = st + int(g["active"])
	var r: Array = []
	r.append_array(_repartir(0, st, imp))
	var de_imp: int = st if imp > 0 else 0
	var ate_imp: int = fim_ativo if imp < n - 1 else total
	r.append({"de": de_imp, "ate": ate_imp})
	r.append_array(_repartir(fim_ativo, total, n - 1 - imp))
	return r


# Qual sprite aparece no frame "t" do golpe.
static func indice_no_tempo(g: Dictionary, t: int) -> int:
	var c: Array = cronograma(g)
	if c.is_empty():
		return -1
	for i in range(c.size()):
		var it: Dictionary = c[i]
		if t >= int(it["de"]) and t < int(it["ate"]):
			return i
	return c.size() - 1 if t > 0 else 0


# Animação que acompanha uma duração (ex.: guarda quebrada, levantar).
static func indice_proporcional(n: int, t: int, duracao: int) -> int:
	if n <= 0:
		return -1
	return clampi((t * n) / maxi(1, duracao), 0, n - 1)


# Animação em ciclo (parado, andando).
static func indice_ciclo(n: int, relogio: int) -> int:
	if n <= 0:
		return -1
	return (relogio / FRAMES_POR_SPRITE_CICLO) % n


# Marca como "base" o primeiro golpe de cada botão que é o golpe simples (sem carga, sem custo).
static func _marcar_base(golpes: Array) -> void:
	var vistos := {}
	for g in golpes:
		var d: Dictionary = g
		d["base"] = false
		if vistos.has(d["botao"]):
			continue
		if str(d["carga"]) == "" and int(d["custo"]) == 0 and not bool(d["so_ar"]):
			d["base"] = true
			vistos[d["botao"]] = true


static func _sprites(v) -> Dictionary:
	var saida := {}
	var d: Dictionary = v if typeof(v) == TYPE_DICTIONARY else {}
	for slot in SLOTS:
		saida[slot] = _lista_texto(d.get(slot, [])).slice(0, MAX_QUADROS)
	return saida


static func _efeito(e) -> Dictionary:
	if typeof(e) != TYPE_DICTIONARY:
		return {"frames": [], "som": ""}
	return {"frames": _lista_texto(e.get("frames", [])), "som": str(e.get("som", ""))}


static func _lista_texto(v) -> Array:
	var saida := []
	if typeof(v) != TYPE_ARRAY:
		return saida
	for item in v:
		saida.append(str(item))
	return saida


static func _erro(msg: String) -> Dictionary:
	return {"ok": false, "erro": msg, "personagem": {}}
