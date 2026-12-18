extends RefCounted

# CPU do jogador 2 (níveis 1 a 5). Joga só pelos botões, como uma pessoa: anda, pula, agacha, defende e aperta
# golpes do próprio personagem (normais e comandos de direção + botão). Não lê a lista de golpes do oponente
# além do "nível" (baixo/médio/alto) do golpe que ele está dando agora.
#
# Aprendizado por estilo: a CPU observa o jogador 1 (quantos pulos, ataques baixos, esquivas, defesas,
# quanto fica longe) e guarda isso em user://cpu_perfil.json, com os valores mais antigos perdendo peso.
# O nível controla o quanto ela usa o que aprendeu (nível 1 não usa nada; nível 5 usa tudo).
# Nunca foi rodada: os números abaixo são um ponto de partida para ajustar jogando.

const Personagem = preload("res://engine/nucleo/Personagem.gd")
const Barra = preload("res://engine/nucleo/Barra.gd")
const ARQUIVO := "user://cpu_perfil.json"

# índice 0 = nível 1 ... índice 4 = nível 5
const DECISAO := [28, 22, 16, 11, 7]                    # ticks entre uma decisão e outra
const REACAO := [30, 22, 14, 8, 4]                      # ticks até reagir ao golpe do oponente
const BLOQUEIO := [0.25, 0.45, 0.65, 0.8, 0.92]         # chance de defender um golpe
const LEITURA := [0.3, 0.5, 0.7, 0.85, 0.95]            # chance de acertar se o golpe é baixo
const AGRESSAO := [0.15, 0.22, 0.3, 0.4, 0.5]           # chance de atacar quando está perto
const APRENDE := [0.0, 0.25, 0.5, 0.75, 1.0]            # quanto usa o perfil aprendido
const PERTO := 170.0
const ALCANCE_DEFESA := 330.0
const TECLAS := ["LP", "LK", "HP", "HK", "BO", "QP", "QK", "QB"]

var nivel: int = 0
var perfil: Dictionary = {"pulo": 0.0, "baixo": 0.0, "alto": 0.0, "ataque": 0.0, "esquiva": 0.0, "defesa": 0.0, "longe": 0.0, "perto": 0.0}
var _t: int = 0
var _fila: Array = []              # passos de um golpe: {"n": direção 1-9, "ticks": int, "botao": String}
var _passo_t: int = 0
var _prox_decisao: int = 0
var _ant: int = -1                 # estado do P1 no tick anterior
var _atq_ini: int = -1000          # quando o P1 começou o golpe atual
var _decidiu_defender: bool = false
var _defender_agachado: bool = false
var _segura_ate: int = 0
var _cache_golpes: Array = []
var _cache_de = null
var _cache_n: int = -1


func carregar() -> void:
	if not FileAccess.file_exists(ARQUIVO):
		return
	var f := FileAccess.open(ARQUIVO, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		for k in perfil.keys():
			perfil[k] = maxf(0.0, float((d as Dictionary).get(k, 0.0)))


func salvar() -> void:
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(perfil))


func zerar_perfil() -> void:
	for k in perfil.keys():
		perfil[k] = 0.0


# ---------- Aprendizado ----------

func _evento(k: String) -> void:
	for c in perfil.keys():
		perfil[c] = float(perfil[c]) * 0.985
	perfil[k] = float(perfil[k]) + 1.0


# Fração (0..1) dos eventos do jogador que são do tipo k, vezes o quanto este nível usa o aprendizado.
func _taxa(k: String) -> float:
	var total: float = 0.0
	for c in perfil.keys():
		if c == "perto" or c == "longe":
			continue
		total += float(perfil[c])
	if total < 8.0:
		return 0.0   # pouca amostra: ainda não sabe nada
	return clampf(float(perfil[k]) / total, 0.0, 1.0) * float(APRENDE[clampi(nivel - 1, 0, 4)])


func _longe_taxa() -> float:
	var t: float = float(perfil["perto"]) + float(perfil["longe"])
	if t < 40.0:
		return 0.0
	return float(perfil["longe"]) / t * float(APRENDE[clampi(nivel - 1, 0, 4)])


func estilo() -> String:
	if _longe_taxa() > 0.55:
		return "zoner"
	if _taxa("ataque") > 0.35:
		return "ofensivo"
	if _taxa("defesa") > 0.3:
		return "defensivo"
	return "equilibrado"


# Chamado todo tick (depois do combate): olha o que o P1 fez.
func observar(l) -> void:
	var p1 = l.p1
	var e: int = p1.estado
	if e != _ant:
		if e == Personagem.Estado.PULANDO or e == Personagem.Estado.DECOLANDO:
			_evento("pulo")
		elif e == Personagem.Estado.ATACANDO:
			_atq_ini = _t
			var nv: String = str(p1.golpe_atual.get("nivel", "mid"))
			_evento("baixo" if nv == "low" else ("alto" if nv == "overhead" else "ataque"))
			_decidiu_defender = false
		elif e == Personagem.Estado.ESQUIVANDO:
			_evento("esquiva")
		elif e == Personagem.Estado.DEFENDENDO:
			_evento("defesa")
		_ant = e
	if _t % 30 == 0:
		var dist: float = absf(l.p1.pos.x - l.p2.pos.x)
		if dist > 360.0:
			perfil["longe"] = float(perfil["longe"]) * 0.99 + 1.0
		else:
			perfil["perto"] = float(perfil["perto"]) * 0.99 + 1.0


# ---------- Golpes disponíveis ----------

# Todos os golpes do personagem que têm comando (normais, comandos de direção, charge, golpes no ar e com
# barra), com o alcance medido nas hitboxes do próprio personagem. Guardado enquanto a lista não muda.
func _catalogo(p2) -> Array:
	if _cache_de == p2 and _cache_n == p2.golpes.size():
		return _cache_golpes
	var r: Array = []
	var moves: Dictionary = (p2.forge.get("moves", {}) as Dictionary) if not p2.forge.is_empty() else {}
	for g in p2.golpes:
		var inp: Dictionary = g.get("input", {})
		if inp.is_empty():
			continue
		var botao: String = str(inp.get("botao", ""))
		if not TECLAS.has(botao):
			continue
		var seq: Array = []
		var ha_direcao: bool = false
		for d in inp.get("seq", []):
			seq.append(int(d))
			if int(d) != 5:
				ha_direcao = true
		if not ha_direcao:
			seq = []
		var alcance: float = 0.0
		var projetil: bool = false
		var mv: Dictionary = moves.get(str(g.get("forge_move", "")), {})
		for fr in mv.get("frames", []):
			for hb in ((fr.get("boxes", {}) as Dictionary).get("hitbox", [])):
				alcance = maxf(alcance, (float(hb[0]) + float(hb[2])) * p2.escala_sprite)
			if typeof(fr.get("magia", null)) == TYPE_DICTIONARY:
				projetil = true
		if projetil:
			alcance = maxf(alcance, 600.0)
		if alcance <= 0.0:
			alcance = PERTO
		var agacha: bool = false
		for c in g.get("condicoes", []):
			if str(c.get("k", "")) == "agachado":
				agacha = true
		var ch: Dictionary = inp.get("charge", {})
		r.append({"g": g, "botao": botao, "seq": seq, "janela": int(inp.get("janela", 24)), "charge": ch,
			"alcance": alcance, "projetil": projetil, "agacha": agacha,
			"encadeia": (g.get("condicoes", []) as Array).any(func(c): return str(c.get("k", "")).begins_with("depois_de"))})
	_cache_golpes = r
	_cache_de = p2
	_cache_n = p2.golpes.size()
	return r


# Golpes que a engine deixaria sair agora (mesmas regras do jogador: condições, barra, só no ar, chance única).
func _disponiveis(p2, dist: float, encadeando: bool) -> Array:
	var r: Array = []
	for c in _catalogo(p2):
		var g: Dictionary = c["g"]
		if bool(c["encadeia"]) != encadeando:
			continue
		if not p2._condicoes_ok(g) or p2.barra.valor < Barra.custo_do_golpe(g):
			continue
		if bool(g.get("so_ar", false)) and not p2.no_chao:
			continue
		if bool(g.get("uma_tentativa", false)) and p2._tentou.has(p2._chave_golpe(g)):
			continue
		if not encadeando and dist > float(c["alcance"]) + 10.0:
			continue
		if bool(c["projetil"]) and dist < PERTO * 1.2 and not encadeando:
			continue   # projétil só de longe
		r.append(c)
	return r


func _empilhar(c: Dictionary) -> void:
	_fila.clear()
	_passo_t = 0
	var seq: Array = c["seq"]
	var baixo: int = 2 if bool(c["agacha"]) else 5
	var ch: Dictionary = c["charge"]
	if not ch.is_empty():
		_fila.append({"n": int(ch["segurar"]), "ticks": int(ch["tempo"]) + 2, "botao": ""})
		_fila.append({"n": int(ch["soltar"]), "ticks": 4, "botao": str(c["botao"])})
		return
	if seq.is_empty():
		_fila.append({"n": baixo, "ticks": 3, "botao": str(c["botao"])})
		return
	var por: int = clampi(int(c["janela"]) / maxi(seq.size(), 1), 1, 3)
	for i in range(seq.size()):
		var ultimo: bool = i == seq.size() - 1
		_fila.append({"n": int(seq[i]), "ticks": por + (2 if ultimo else 0), "botao": str(c["botao"]) if ultimo else ""})


# Direção numérica (teclado numérico, 6 = para a frente) -> direção no mundo.
func _vetor(n: int, frente: float) -> Vector2:
	var x: float = 0.0
	if n == 6 or n == 9 or n == 3:
		x = frente
	elif n == 4 or n == 7 or n == 1:
		x = -frente
	var y: float = 0.0
	if n == 1 or n == 2 or n == 3:
		y = 1.0
	elif n == 7 or n == 8 or n == 9:
		y = -1.0
	return Vector2(x, y)


# ---------- Decisão ----------

# Devolve {"dir": Vector2, "raw": {tecla: bool}} que a Luta junta com o controle do P2.
func entrada(l) -> Dictionary:
	var raw := {}
	for k in l.TECLAS:
		raw[k] = false
	var dir := Vector2.ZERO
	if nivel <= 0:
		return {"dir": dir, "raw": raw}
	_t += 1
	var i: int = clampi(nivel - 1, 0, 4)
	var p1 = l.p1
	var p2 = l.p2
	var frente: float = 1.0 if p2.direita else -1.0
	var costas: float = -frente
	var dist: float = absf(p1.pos.x - p2.pos.x)
	var livre: bool = p2.estado == Personagem.Estado.PARADO or p2.estado == Personagem.Estado.ANDANDO or p2.estado == Personagem.Estado.DEFENDENDO

	# Golpe em andamento (sequência de comando + botão).
	if not _fila.is_empty():
		var s: Dictionary = _fila[0]
		dir = _vetor(int(s["n"]), frente) if int(s["n"]) != 5 else Vector2.ZERO
		if str(s["botao"]) != "":
			raw[str(s["botao"])] = true
		_passo_t += 1
		if _passo_t >= int(s["ticks"]):
			_fila.pop_front()
			_passo_t = 0
		return {"dir": dir, "raw": raw}

	# Levantar rápido (a partir do nível 3).
	if p2.estado == Personagem.Estado.CAIDO and nivel >= 3 and (_t % 4) < 2:
		raw["ESQ"] = true
		return {"dir": dir, "raw": raw}
	# Continua o combo: golpes que só saem "depois de" outro (cadeias), quando o golpe atual acertou.
	if p2.estado == Personagem.Estado.ATACANDO and p2.golpe_acertou and nivel >= 2 and _t >= _prox_decisao:
		var cad: Array = _disponiveis(p2, dist, true)
		_prox_decisao = _t + 4
		if not cad.is_empty() and randf() < 0.35 + 0.12 * nivel:
			_empilhar(cad[randi() % cad.size()])
			return {"dir": dir, "raw": raw}
	if not livre:
		return {"dir": dir, "raw": raw}

	# Defesa: reage ao golpe do P1 depois do tempo de reação do nível.
	if p1.estado == Personagem.Estado.ATACANDO and dist < ALCANCE_DEFESA:
		if not _decidiu_defender:
			_decidiu_defender = true
			var bloq: float = float(BLOQUEIO[i]) + 0.15 * _taxa("ataque")
			if randf() < clampf(bloq, 0.0, 0.97):
				_segura_ate = _t + 18
				var nv: String = str(p1.golpe_atual.get("nivel", "mid"))
				var agachar: bool
				if randf() < float(LEITURA[i]):
					agachar = nv == "low"
				else:
					agachar = randf() < _taxa("baixo") + 0.2
				_defender_agachado = agachar
			else:
				_segura_ate = 0
		if _t - _atq_ini >= int(REACAO[i]) and _t < _segura_ate:
			return {"dir": Vector2(costas, 1.0 if _defender_agachado else 0.0), "raw": raw}
	elif _t < _segura_ate and p2.estado == Personagem.Estado.DEFENDENDO:
		return {"dir": Vector2(costas, 1.0 if _defender_agachado else 0.0), "raw": raw}

	if _t < _prox_decisao:
		return {"dir": dir, "raw": raw}
	_prox_decisao = _t + int(DECISAO[i]) + randi() % 6

	var livres: Array = _disponiveis(p2, dist, false)
	# Anti-aéreo: o P1 está no ar perto; quanto mais ele pula, mais a CPU se prepara.
	if p1.no_chao and not p2.no_chao and dist < PERTO * 1.6 and nivel >= 2 and not livres.is_empty():
		if randf() < 0.3 + 0.6 * _taxa("pulo"):
			_empilhar(livres[randi() % livres.size()])
			return {"dir": dir, "raw": raw}
	# Ataque: usa qualquer golpe que alcance o oponente (normais, comandos, charge, no ar, com barra).
	var agressao: float = float(AGRESSAO[i]) + 0.2 * _taxa("defesa") - 0.1 * _taxa("ataque")
	if not livres.is_empty() and randf() < clampf(agressao + (0.25 if dist > PERTO else 0.0), 0.05, 0.9):
		var pool: Array = livres.filter(func(c): return nivel >= 3 or (c["seq"] as Array).is_empty() and (c["charge"] as Dictionary).is_empty())
		if not pool.is_empty():
			# golpes com barra e comandos pesam mais quando a CPU é forte
			var pesos: Array = []
			var soma: float = 0.0
			for c in pool:
				var w: float = 1.0
				if Barra.custo_do_golpe(c["g"]) > 0.0:
					w = 1.5 + 0.3 * nivel
				elif not (c["seq"] as Array).is_empty():
					w = 1.0 + 0.2 * nivel
				pesos.append(w)
				soma += w
			var x: float = randf() * soma
			for k in range(pool.size()):
				x -= float(pesos[k])
				if x <= 0.0 or k == pool.size() - 1:
					_empilhar(pool[k])
					break
			return {"dir": dir, "raw": raw}
	# Sem golpe ao alcance: chega junto, às vezes pulando para a frente (a partir do nível 2).
	if dist > PERTO * 1.3:
		var quer_chegar: float = 0.55 + 0.4 * _longe_taxa()
		if randf() < quer_chegar:
			if nivel >= 2 and not p2.no_chao and dist > PERTO * 2.5 and randf() < 0.15:
				_fila.append({"n": 9, "ticks": 3, "botao": ""})
			else:
				dir = Vector2(frente, 0.0)
				_segura_ate = 0
				_prox_decisao = _t + 10
		elif nivel >= 4 and randf() < 0.2:
			raw["ESQ"] = true
	elif dist < PERTO * 0.55 and randf() < 0.25:
		dir = Vector2(costas, 0.0)   # abre espaço
		_prox_decisao = _t + 6
	return {"dir": dir, "raw": raw}
