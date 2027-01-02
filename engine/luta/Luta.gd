extends Node2D

# Tela de luta: liga o núcleo (Personagem) à tela, ao toque e ao controle.
# Não guarda dados de personagem: lê o JSON pelo Formato.
# Nesta versão, o botão EDITOR saiu da luta. O editor volta na próxima entrega.

const Caixa = preload("res://engine/nucleo/Caixa.gd")
const Personagem = preload("res://engine/nucleo/Personagem.gd")
const Barra = preload("res://engine/nucleo/Barra.gd")
const Combate = preload("res://engine/nucleo/Combate.gd")
const Formato = preload("res://engine/formato/Formato.gd")
const Sprites = preload("res://engine/nucleo/Sprites.gd")

const CENARIO_TREINO := "res://cenarios/sala_treino/sala_treino_parte2.png"   # 960x180, ampliada 3x
const PERSONAGEM_INICIAL := "res://personagens/boneco_treino_1/personagem.json"
const VIEW_W := 960.0
const VIEW_H := 540.0
const FRAMES_KO := 150
const TECLAS := ["LP", "LK", "SP", "SK", "BO", "ESQ", "QP", "QK"]

const DPAD_C := Vector2(120.0, 430.0)
const DPAD_R := 80.0
const BOTAO_R := 36.0
const BOTOES := {
	"SP": Vector2(720.0, 330.0),
	"BO": Vector2(840.0, 330.0),
	"LP": Vector2(660.0, 410.0),
	"SK": Vector2(780.0, 410.0),
	"LK": Vector2(720.0, 490.0),
	"ESQ": Vector2(860.0, 470.0),
	"QP": Vector2(720.0, 250.0),
	"QK": Vector2(900.0, 400.0),
}
const RASTRO_SEG := 0.25

# Botões de controle da tela (MENU e RESET): retangulares, do mesmo tamanho, no centro inferior.
# O MENU fica em Navegacao.gd (BotaoVoltar) e usa o mesmo tamanho e a mesma linha.
const MenuTreino = preload("res://engine/luta/MenuTreino.gd")
const RECT_RESET := Rect2(484.0, 500.0, 120.0, 34.0)

const COR_P1 := Color(0.9, 0.15, 0.15)
const COR_P1_FUNDO := Color(0.3, 0.05, 0.05)
const COR_P2 := Color(0.2, 0.5, 1.0)
const COR_P2_FUNDO := Color(0.05, 0.12, 0.3)
const COR_DANO := Color(1.0, 0.9, 0.2)

# Altura da faixa de dano em relação à barra de vida (0.35 = 35%).
const FRACAO_FAIXA_DANO := 0.35

var p1 = Personagem.new()
var p2 = Personagem.new()
var nome_p1: String = "Sem personagem"
var nome_p2: String = "Sem personagem"
var projeteis: Array = []
var rastros: Array = []
var _pre: Array = [{}, {}]
var dados1: Dictionary = {}
var dados2: Dictionary = {}
var pasta1: String = ""
var pasta2: String = ""
var id1: String = ""
var id2: String = ""
var aviso: String = ""
var toques := {}
var mask1 := {}
var mask2 := {}
var ko_t := 0
const Cpu = preload("res://engine/luta/Cpu.gd")
var cpu = Cpu.new()                # CPU do jogador 2 (treino: opcional; arcade/clássico/história: ligada)
var _modo_nome: String = "treino"
var treino = MenuTreino.new()      # menu de pausa e boneco do modo treino
var _modo_treino: bool = true
var _cenario: Texture2D = null      # fundo do modo (treino: sala de treino, parte 2)
var _cam_x: float = Combate.LARGURA_CENARIO * 0.5   # centro da câmera no mundo
var _cam_zoom: float = 1.0
# Zoom de efeito dos golpes (bloco Zoom da Forge): fração somada ao zoom da câmera (0,3 = 30% mais perto).
const ZOOM_FX_MAX := 2.0
var _zoom_fx: float = 0.0
var _zoom_fx_alvo: float = 0.0
var _zoom_fx_out_de: float = 0.0
var _zfx_ant: Array = [{}, {}]
var _pos_ant: Array = [0.0, 0.0]   # x dos lutadores no fim do tick anterior (limite de distância)
var _dist_ant: float = 0.0          # distância entre os lutadores no tick anterior

# ---------- Ciclo de vida ----------

func _init() -> void:
	p1.oponente = p2
	p2.oponente = p1

func _ready() -> void:
	_carregar_lutadores()
	_carregar_cenario()
	cpu.carregar()
	_precarregar(dados1, pasta1)
	_precarregar(dados2, pasta2)
	_aplicar_video()
	get_node("/root/Video").mudou.connect(_aplicar_video)
	_tocar_tema()
	_reiniciar_luta()


func _aplicar_video() -> void:
	get_node("/root/Video").aplicar(self)


# O cenário vem do modo escolhido no menu (treino: sala de treino, parte 2). Sem imagem: fundo liso.
func _carregar_cenario() -> void:
	var modo: String = str(get_node("/root/Navegacao").modo_luta) if has_node("/root/Navegacao") else "treino"
	_modo_treino = modo == "treino"
	_modo_nome = modo
	_cenario = Sprites.textura(CENARIO_TREINO) if modo == "treino" else null


# Carrega todas as imagens do personagem antes da luta, para não travar na primeira vez que aparecem.
func _precarregar(dados: Dictionary, pasta: String) -> void:
	var moves: Dictionary = (dados.get("forge", {}) as Dictionary).get("moves", {})
	for nome in moves.keys():
		for fr in (moves[nome] as Dictionary).get("frames", []):
			Sprites.textura(pasta + str(fr["sprite"]))
			var mg: Variant = fr.get("magia", null)
			if typeof(mg) == TYPE_DICTIONARY:
				Sprites.textura(pasta + str(mg["sprite"]))
		for mq in ((moves[nome] as Dictionary).get("magia_cam", {}) as Dictionary).get("frames", []):
			if str(mq["sprite"]) != "":
				Sprites.textura(pasta + str(mq["sprite"]))

func _process(_delta: float) -> void:
	queue_redraw()

# Nível da CPU do P2: 0 = desligada (jogador 2 humano). Treino: escolhido no menu de pausa (começa desligada).
# Arcade, clássico e história: ligada, no nível das configurações. Versus e coop continuam com o 2º jogador.
func _nivel_cpu() -> int:
	if _modo_treino:
		return int(treino.cfg.get("cpu", 0))
	if ["arcade", "classico", "historia"].has(_modo_nome) and has_node("/root/Config"):
		return int(get_node("/root/Config").cpu_nivel)
	return 0


# Chamado pelo botão MENU (Navegacao): no treino abre/fecha o menu de pausa. Devolve false fora do treino.
func alternar_menu_treino() -> bool:
	if not _modo_treino:
		return false
	treino.alternar()
	toques.clear()
	return true


func _physics_process(_delta: float) -> void:
	if _modo_treino and treino.aberto:
		return   # menu de pausa aberto: a luta fica parada
	_pre = [_foto(p1, dados1, pasta1), _foto(p2, dados2, pasta2)]
	_passo_jogador(p1, _digital(_dir_pad(0) + _vec_dpad()), _entrada_p1(), mask1)
	var dir2: Vector2 = _digital(_dir_pad(1))
	var raw2: Dictionary = _entrada_pad(1, 2)
	if _modo_treino:
		var bo: Dictionary = treino.entrada_p2(self)
		if (bo["dir"] as Vector2) != Vector2.ZERO:
			dir2 = bo["dir"]
		for k in TECLAS:
			raw2[k] = bool(raw2.get(k, false)) or bool(bo["raw"][k])
	cpu.nivel = _nivel_cpu()
	if cpu.nivel > 0:
		var bc: Dictionary = cpu.entrada(self)
		if (bc["dir"] as Vector2) != Vector2.ZERO:
			dir2 = bc["dir"]
		for k in TECLAS:
			raw2[k] = bool(raw2.get(k, false)) or bool(bc["raw"][k])
	_passo_jogador(p2, dir2, raw2, mask2)
	_proximidade()
	_resolver_combate(p1, p2)
	_resolver_combate(p2, p1)
	_resolver_agarrao(p1, p2)
	_resolver_agarrao(p2, p1)
	_separar_corpos()
	_limitar_distancia()
	_atualizar_camera()
	_atualizar_zoom_fx()
	_atualizar_tremida()
	if _modo_treino:
		treino.passo(self)
	if cpu.nivel > 0:
		cpu.observar(self)
	_tocar_eventos(p1, id1)
	_tocar_eventos(p2, id2)
	_passo_projeteis()
	_passo_rastros()
	_expirar_combos()
	if p1.estado == Personagem.Estado.KO or p2.estado == Personagem.Estado.KO:
		ko_t += 1
		if ko_t == 1 and cpu.nivel > 0:
			cpu.salvar()
		if ko_t > FRAMES_KO:
			_reiniciar_luta()
	else:
		ko_t = 0

# ---------- Carregamento ----------

# Lê os personagens escolhidos na seleção (Navegacao.selecao). Sem escolha, usa o primeiro
# do catálogo e, se não houver nenhum, o personagem inicial do jogo.
func _carregar_lutadores() -> void:
	var sel: Dictionary = {"p1": "", "p2": ""}
	if has_node("/root/Navegacao"):
		sel = get_node("/root/Navegacao").selecao
	var a: Dictionary = _obter(str(sel.get("p1", "")))
	var b: Dictionary = _obter(str(sel.get("p2", "")))
	if b.is_empty():
		b = a
	_aplicar(p1, a, 1)
	_aplicar(p2, b, 2)

# Música da luta: tema do jogador 1 (personagens/<id>/musica); sem tema, o do jogador 2;
# sem nenhum, sorteia entre todas as músicas de musica/ (inclui musica/menu/).
func _tocar_tema() -> void:
	if not has_node("/root/Audio"):
		return
	var audio: Node = get_node("/root/Audio")
	if not (audio.tocar_musica_personagem(id1) or audio.tocar_musica_personagem(id2)):
		audio.tocar_luta()

func _obter(id: String) -> Dictionary:
	if has_node("/root/Catalogo"):
		var cat: Node = get_node("/root/Catalogo")
		if id != "":
			var item: Dictionary = cat.obter(id)
			if not item.is_empty():
				return item
		var lista: Array = cat.lista()
		if not lista.is_empty():
			return lista[0]
	var r: Dictionary = Formato.ler(PERSONAGEM_INICIAL)
	if r["ok"]:
		var per: Dictionary = r["personagem"]
		return {"id": str(per["id"]), "nome": str(per["nome"]), "pasta": PERSONAGEM_INICIAL.get_base_dir() + "/", "personagem": per}
	return {}

func _aplicar(p, item: Dictionary, lado: int) -> void:
	var per: Dictionary = {}
	var pasta: String = ""
	var nome: String = "Sem personagem"
	var id: String = ""
	if item.is_empty():
		p.definir_golpes([Formato.padrao_golpe()])
		aviso = "Personagem não carregado."
	else:
		per = item["personagem"]
		pasta = str(item["pasta"])
		nome = str(per["nome"])
		id = str(item["id"])
		p.definir_golpes(per["golpes"])
		if not (per.get("forge", {}) as Dictionary).is_empty() and float(per.get("escala_forge", 0.0)) > 0.0:
			p.definir_forge(per["forge"], float(per["escala_forge"]))
		else:
			p.definir_escala(float(per.get("altura_px", Formato.ALTURA_PADRAO)) / Personagem.CORPO_ALTURA * Personagem.TAMANHO_GERAL)
	if lado == 1:
		dados1 = per
		pasta1 = pasta
		nome_p1 = nome
		id1 = id
	else:
		dados2 = per
		pasta2 = pasta
		nome_p2 = nome
		id2 = id

# Sons da luta: usa os arquivos do personagem (sons/<evento>) e o som do golpe, se houver.
func _tocar_eventos(p, id: String) -> void:
	var fila: Array = p.eventos
	p.eventos = []
	var audio: Node = get_node("/root/Audio") if has_node("/root/Audio") else null
	for e in fila:
		var ev: Dictionary = e
		var g: Dictionary = ev["golpe"]
		var tipo: String = str(ev["tipo"])
		if tipo == "projetil":
			_criar_projetil(p, ev["bloco"], g)
			continue
		if tipo == "projetil_forge":
			_criar_projetil_forge(p, ev)
			continue
		if tipo == "magia_ciclo":
			_criar_magia_ciclo(p, ev)
			continue
		if tipo == "quick":
			rastros.append({"foto": _pre[0 if p == p1 else 1], "t": RASTRO_SEG})
		if audio == null or not _sons_ligados():
			continue
		match tipo:
			"golpe":
				audio.tocar("ataque_forte" if int(g["forca"]) >= 2 else "ataque_leve", id)
			"som_quadro":
				audio.tocar("", id, str(ev["arquivo"]))
			"som_forge":
				audio.tocar("", id, str(ev["arquivo"]), float(ev["vol"]), str(ev.get("corta", "nao")), str(ev.get("corta_arq", "")), ev)
			"acerto":
				audio.tocar("impacto_forte" if int(g["forca"]) >= 2 else "impacto_leve", id)
			"bloqueio":
				audio.tocar("bloqueio", id)
			"parry", "guarda_quebrada", "esquiva", "pulo", "quick":
				audio.tocar(tipo, id)

# Rastro do Quick: o último sprite antes do Quick fica em vermelho e some em 0,25 s.
func _foto(p, dados: Dictionary, pasta: String) -> Dictionary:
	return {"tex": _textura_atual(p, dados, pasta), "pos": p.pos, "direita": p.direita != (str(dados.get("olhando", "direita")) == "esquerda"), "rect": p.corpo_rect(), "esc": p.escala_sprite}

func _passo_rastros() -> void:
	var vivos: Array = []
	for r in rastros:
		var d: Dictionary = r
		d["t"] = float(d["t"]) - DT
		if float(d["t"]) > 0.0:
			vivos.append(d)
	rastros = vivos

func _desenhar_rastros() -> void:
	for r in rastros:
		var d: Dictionary = r
		var f: Dictionary = d["foto"]
		var a: float = clampf(float(d["t"]) / RASTRO_SEG, 0.0, 1.0) * 0.7
		var tex: Texture2D = f["tex"]
		if tex != null:
			Sprites.desenhar(self, tex, f["pos"], bool(f["direita"]), Color(1.0, 0.2, 0.2, a), float(f.get("esc", Personagem.TAMANHO_GERAL)))
		else:
			draw_rect(f["rect"], Color(1.0, 0.2, 0.2, a * 0.7))

func _sons_ligados() -> bool:
	return not has_node("/root/Config") or bool(get_node("/root/Config").sons_luta_ligados)

# ---------- Magias (projéteis lançados por blocos) ----------

const DT := 1.0 / 60.0
const MAX_PROJETEIS := 8

func _criar_projetil(p, b: Dictionary, _g: Dictionary) -> void:
	if projeteis.size() >= MAX_PROJETEIS:
		return
	var frente: float = 1.0 if p.direita else -1.0
	var esc: float = float(p.escala)
	var g: Dictionary = Formato.padrao_golpe()
	g["nome"] = "Magia"
	g["dano"] = int(b["dano"])
	g["forca"] = int(b["forca"])
	projeteis.append({
		"dono": p,
		"pos": p.pos + Vector2(float(b["ox"]) * frente * esc, float(b["oy"]) * esc),
		"vel": Vector2(float(b["vx"]) * frente, 0.0),
		"tam": Vector2(float(b["w"]), float(b["h"])) * esc,
		"vida": int(b["vida"]),
		"golpe": g,
	})

func _alguma_colide(a: Array, b: Array) -> bool:
	for x in a:
		for y in b:
			if Caixa.colidem(x, y):
				return true
	return false


# Sensor de proximidade: se um golpe ou magia inimiga entra na zona, o personagem já assume a defesa.
func _proximidade() -> void:
	_prox(p1, p2)
	_prox(p2, p1)


func _prox(dfn, atk) -> void:
	var zonas: Array = dfn.proxguard_rects()
	if zonas.is_empty():
		return
	var perigo: Array = atk.hit_rects()
	for it in projeteis:
		if it["dono"] == atk:
			perigo.append_array(_proj_rects(it, "proj_hitbox"))
	if _alguma_colide(zonas, perigo):
		dfn.defesa_aviso = 8


func _proj_quadro(pj: Dictionary) -> Dictionary:
	var cron: Array = pj["cron"]
	var n: int = cron.size()
	if n == 0:
		return {}
	var t: int = int(pj["t"]) - 1
	t = (t % n) if str(pj["modo"]) == "atravessa" else clampi(t, 0, n - 1)
	return pj["frames"][int(cron[maxi(t, 0)])]


# Tempo do golpe (em ticks) em que o projétil está: tick da soltura + idade.
func _proj_tempo(pj: Dictionary) -> int:
	return int(pj["t0"]) + maxi(int(pj["t"]) - 1, 0)


# Quadro da camada da magia que o projétil mostra agora (a camada toca em repetição); {} = nenhum.
func _proj_camada(pj: Dictionary) -> Dictionary:
	var mc: Dictionary = pj.get("magia_cam", {})
	if pj.get("ciclo", false):
		var inf: Dictionary = _ciclo_info(pj)
		if inf.is_empty() or int(inf["idx"]) < 0:
			return {}
		return (mc["frames"] as Array)[int(inf["idx"])]
	var cr: Array = mc.get("cron", [])
	if cr.is_empty():
		return {}
	var lt: int = maxi(_proj_tempo(pj) - int(pj.get("mt_ini", 0)), 0) % cr.size()
	return (mc["frames"] as Array)[int(cr[lt])]


func _proj_rects(pj: Dictionary, tipo: String) -> Array:
	var r: Array = []
	if not pj.get("forge", false):
		if tipo == "proj_hitbox":
			r.append(Rect2((pj["pos"] as Vector2) - (pj["tam"] as Vector2) * 0.5, pj["tam"]))
		return r
	var o: Vector2 = (pj["origem"] as Vector2) + (pj["desloc"] as Vector2)
	var frente: float = float(pj["frente"])
	var esc: float = float(pj["esc"])
	if bool((pj.get("magia_cam", {}) as Dictionary).get("tem_caixas", false)):
		# Boxes do projétil vêm da CAMADA DA MAGIA; a hitbox só causa dano a partir do quadro marcado (active).
		if tipo == "proj_hitbox" and pj.get("ciclo", false):
			var inf: Dictionary = _ciclo_info(pj)
			if inf.is_empty() or int(inf["fase"]) != 1 or int(pj["estado"]) != 0 or int(pj.get("cd", 0)) > 0:
				return r                 # só a fase ATIVA causa dano (e não durante o intervalo entre acertos)
		elif tipo == "proj_hitbox" and _proj_tempo(pj) < int(pj["mt_dano"]):
			return r
		var lc: Dictionary = _proj_camada(pj)
		if lc.is_empty():
			return r
		for b in (lc["boxes"] as Dictionary).get(tipo, []):
			var wc: float = float(b[2]) * esc
			var xc: float = float(b[0]) * esc
			r.append(Rect2(o.x + xc if frente > 0.0 else o.x - xc - wc, o.y + (float(b[1]) + float(pj.get("dy", 0.0))) * esc, wc, float(b[3]) * esc))
		return r
	var f: Dictionary = _proj_quadro(pj)
	if f.is_empty():
		return r
	for b in (f["boxes"] as Dictionary).get(tipo, []):
		var w: float = float(b[2]) * esc
		var x: float = float(b[0]) * esc
		r.append(Rect2(o.x + x if frente > 0.0 else o.x - x - w, o.y + float(b[1]) * esc, w, float(b[3]) * esc))
	return r


func _criar_projetil_forge(p, ev: Dictionary) -> void:
	if projeteis.size() >= MAX_PROJETEIS:
		return
	var m: Dictionary = ev["move"]
	var tag: Dictionary = ev["tag"]
	var lista: Array = m["frames"]
	var frames: Array = []
	var cron: Array = []
	for k in range(int(ev["idx"]), lista.size()):
		var fr: Dictionary = lista[k]
		frames.append(fr)
		for j in range(int(fr["ticks"])):
			cron.append(frames.size() - 1)
	var dg: Dictionary = ev["golpe"]
	var g: Dictionary = Formato.padrao_golpe()
	g["nome"] = "Magia"
	g["dano"] = int(dg.get("dano", 80))
	g["dano_pct"] = float(dg.get("dano_pct", -1.0))
	g["forca"] = int(dg.get("forca", 2))
	g["nivel"] = str(dg.get("nivel", "mid"))
	var dados: Dictionary = dados1 if p == p1 else dados2
	projeteis.append({
		"dono": p, "forge": true, "origem": p.pos, "frente": 1.0 if p.direita else -1.0, "esc": p.escala_sprite,
		"flip": p.direita != (str(dados.get("olhando", "direita")) == "esquerda"),
		"frames": frames, "cron": cron, "t": 0, "modo": str(tag["modo"]), "vx": float(tag["vx"]), "vy": float(tag["vy"]),
		"alcance": float(tag["alcance"]), "dur": int(tag.get("dur_ticks", 90)), "desloc": Vector2.ZERO, "golpe": g, "pasta": pasta1 if p == p1 else pasta2,
		# camada da magia (linha do tempo própria): continua animando de onde estava quando foi solta
		"magia_cam": m.get("magia_cam", {}), "t0": int(ev.get("t0", 0)), "dy": float((lista[int(ev["idx"])] as Dictionary).get("dy", 0)),
		"mt_ini": p.magia_ticks(m).x, "mt_dano": p.magia_ticks(m).y,
	})


# Magia com ciclo de vida (Forge): nasce na âncora no quadro marcado e fica no lugar:
# surgir (sem dano) → ativa (loop, causa dano, dura "dura" ticks) → some (ninguém tocou: toca e desaparece) | acerto (tocou: dano + animação).
func _criar_magia_ciclo(p, ev: Dictionary) -> void:
	if projeteis.size() >= MAX_PROJETEIS:
		return
	var m: Dictionary = ev["move"]
	var dg: Dictionary = ev["golpe"]
	var g: Dictionary = Formato.padrao_golpe()
	g["nome"] = "Magia"
	g["dano"] = int(dg.get("dano", 80))
	g["dano_pct"] = float(dg.get("dano_pct", -1.0))
	g["forca"] = int(dg.get("forca", 2))
	g["nivel"] = str(dg.get("nivel", "mid"))
	var dados: Dictionary = dados1 if p == p1 else dados2
	var lista: Array = m["frames"]
	projeteis.append({
		"dono": p, "forge": true, "ciclo": true, "estado": 0, "t_est": 0, "acertos": 0, "cd": 0, "ult": "", "origem": p.pos, "frente": 1.0 if p.direita else -1.0, "esc": p.escala_sprite,
		"flip": p.direita != (str(dados.get("olhando", "direita")) == "esquerda"),
		"frames": [], "cron": [], "t": 0, "modo": "fica", "vx": 0.0, "vy": 0.0, "alcance": 0.0, "dur": 0,
		"desloc": Vector2.ZERO, "golpe": g, "pasta": pasta1 if p == p1 else pasta2,
		"magia_cam": m.get("magia_cam", {}), "t0": 0, "dy": float((lista[int(ev["idx"])] as Dictionary).get("dy", 0)),
		"mt_ini": 0, "mt_dano": 0,
	})


# Fase e quadro da camada da magia agora: {"fase": 0-3, "idx": quadro, "k": tick dentro da fase} ou {} (acabou).
func _ciclo_info(pj: Dictionary) -> Dictionary:
	var cc: Dictionary = (pj["magia_cam"] as Dictionary).get("ciclo", {})
	if cc.is_empty():
		return {}
	if int(pj.get("estado", 0)) == 1:
		var ac: Array = cc["acerto"]
		var ka: int = int(pj["t_est"])
		return {"fase": 3, "idx": int(ac[ka]), "k": ka} if ka < ac.size() else {}
	if int(pj.get("estado", 0)) == 2:            # a fase Ativa foi cortada (parede, chão, alcance, dono apanhou): toca o Some
		var sf: Array = cc["some"]
		var kf: int = int(pj["t_est"])
		return {"fase": 2, "idx": int(sf[kf]), "k": kf} if kf < sf.size() else {}
	var t: int = maxi(int(pj["t"]) - 1, 0)
	var su: Array = cc["surgir"]
	if t < su.size():
		return {"fase": 0, "idx": int(su[t]), "k": t}
	t -= su.size()
	var dura: int = int(cc["dura"])
	var at: Array = cc["ativa"]
	if t < dura:
		return {"fase": 1, "idx": int(at[t % at.size()]), "k": t} if not at.is_empty() else {"fase": 1, "idx": -1, "k": t}
	t -= dura
	var so: Array = cc["some"]
	return {"fase": 2, "idx": int(so[t]), "k": t} if t < so.size() else {}


# Sons do quadro atual da magia ("inicio" quando o quadro aparece, "acertar" quando acerta).
func _som_magia(pj: Dictionary, quando: String) -> void:
	var audio: Node = get_node("/root/Audio") if has_node("/root/Audio") else null
	if audio == null or not _sons_ligados():
		return
	var inf: Dictionary = _ciclo_info(pj)
	if inf.is_empty() or int(inf["idx"]) < 0:
		return
	var f: Dictionary = ((pj["magia_cam"] as Dictionary)["frames"] as Array)[int(inf["idx"])]
	var id: String = id1 if pj["dono"] == p1 else id2
	for s in f.get("sons", []):
		if str(s["quando"]) == quando:
			audio.tocar("", id, str(s["arquivo"]), float(s["vol"]), str(s.get("corta", "nao")), str(s.get("corta_arq", "")), s)


# Corta a fase Ativa e vai para a animação Some. Devolve true se não há Some (a magia acaba na hora).
func _magia_some(pj: Dictionary) -> bool:
	pj["estado"] = 2
	pj["t_est"] = 0
	return _ciclo_info(pj).is_empty()


func _passo_magia_ciclo(pj: Dictionary) -> void:
	var cc: Dictionary = (pj["magia_cam"] as Dictionary).get("ciclo", {})
	var dono = pj["dono"]
	var alvo = dono.oponente
	var fim: bool = false
	if bool(cc.get("segue", false)):
		pj["origem"] = dono.pos
	var est: int = int(pj["estado"])
	if est != 0:
		pj["t_est"] = int(pj["t_est"]) + 1
		fim = _ciclo_info(pj).is_empty()
	else:
		pj["t"] = int(pj["t"]) + 1
		pj["cd"] = maxi(int(pj["cd"]) - 1, 0)
		var inf: Dictionary = _ciclo_info(pj)
		if inf.is_empty():
			fim = true
		elif int(inf["fase"]) == 1:
			# movimento (só na fase Ativa)
			if bool(cc.get("viaja", false)):
				pj["desloc"] = (pj["desloc"] as Vector2) + Vector2(float(cc["vx"]) * float(pj["frente"]), float(cc["vy"])) * DT
				if float(cc["alcance"]) > 0.0 and absf((pj["desloc"] as Vector2).x) >= float(cc["alcance"]):
					fim = _magia_some(pj)
			# "Some se…"
			if not fim and int(pj["estado"]) == 0:
				var sai: Array = cc.get("some_se", [])
				var o: Vector2 = (pj["origem"] as Vector2) + (pj["desloc"] as Vector2)
				var corta: bool = false
				if sai.has("parede") and (o.x <= 0.0 or o.x >= Combate.LARGURA_CENARIO):
					corta = true
				if sai.has("chao"):
					var lf: Dictionary = _proj_camada(pj)
					if not lf.is_empty() and (pj["desloc"] as Vector2).y > 0.0 and o.y + (float(lf["y"]) + float(pj.get("dy", 0.0))) * float(pj["esc"]) >= Combate.CHAO_Y:
						corta = true
				if sai.has("dono_apanha") and [5, 6, 9, 12].has(int(dono.estado)):    # GOLPEADO, CAIDO, KO, GUARDA_QUEBRADA
					corta = true
				if corta:
					fim = _magia_some(pj)
		if not fim and int(pj["estado"]) == 0:
			inf = _ciclo_info(pj)
			if not inf.is_empty():
				var hurt_proj: Array = _proj_rects(pj, "proj_hurtbox")
				if not hurt_proj.is_empty():
					if _alguma_colide(alvo.hit_rects(), hurt_proj):
						fim = true
					for ot in projeteis:
						if ot != pj and ot["dono"] != dono and _alguma_colide(_proj_rects(ot, "proj_hitbox"), hurt_proj):
							fim = true
				if not fim and int(inf["fase"]) == 1 and int(pj["cd"]) <= 0 and _alguma_colide(_proj_rects(pj, "proj_hitbox"), alvo.hurt_rects()):
					var res: String = alvo.resultado_para(pj["golpe"])
					if res != "nada":
						_aplicar_acerto(dono, alvo, pj["golpe"], res)
						_som_magia(pj, "acertar")
						pj["acertos"] = int(pj["acertos"]) + 1
						if int(pj["acertos"]) >= int(cc.get("hits", 1)):
							pj["estado"] = 1               # gastou os acertos: toca a animação Acerto
							pj["t_est"] = 0
							fim = _ciclo_info(pj).is_empty()
						else:
							pj["cd"] = int(cc.get("intervalo", 12))
	# som de início do quadro (quando o quadro da magia muda)
	if not fim:
		var iv: Dictionary = _ciclo_info(pj)
		if not iv.is_empty():
			var chave: String = "%d:%d" % [int(iv["fase"]), int(iv["idx"])]
			if chave != str(pj["ult"]):
				pj["ult"] = chave
				_som_magia(pj, "inicio")
	pj["morto"] = fim


func _passo_projeteis_forge() -> void:
	for it in projeteis:
		var pj: Dictionary = it
		if not pj.get("forge", false):
			continue
		if pj.get("ciclo", false):
			_passo_magia_ciclo(pj)
			continue
		pj["t"] = int(pj["t"]) + 1
		var modo: String = str(pj["modo"])
		if modo != "fica":
			pj["desloc"] = (pj["desloc"] as Vector2) + Vector2(float(pj["vx"]) * float(pj["frente"]), float(pj["vy"])) * DT
		var n: int = (pj["cron"] as Array).size()
		var ox: float = (pj["origem"] as Vector2).x + (pj["desloc"] as Vector2).x
		var fim: bool = ox < -140.0 or ox > Combate.LARGURA_CENARIO + 140.0
		if modo == "fica" and int(pj["t"]) > int(pj.get("dur", 90)):
			fim = true
		if modo == "some" and int(pj["t"]) > n:
			fim = true
		if modo == "fica" and int(pj["t"]) > 360:
			fim = true
		if float(pj["alcance"]) > 0.0 and absf((pj["desloc"] as Vector2).x) >= float(pj["alcance"]):
			fim = true
		if n == 0:
			fim = true
		var dono = pj["dono"]
		var alvo = dono.oponente
		var hurt_proj: Array = _proj_rects(pj, "proj_hurtbox")
		# um golpe inimigo ou outra magia pode apagar este projétil
		if not hurt_proj.is_empty():
			if _alguma_colide(alvo.hit_rects(), hurt_proj):
				fim = true
			for ot in projeteis:
				if ot != pj and ot["dono"] != dono and _alguma_colide(_proj_rects(ot, "proj_hitbox"), hurt_proj):
					fim = true
		if not fim:
			var hits: Array = _proj_rects(pj, "proj_hitbox")
			if _alguma_colide(hits, alvo.hurt_rects()):
				var res: String = alvo.resultado_para(pj["golpe"])
				if res != "nada":
					_aplicar_acerto(dono, alvo, pj["golpe"], res)
					fim = true
		pj["morto"] = fim


func _passo_projeteis() -> void:
	_passo_projeteis_forge()
	var restantes: Array = []
	for it in projeteis:
		var pj: Dictionary = it
		if pj.get("forge", false):
			if not bool(pj.get("morto", false)):
				restantes.append(pj)
			continue
		pj["pos"] = (pj["pos"] as Vector2) + (pj["vel"] as Vector2) * DT
		pj["vida"] = int(pj["vida"]) - 1
		var dono = pj["dono"]
		var alvo = dono.oponente
		var r := Rect2((pj["pos"] as Vector2) - (pj["tam"] as Vector2) * 0.5, pj["tam"])
		var fora: bool = r.end.x < -80.0 or r.position.x > Combate.LARGURA_CENARIO + 80.0
		var g: Dictionary = pj["golpe"]
		if int(pj["vida"]) > 0 and not fora:
			if _alguma_colide([r], alvo.hurt_rects()):
				var res: String = alvo.resultado_para(g)
				if res != "nada":
					_aplicar_acerto(dono, alvo, g, res)
					continue
			restantes.append(pj)
	projeteis = restantes

func _desenhar_projeteis() -> void:
	for it in projeteis:
		var pj: Dictionary = it
		if pj.get("forge", false):
			_desenhar_projetil_forge(pj)
			continue
		var t: Vector2 = pj["tam"]
		var r: float = maxf(t.x, t.y) * 0.5
		draw_circle(pj["pos"], r, Color(1.0, 0.55, 0.15, 0.55))
		draw_circle(pj["pos"], r * 0.6, Color(1.0, 0.9, 0.5, 0.95))
		if _debug():
			draw_rect(Rect2((pj["pos"] as Vector2) - t * 0.5, t), Color(1.0, 0.3, 0.3), false, 2.0)

func _desenhar_projetil_forge(pj: Dictionary) -> void:
	var f: Dictionary = _proj_quadro(pj)
	var o: Vector2 = (pj["origem"] as Vector2) + (pj["desloc"] as Vector2)
	var esc: float = float(pj["esc"])
	var mg: Variant = f.get("magia", null) if not f.is_empty() else null
	var mcam: Dictionary = pj.get("magia_cam", {})
	var ccron: Array = mcam.get("cron", [])
	if not ccron.is_empty():
		# Camada da magia do arquivo: toca em repetição a partir do tick em que foi solta.
		var lf: Dictionary = _proj_camada(pj)
		if not lf.is_empty() and str(lf["sprite"]) != "":
			var tex_c: Texture2D = Sprites.textura(str(pj["pasta"]) + str(lf["sprite"]))
			if tex_c != null:
				var pos_c: Vector2 = o + Vector2(float(lf["x"]) * float(pj["frente"]), float(lf["y"]) + float(pj.get("dy", 0.0))) * esc
				Sprites.desenhar(self, tex_c, pos_c, bool(pj["flip"]), Color.WHITE, esc)
	elif typeof(mg) == TYPE_DICTIONARY:
		var tex: Texture2D = Sprites.textura(str(pj["pasta"]) + str(mg["sprite"]))
		if tex != null:
			var pos: Vector2 = o + Vector2(float(mg["x"]) * float(pj["frente"]), float(mg["y"])) * esc
			Sprites.desenhar(self, tex, pos, bool(pj["flip"]), Color.WHITE, esc)
	else:
		draw_circle(o, 14.0 * esc, Color(1.0, 0.55, 0.15, 0.7))
	if _debug():
		for r in _proj_rects(pj, "proj_hitbox"):
			draw_rect(r, Color(1.0, 0.37, 0.69), false, 2.0)
		for r in _proj_rects(pj, "proj_hurtbox"):
			draw_rect(r, Color(0.13, 0.83, 0.93), false, 2.0)


# ---------- Entrada ----------

func _unhandled_input(ev: InputEvent) -> void:
	var st := ev as InputEventScreenTouch
	var sd := ev as InputEventScreenDrag
	if _modo_treino and treino.aberto:
		var clique := ev as InputEventMouseButton
		if st != null and not st.pressed:
			toques.erase(st.index)   # soltar com o menu aberto também conta, senão o botão fica "preso"
		if st != null and st.pressed:
			treino.toque(self, st.position)
		elif clique != null and clique.pressed and clique.button_index == MOUSE_BUTTON_LEFT:
			treino.toque(self, clique.position)
		return
	if st != null:
		if st.pressed:
			var p_st: Vector2 = st.position
			var alvo := _alvo_toque(p_st)
			toques[st.index] = {"alvo": alvo, "pos": p_st}
			if alvo == "RESET":
				_reiniciar_luta()
		else:
			toques.erase(st.index)
	elif sd != null:
		if toques.has(sd.index):
			toques[sd.index]["pos"] = sd.position

# Com controle conectado os botões de luta na tela somem (e deixam de receber toque).
func _modo_controle() -> bool:
	return has_node("/root/Config") and str(get_node("/root/Config").modo_efetivo()) == "controle"

func _alvo_toque(p: Vector2) -> String:
	if RECT_RESET.has_point(p):
		return "RESET"
	if _modo_controle():
		return ""
	if p.distance_to(DPAD_C) <= DPAD_R * 1.2:
		return "DPAD"
	var melhor := ""
	var menor: float = BOTAO_R * 1.25
	for k in BOTOES:
		var d: float = p.distance_to(BOTOES[k])
		if d < menor:
			menor = d
			melhor = str(k)
	return melhor

func _vec_dpad() -> Vector2:
	for idx in toques:
		if str(toques[idx]["alvo"]) == "DPAD":
			var pos_t: Vector2 = toques[idx]["pos"]
			var v: Vector2 = (pos_t - DPAD_C) / DPAD_R
			if v.length() < 0.25:
				return Vector2.ZERO
			return v.limit_length(1.0)
	return Vector2.ZERO

func _botoes_tocados() -> Dictionary:
	var r := {}
	for idx in toques:
		var alvo: String = str(toques[idx]["alvo"])
		if BOTOES.has(alvo):
			r[alvo] = true
	return r

# Direção digital: cada eixo é -1, 0 ou +1 (sem meio termo). Até metade do curso do analógico = centro.
# O personagem anda sempre na velocidade cheia, para o lado certo, e as 8 direções (1 a 9) são exatas.
const LIMIAR_DIRECAO := 0.5

func _digital(v: Vector2) -> Vector2:
	var x: float = clampf(v.x, -1.0, 1.0)
	var y: float = clampf(v.y, -1.0, 1.0)
	return Vector2(signf(x) if absf(x) >= LIMIAR_DIRECAO else 0.0, signf(y) if absf(y) >= LIMIAR_DIRECAO else 0.0)


func _dir_pad(dev: int) -> Vector2:
	var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
	if v.length() < 0.3:
		v = Vector2.ZERO
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT):
		v.x -= 1.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT):
		v.x += 1.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
		v.y -= 1.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
		v.y += 1.0
	return v.limit_length(1.0)

# Botões do controle, pelo mapa do jogador (Configurações > Controles).
func _entrada_pad(dev: int, jogador: int) -> Dictionary:
	if has_node("/root/Config"):
		return get_node("/root/Config").entrada_luta(dev, jogador)
	return {"LP": false, "LK": false, "SP": false, "SK": false, "BO": false, "ESQ": false, "QP": false, "QK": false}

func _entrada_p1() -> Dictionary:
	var pad := _entrada_pad(0, 1)
	var tocado := _botoes_tocados()
	var r := {}
	for k in TECLAS:
		r[k] = bool(pad.get(k, false)) or tocado.has(k)
	return r

# Combos de toque: LP+LK = ESQ (esquiva), SP+SK = BO (blow off).
# Também: LP+SP = QP (Quick Punch) e LK+SK = QK (Quick Kick) no controle. Na tela, QP e QK são
# botões próprios; se SP e QP (ou SK e QK) forem tocados juntos, vale o golpe normal.
func _logico(raw: Dictionary) -> Dictionary:
	var lp: bool = bool(raw["LP"])
	var lk: bool = bool(raw["LK"])
	var hp: bool = bool(raw["SP"])
	var hk: bool = bool(raw["SK"])
	var bo: bool = bool(raw["BO"])
	var esq: bool = bool(raw["ESQ"])
	var qp: bool = bool(raw["QP"]) and not hp
	var qk: bool = bool(raw["QK"]) and not hk
	if hp and hk:
		bo = true
		hp = false
		hk = false
	if lp and lk:
		esq = true
		lp = false
		lk = false
	if lp and hp:
		qp = true
		lp = false
		hp = false
	if lk and hk:
		qk = true
		lk = false
		hk = false
	return {"LP": lp, "LK": lk, "SP": hp, "SK": hk, "BO": bo, "ESQ": esq, "QP": qp, "QK": qk}

# Botão segurado não repete golpe. Ao iniciar um golpe, ou ao sair de um
# estado livre e voltar a um livre, os botões ainda segurados ficam mascarados
# até serem soltos.
func _passo_jogador(p, dir: Vector2, raw: Dictionary, mask: Dictionary) -> void:
	var logico: Dictionary = _logico(raw)
	var ap := {}
	for k in TECLAS:
		ap[k] = bool(logico[k]) and not bool(mask[k])
	var era_livre: bool = _livre(p.estado)
	p.atualizar(dir, ap)
	if era_livre != _livre(p.estado):
		for k in TECLAS:
			if bool(raw[k]) or bool(logico[k]):
				mask[k] = true
	for k in TECLAS:
		if not (bool(raw[k]) or bool(logico[k])):
			mask[k] = false

func _livre(est: int) -> bool:
	return est == Personagem.Estado.PARADO or est == Personagem.Estado.ANDANDO or est == Personagem.Estado.PULANDO or est == Personagem.Estado.DEFENDENDO

func _mascara_vazia() -> Dictionary:
	var d := {}
	for k in TECLAS:
		d[k] = false
	return d

# ---------- Combate ----------

func _reiniciar_luta() -> void:
	var centro: float = Combate.LARGURA_CENARIO * 0.5
	p1.resetar(centro - 170.0, true)
	p2.resetar(centro + 170.0, false)
	_cam_x = centro
	_dist_ant = 340.0
	_pos_ant = [p1.pos.x, p2.pos.x]
	_cam_zoom = _zoom_alvo(340.0, 0.0)
	_zoom_fx = 0.0
	_zoom_fx_alvo = 0.0
	_zfx_ant = [{}, {}]
	_definir_paredes()
	p1.oponente = p2
	p2.oponente = p1
	mask1 = _mascara_vazia()
	mask2 = _mascara_vazia()
	# Reiniciar/começar: botão que já está apertado (controle) fica mascarado até soltar, e toques antigos somem.
	toques.clear()
	if has_node("/root/Config"):
		var seg1: Dictionary = _entrada_pad(0, 1)
		var seg2: Dictionary = _entrada_pad(1, 2)
		for k in TECLAS:
			mask1[k] = bool(seg1.get(k, false))
			mask2[k] = bool(seg2.get(k, false))
	ko_t = 0
	projeteis.clear()
	rastros.clear()

func _resolver_combate(atk, dfn) -> void:
	if not atk.hitbox_ativa() or not atk.pode_acertar():
		return
	var g: Dictionary = atk.golpe_do_hit()
	if not _alguma_colide(atk.hit_rects(), dfn.hurt_rects()):
		return
	var res: String = dfn.resultado_para(g)
	if res == "nada":
		return
	atk.golpe_acertou = true
	atk._run_acertado = maxi(atk.run_atual(), 0)
	_aplicar_acerto(atk, dfn, g, res)
	if res == "acerto" or res == "bloqueio":
		atk.iniciar_recuo(res)

# Agarrão: a throwbox (quadro "active") pega se tocar o corpo (pushbox) do oponente que está no
# chão e não está em esquiva, caído, levantando, em parry ou KO. Agarrão ignora bloqueio e causa o
# dano/hit do próprio golpe como um acerto normal.
func _resolver_agarrao(atk, dfn) -> void:
	if atk.golpe_acertou:
		return
	var tb: Array = atk.throw_rects()
	if tb.is_empty() or dfn.no_chao:
		return
	if dfn.imune_agora() or dfn.esquivando_invulneravel() or dfn.estado in [Personagem.Estado.LEVANTANDO, Personagem.Estado.CAIDO, Personagem.Estado.PARRY, Personagem.Estado.KO]:
		return
	if not _alguma_colide(tb, [dfn.corpo_rect()]):
		return
	atk.golpe_acertou = true
	_aplicar_acerto(atk, dfn, atk.golpe_atual, "acerto")
	atk.iniciar_recuo("acerto")

# Resultado de um golpe (ou magia) que encostou no defensor: parry, bloqueio ou dano.
func _aplicar_acerto(atk, dfn, g: Dictionary, res: String) -> void:
	if res == "parry":
		dfn.receber_parry(g)
		return
	if res == "bloqueio":
		atk.emitir_sons_golpe("bloqueado")
		dfn.receber_bloqueio(g)
		return
	atk.emitir_sons_golpe("acertar")
	atk.cobrar_custo_pendente(g)
	if Personagem.dano_do_golpe(g) > 0.0:
		atk.dano_sem_revide = 0.0
	var escala: float = maxf(0.5, 1.0 - 0.1 * float(atk.combo))
	var dano: float = Personagem.dano_do_golpe(g) * escala
	if dfn.armadura_ativa() and dfn.vida - dano > 0.0:
		# armadura: leva o dano, mas não trava nem interrompe o movimento
		dfn.vida -= dano
		atk.combo += 1
		atk.janela_combo = Personagem.JANELA_COMBO
		return
	var vida_antes: float = dfn.vida
	# Primeiro acerto de um combo zera a barra de dano do defensor.
	if atk.combo == 0:
		dfn.dano_combo = 0.0
	dfn.receber_acerto(g, dano)
	dfn.dano_combo += vida_antes - dfn.vida
	atk.combo += 1
	atk.janela_combo = Personagem.JANELA_COMBO
	if str(g["carga"]) != "" and float(g["energia_ganha"]) > 0.0:
		atk.barra.ganhar(float(g["energia_ganha"]) * Barra.ESCALA_LEGADO)
	# Valor fixo dos Padrões da Forge: todo golpe que acerta enche a mesma % da barra (golpes que já enchem por conta própria ficam de fora).
	var fixo: float = float(atk._cfg("barra").get("ganho_fixo", 0.0))
	if fixo > 0.0 and not bool(g.get("barra_enche", false)) and Barra.custo_do_golpe(g) <= 0.0:   # golpe que GASTA barra não enche
		atk.barra.encher(fixo)

# Combo para de contar quando a janela do último acerto acaba.
func _expirar_combos() -> void:
	_expirar_combo(p1, p2)
	_expirar_combo(p2, p1)

func _expirar_combo(atk, dfn) -> void:
	if atk.janela_combo <= 0:
		return
	atk.janela_combo -= 1
	if atk.janela_combo == 0:
		atk.combo = 0
		dfn.dano_combo = 0.0

# Pushbox: os corpos não se atravessam; somente a esquiva pelo botão ESQ atravessa o oponente.
var _lado_corpos: bool = true   # último lado conhecido (p1 à esquerda?), para quando as posições empatam

func _separar_corpos() -> void:
	if p1.esquivando_invulneravel() or p2.esquivando_invulneravel():
		return
	var a: Rect2 = p1.corpo_rect()
	var b: Rect2 = p2.corpo_rect()
	if not a.intersects(b):
		return
	# Quem está de cada lado vem da posição dos personagens (não do centro das caixas, que muda por quadro):
	# senão uma caixa que "pula" fazia o empurrão inverter e um atravessava o outro.
	var a_esq: bool = p1.pos.x < p2.pos.x if absf(p1.pos.x - p2.pos.x) > 0.5 else _lado_corpos
	_lado_corpos = a_esq
	var falta: float = (a.end.x - b.position.x) if a_esq else (b.end.x - a.position.x)
	if falta <= 0.0:
		return
	var s: float = 1.0 if a_esq else -1.0
	var n1: float = clampf(p1.pos.x - s * falta * 0.5, Combate.LIMITE_ESQ, Combate.LIMITE_DIR)
	var sobra1: float = (p1.pos.x - s * falta * 0.5) - n1
	var n2: float = clampf(p2.pos.x + s * falta * 0.5 - sobra1, Combate.LIMITE_ESQ, Combate.LIMITE_DIR)
	var sobra2: float = (p2.pos.x + s * falta * 0.5 - sobra1) - n2
	p1.pos = Vector2(clampf(n1 - sobra2, Combate.LIMITE_ESQ, Combate.LIMITE_DIR), p1.pos.y)
	p2.pos = Vector2(n2, p2.pos.y)


# ---------- Câmera de luta ----------

# Zoom para enquadrar os dois: de ZOOM_MIN (longe, tela cheia) a ZOOM_MAX (perto).
# alt = altura do mais alto dos dois acima do chão: quem pula faz a câmera abrir um pouco (o zoom em si
# nunca passa de ZOOM_MIN, que é a tela inteira).
func _zoom_alvo(dist: float, alt: float = 0.0) -> float:
	var z: float = VIEW_W / (dist + 2.0 * Combate.CAM_MARGEM)
	z /= 1.0 + maxf(alt, 0.0) * Combate.CAM_ALT_K / VIEW_H
	return clampf(z, Combate.ZOOM_MIN, Combate.ZOOM_MAX)


# Altura do lutador mais alto acima do chão (px).
func _altura_pulo() -> float:
	return maxf(Combate.CHAO_Y - minf(p1.pos.y, p2.pos.y), 0.0)


# Segue o meio dos dois e ajusta o zoom com suavidade. A velocidade do zoom cresce com a rapidez com que
# eles se aproximam ou se afastam.
func _atualizar_camera() -> void:
	var dist: float = absf(p1.pos.x - p2.pos.x)
	var rapidez: float = absf(dist - _dist_ant) / DT
	_dist_ant = dist
	var k_zoom: float = minf(Combate.CAM_ZOOM_K + rapidez * Combate.CAM_ZOOM_VEL, Combate.CAM_ZOOM_K_MAX)
	var alt: float = _altura_pulo()
	_cam_zoom += (_zoom_alvo(dist, alt) - _cam_zoom) * (1.0 - exp(-k_zoom * DT))
	var meio: float = (p1.pos.x + p2.pos.x) * 0.5
	_cam_x += (meio - _cam_x) * (1.0 - exp(-Combate.CAM_POS_K * DT))
	# A câmera obedece aos lutadores, nunca o contrário: o zoom nunca fica mais fechado do que o
	# necessário para mostrar os dois, e o centro é limitado para os dois continuarem na tela.
	_cam_zoom = minf(_cam_zoom, _zoom_alvo(dist, 0.0))   # (a altura só abre o zoom; o limite de enquadrar os dois é horizontal)
	var meia: float = VIEW_W / _cam_zoom * 0.5
	var minx: float = minf(p1.pos.x, p2.pos.x)
	var maxx: float = maxf(p1.pos.x, p2.pos.x)
	var m: float = Combate.MARGEM_TELA / _cam_zoom
	var lo: float = maxx + m - meia
	var hi: float = minx - m + meia
	if lo <= hi:
		_cam_x = clampf(_cam_x, lo, hi)
	_cam_x = clampf(_cam_x, meia, Combate.LARGURA_CENARIO - meia)
	_definir_paredes()


# As paredes da luta são as bordas visíveis da câmera (com a margem da tela), limitadas ao cenário.
func _definir_paredes() -> void:
	var meia2: float = VIEW_W / _cam_zoom * 0.5
	var m2: float = Combate.MARGEM_TELA / _cam_zoom
	var esq: float = maxf(_cam_x - meia2 + m2, Combate.LIMITE_ESQ)
	var dir: float = minf(_cam_x + meia2 - m2, Combate.LIMITE_DIR)
	for p in [p1, p2]:
		p.parede_esq = esq
		p.parede_dir = dir


# Canto de cima e à esquerda da área vista, no mundo. A base da tela fica presa à base do cenário.
func _cam_canto() -> Vector2:
	var z: float = _zoom_visivel()
	return Vector2(_cam_x - VIEW_W / z * 0.5, VIEW_H * (1.0 - 1.0 / z)) + _tremida_off


# Tremida da câmera (bloco Tremida da Forge): desloca só o desenho; as paredes e os lutadores não são afetados.
var _tremida_off: Vector2 = Vector2.ZERO


func _atualizar_tremida() -> void:
	var f: float = maxf(p1.tremida_tick(), p2.tremida_tick())
	if f <= 0.0:
		_tremida_off = Vector2.ZERO
		return
	_tremida_off = Vector2(randf_range(-f, f), randf_range(-f, f))


# Zoom que aparece na tela: o da câmera (que enquadra os dois) mais o efeito de zoom dos golpes.
# As paredes da luta usam só o zoom da câmera, para o efeito não empurrar ninguém.
func _zoom_visivel() -> float:
	return minf(_cam_zoom * (1.0 + _zoom_fx), maxf(ZOOM_FX_MAX, _cam_zoom))


# Pico da curva do zoom (fração): quanto fica aplicado ao fim do efeito quando ele mantém / remove.
func _zoom_pico(z: Dictionary) -> float:
	var m: float = 0.0
	for pt in z["curva"]:
		m = maxf(m, float(pt[1]))
	return m * float(z["intens"])


# Lê o bloco Zoom do golpe de cada lutador: zoom in segue a curva; zoom out tira o zoom que estava ativo.
func _atualizar_zoom_fx() -> void:
	var ps: Array = [p1, p2]
	for k in range(2):
		var z: Dictionary = ps[k].zoom_tick()
		var ant: Dictionary = _zfx_ant[k]
		if not z.is_empty():
			var c: float = Formato.curva_valor(z["curva"], float(z["u"]))
			if int(z["modo"]) == 0:
				_zoom_fx_alvo = c * float(z["intens"])
			else:
				if ant.is_empty() or int(ant["modo"]) != 1:
					_zoom_fx_out_de = _zoom_fx_alvo
				_zoom_fx_alvo = _zoom_fx_out_de * (1.0 - clampf(c * float(z["intens"]), 0.0, 1.0))
		elif not ant.is_empty():
			if int(ant["modo"]) == 0:
				_zoom_fx_alvo = _zoom_pico(ant) if bool(ant["mantem"]) else 0.0
			else:
				_zoom_fx_alvo = _zoom_fx_out_de * (1.0 - clampf(_zoom_pico(ant), 0.0, 1.0))
		_zfx_ant[k] = z
	_zoom_fx += (_zoom_fx_alvo - _zoom_fx) * (1.0 - exp(-12.0 * DT))


func _xform_camera() -> Transform2D:
	var zv: float = _zoom_visivel()
	return Transform2D(Vector2(zv, 0.0), Vector2(0.0, zv), -_cam_canto() * zv)


# Distância máxima entre os dois = o que cabe na tela com o zoom mais aberto. Quem se afasta além disso
# é barrado na hora; o outro lutador NÃO é empurrado e a câmera não participa (ela só acompanha).
func _limitar_distancia() -> void:
	var maxd: float = VIEW_W / Combate.ZOOM_MIN - 2.0 * Combate.MARGEM_TELA
	var d: float = p1.pos.x - p2.pos.x
	var excesso: float = absf(d) - maxd
	if excesso > 0.0:
		var s1: float = signf(d)   # lado de p1 em relação a p2
		var a1: float = maxf((p1.pos.x - _pos_ant[0]) * s1, 0.0)    # quanto p1 se afastou neste tick
		var a2: float = maxf((p2.pos.x - _pos_ant[1]) * -s1, 0.0)   # quanto p2 se afastou neste tick
		var soma: float = a1 + a2
		var parte1: float = 0.5 if soma <= 0.001 else a1 / soma
		p1.pos.x -= s1 * excesso * parte1
		p2.pos.x += s1 * excesso * (1.0 - parte1)
	_pos_ant = [p1.pos.x, p2.pos.x]


# ---------- Desenho ----------

func _draw() -> void:
	# O mundo (cenário e lutadores) passa pela câmera; o HUD e os controles ficam fixos na tela.
	Sprites.base = _xform_camera()
	draw_set_transform_matrix(Sprites.base)
	_desenhar_luta()
	Sprites.base = Transform2D.IDENTITY
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if not _modo_treino or treino.hud_ligado():
		_desenhar_hud()
	if _modo_treino:
		treino.desenhar_dados(self)
	_desenhar_controles()
	if aviso != "":
		_texto(aviso, Vector2(20.0, 520.0), 12, Color(1.0, 0.8, 0.5))
	if _modo_treino:
		treino.desenhar(self)

func _texto(s: String, pos: Vector2, tam: int = 14, cor: Color = Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tam, cor)

func _texto_dir(s: String, pos: Vector2, largura: float, tam: int = 14, cor: Color = Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, pos, s, HORIZONTAL_ALIGNMENT_RIGHT, largura, tam, cor)

func _texto_c(r: Rect2, s: String, tam: int = 14, cor: Color = Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + tam * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, tam, cor)

func _botao(r: Rect2, s: String, ativo: bool = false) -> void:
	draw_rect(r, Color(0.25, 0.35, 0.55) if ativo else Color(0.16, 0.16, 0.22))
	draw_rect(r, Color(0.6, 0.6, 0.7), false, 1.0)
	_texto_c(r, s, 13)

func _desenhar_luta() -> void:
	if _cenario != null:
		draw_texture_rect(_cenario, Rect2(0.0, 0.0, Combate.LARGURA_CENARIO, VIEW_H), false)
	else:
		draw_rect(Rect2(0.0, 0.0, Combate.LARGURA_CENARIO, VIEW_H), Color(0.09, 0.09, 0.12))
		draw_rect(Rect2(0.0, Combate.CHAO_Y, Combate.LARGURA_CENARIO, VIEW_H - Combate.CHAO_Y), Color(0.18, 0.16, 0.2))
		draw_line(Vector2(0.0, Combate.CHAO_Y), Vector2(Combate.LARGURA_CENARIO, Combate.CHAO_Y), Color(0.5, 0.5, 0.6), 2.0)
	_desenhar_rastros()
	# Quem está atacando é desenhado por cima de quem está apanhando (ou só parado); sem diferença, o P2 fica por cima como antes.
	var p1_por_cima: bool = p1.estado == Personagem.Estado.ATACANDO and p2.estado != Personagem.Estado.ATACANDO
	if p1_por_cima:
		_desenhar_personagem(p2, Color(1.0, 0.45, 0.2), dados2, pasta2)
		_desenhar_personagem(p1, Color(0.3, 0.6, 1.0), dados1, pasta1)
	else:
		_desenhar_personagem(p1, Color(0.3, 0.6, 1.0), dados1, pasta1)
		_desenhar_personagem(p2, Color(1.0, 0.45, 0.2), dados2, pasta2)
	_desenhar_projeteis()
	if _debug():
		_desenhar_debug(p1)
		_desenhar_debug(p2)

func _debug() -> bool:
	return has_node("/root/Config") and bool(get_node("/root/Config").debug_hitboxes)

# Sprite do momento: do golpe (cronograma de frames) ou da animação do estado.
func _textura_atual(p, dados: Dictionary, pasta: String) -> Texture2D:
	if dados.is_empty():
		return null
	if p.tem_forge():
		var qf: Dictionary = p.quadro_forge()
		if not qf.is_empty():
			return Sprites.textura(pasta + str(qf["sprite"]))
	var lista: Array = []
	var i: int = -1
	if p.estado == Personagem.Estado.ATACANDO and not p.golpe_atual.is_empty():
		lista = p.golpe_atual["frames"]
		i = Formato.indice_no_tempo(p.golpe_atual, p.tempo)
	else:
		var slot: String = p.slot_animacao()
		var sprites: Dictionary = dados["sprites"]
		lista = sprites.get(slot, [])
		if lista.is_empty():
			lista = sprites.get("parado", [])
			i = Formato.indice_ciclo(lista.size(), p.relogio)
		elif Formato.SLOTS_EM_CICLO.has(slot):
			i = Formato.indice_ciclo(lista.size(), p.relogio)
		else:
			i = Formato.indice_proporcional(lista.size(), p.tempo, p.duracao)
	if lista.is_empty() and p.estado == Personagem.Estado.ATACANDO:
		var sprites2: Dictionary = dados["sprites"]
		lista = sprites2.get("parado", [])
		i = Formato.indice_ciclo(lista.size(), p.relogio)
	return Sprites.textura(Sprites.caminho_quadro(pasta, lista, i))

func _desenhar_personagem(p, base: Color, dados: Dictionary, pasta: String) -> void:
	var tex: Texture2D = _textura_atual(p, dados, pasta)
	var alfa: float = 1.0
	# Flatline: o personagem inteiro pisca vermelho.
	var pisca: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 70.0) if p.flatline else 0.0
	var visual_direita: bool = p.direita != (str(dados.get("olhando", "direita")) == "esquerda")
	var cor_p: Color = Color(1.0, 1.0 - 0.75 * pisca, 1.0 - 0.75 * pisca, alfa)
	var qf: Dictionary = p.quadro_forge() if p.tem_forge() else {}
	var mg: Variant = qf.get("magia", null) if not qf.is_empty() else null
	var ma: Dictionary = p.magia_anexada()   # camada da magia (linha do tempo própria), presa ao corpo
	var ocultar: bool = (typeof(mg) == TYPE_DICTIONARY and bool(mg["ocultar"])) or (not ma.is_empty() and bool(ma["ocultar"]))
	if tex != null:
		if not ocultar:
			var frente_s: float = 1.0 if p.direita else -1.0
			Sprites.desenhar(self, tex, p.pos + Vector2(float(qf.get("dx", 0)) * frente_s, float(qf.get("dy", 0))) * p.escala_sprite, visual_direita, cor_p, p.escala_sprite)
		if not ma.is_empty() and str(ma["sprite"]) != "":
			var tm_c: Texture2D = Sprites.textura(pasta + str(ma["sprite"]))
			if tm_c != null:
				var frente_c: float = 1.0 if p.direita else -1.0
				Sprites.desenhar(self, tm_c, p.pos + Vector2((float(ma["x"]) + float(qf.get("dx", 0))) * frente_c, float(ma["y"]) + float(qf.get("dy", 0))) * p.escala_sprite, visual_direita, cor_p, p.escala_sprite)
		# magia ainda presa ao corpo (formato antigo, dentro do quadro): só até o frame em que ela se solta
		var move: Dictionary = p.move_resolvido(p.nome_move()) if not qf.is_empty() else {}
		var solta: int = int(move.get("solta", -1)) if not move.is_empty() else -1
		if typeof(mg) == TYPE_DICTIONARY and (solta < 0 or int(qf["i"]) < solta):
			var tm: Texture2D = Sprites.textura(pasta + str(mg["sprite"]))
			if tm != null:
				var frente: float = 1.0 if p.direita else -1.0
				Sprites.desenhar(self, tm, p.pos + Vector2(float(mg["x"]) * frente, float(mg["y"])) * p.escala_sprite, visual_direita, cor_p, p.escala_sprite)
		return
	# Sem sprite: caixa de cor no lugar do personagem.
	var est: int = p.estado
	var cor: Color = base
	if est == Personagem.Estado.GOLPEADO:
		cor = base.lerp(Color.WHITE, 0.5)
	elif est == Personagem.Estado.CAIDO:
		cor = base.darkened(0.4)
	elif est == Personagem.Estado.ATACANDO:
		cor = base.lightened(0.3)
	elif est == Personagem.Estado.KO:
		cor = Color(0.3, 0.3, 0.3)
	elif est == Personagem.Estado.PARRY:
		cor = Color(0.4, 1.0, 0.6)
	elif est == Personagem.Estado.GUARDA_QUEBRADA:
		cor = Color(0.9, 0.4, 0.9)
	elif alfa < 1.0:
		cor = Color(base.r, base.g, base.b, alfa)
	if pisca > 0.0:
		cor = cor.lerp(Color(1.0, 0.1, 0.1), pisca)
	var c: Rect2 = p.corpo_rect()
	draw_rect(c, cor)
	draw_rect(c, Color(1.0, 1.0, 1.0, 0.8), false, 2.0)
	var frente: float = 1.0 if p.direita else -1.0
	draw_circle(Vector2(p.pos.x + frente * 14.0 * p.escala, p.pos.y - 96.0 * p.escala), 5.0, Color.WHITE)

# Modo debug: corpo (azul), hitbox do golpe (vermelho), janela de parry (verde) e dados.
func _desenhar_debug(p) -> void:
	var c: Rect2 = p.corpo_rect()
	draw_rect(c, Color(0.2, 0.5, 1.0, 0.25))
	draw_rect(c, Color(0.3, 0.6, 1.0, 0.9), false, 2.0)
	var hb: Rect2 = p.hitbox_rect()
	if hb.size.x > 0.0:
		draw_rect(hb, Color(1.0, 0.2, 0.2, 0.45))
		draw_rect(hb, Color(1.0, 0.3, 0.3, 1.0), false, 2.0)
	if p.tem_forge():
		var cores := {"hurtbox": Color(0.2, 0.5, 1.0), "hitbox": Color(1.0, 0.2, 0.2), "pushbox": Color(0.2, 0.8, 0.3),
			"throwbox": Color(1.0, 0.85, 0.1), "proxguard": Color(1.0, 0.55, 0.1), "armor": Color(0.7, 0.65, 0.85)}
		var qf: Dictionary = p.quadro_forge()
		for k in cores.keys():
			for r in p._rects_forge(qf, str(k)):
				draw_rect(r, Color(cores[k], 0.22))
				draw_rect(r, cores[k], false, 2.0)
	if p.parry_janela > 0:
		draw_rect(c.grow(6.0), Color(0.3, 1.0, 0.5, 0.9), false, 3.0)
	draw_circle(p.pos, 3.0, Color.YELLOW)
	var info: String = "%s  g:%d  pj:%d" % [p.nome_estado(), int(p.guarda), p.parry_janela]
	if p.tem_forge():
		# animação atual, tamanho do sprite (px) e escala: ajuda a achar sprite fora de proporção
		var qd: Dictionary = p.quadro_forge()
		if not qd.is_empty():
			info += "  %s %dx%d x%.2f" % [p.nome_move(), int(qd["w"]), int(qd["h"]), p.escala_sprite]
	if p.oponente != null:
		info += "  dist:%d" % int(round(p.distancia_corpos_px()))   # vão entre as pushboxes, em px do sprite (é o número da condição de distância)
	_texto(info, Vector2(p.pos.x - 50.0, c.position.y - 8.0), 11, Color(1.0, 1.0, 0.6))

func _desenhar_hud() -> void:
	var r1 := Rect2(20.0, 60.0, 410.0, 16.0)
	var r2 := Rect2(530.0, 60.0, 410.0, 16.0)
	_barra_vida(r1, p1, false, COR_P1, COR_P1_FUNDO)
	_barra_vida(r2, p2, true, COR_P2, COR_P2_FUNDO)
	_barra_energia(Rect2(20.0, 82.0, 300.0, 8.0), p1, false)
	_barra_energia(Rect2(640.0, 82.0, 300.0, 8.0), p2, true)
	_barra_guarda(Rect2(20.0, 94.0, 300.0, 6.0), p1, false)
	_barra_guarda(Rect2(640.0, 94.0, 300.0, 6.0), p2, true)
	_barra_pulse(Rect2(20.0, 104.0, 300.0, 6.0), p1, false)
	_barra_pulse(Rect2(640.0, 104.0, 300.0, 6.0), p2, true)
	_avisos(p1, 20.0, false)
	_avisos(p2, 530.0, true)
	_texto(nome_p1, Vector2(20.0, 54.0), 14)
	_texto_dir(nome_p2, Vector2(530.0, 54.0), 410.0, 14)
	_texto(p1.nome_estado(), Vector2(20.0, 110.0), 12, Color(0.8, 0.8, 0.8))
	_texto_dir(p2.nome_estado(), Vector2(530.0, 110.0), 410.0, 12, Color(0.8, 0.8, 0.8))
	if p1.combo > 1:
		_texto("%d hits" % p1.combo, Vector2(20.0, 130.0), 16, Color(1.0, 0.9, 0.3))
	if p2.combo > 1:
		_texto_dir("%d hits" % p2.combo, Vector2(530.0, 130.0), 410.0, 16, Color(1.0, 0.9, 0.3))
	_botao(RECT_RESET, "RESET")
	if p1.estado == Personagem.Estado.KO or p2.estado == Personagem.Estado.KO:
		draw_string(ThemeDB.fallback_font, Vector2(0.0, 220.0), "K.O.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, Color(1.0, 0.3, 0.3))

# Barra de vida com a barra de dano ATRÁS dela.
# Ordem: fundo, faixa amarela fina (dano do combo), vida por cima.
# A faixa aparece só entre a vida atual e a vida que o defensor tinha antes do combo.
# Some quando o combo para de contar (_expirar_combo zera dano_combo).
func _barra_vida(r: Rect2, p, da_direita: bool, cor: Color, fundo: Color) -> void:
	draw_rect(r, fundo)
	var atual: float = clampf(float(p.vida) / Personagem.VIDA_MAX, 0.0, 1.0)
	var antes: float = clampf((float(p.vida) + float(p.dano_combo)) / Personagem.VIDA_MAX, 0.0, 1.0)
	if float(p.dano_combo) > 0.0 and antes > atual:
		draw_rect(_faixa_dano(r, atual, antes, da_direita), COR_DANO)
	var w: float = r.size.x * atual
	var x: float = r.position.x + (r.size.x - w if da_direita else 0.0)
	draw_rect(Rect2(x, r.position.y, w, r.size.y), cor)
	draw_rect(r, Color(1.0, 1.0, 1.0, 0.8), false, 1.0)

# Faixa fina, centralizada na altura da barra, entre a proporção atual (de)
# e a proporção de antes do combo (ate).
func _faixa_dano(r: Rect2, de: float, ate: float, da_direita: bool) -> Rect2:
	var x0: float
	var x1: float
	if da_direita:
		x0 = r.position.x + r.size.x * (1.0 - ate)
		x1 = r.position.x + r.size.x * (1.0 - de)
	else:
		x0 = r.position.x + r.size.x * de
		x1 = r.position.x + r.size.x * ate
	var h: float = r.size.y * FRACAO_FAIXA_DANO
	var y: float = r.position.y + (r.size.y - h) * 0.5
	return Rect2(x0, y, x1 - x0, h)

func _barra_energia(r: Rect2, p, da_direita: bool) -> void:
	draw_rect(r, Color(0.15, 0.15, 0.2))
	# Cada 20% enche uma barra: a faixa mostra só o que falta para a próxima, e o NÚMERO ao lado diz quantas barras cheias (5 = MAX).
	var estoque: float = maxf(1.0, float(Barra.ESTOQUE))
	var cheias: int = p.barra.estoques_disponiveis()
	var cheia_max: bool = cheias >= Barra.ESTOQUES_MAX
	var prop: float = 1.0 if cheia_max else clampf((float(p.barra.valor) - float(cheias) * estoque) / estoque, 0.0, 1.0)
	var w: float = r.size.x * prop
	var x: float = r.position.x + (r.size.x - w if da_direita else 0.0)
	draw_rect(Rect2(x, r.position.y, w, r.size.y), Color(1.0, 0.7, 0.2) if not cheia_max else Color(1.0, 0.85, 0.3))
	draw_rect(r, Color(1.0, 1.0, 1.0, 0.6), false, 1.0)
	var txt: String = "MAX" if cheia_max else str(cheias)
	var cor_n: Color = Color(1.0, 0.8, 0.3) if cheias > 0 else Color(0.6, 0.6, 0.65)
	if da_direita:
		_texto_dir(txt, Vector2(r.position.x - 48.0, r.position.y + r.size.y), 40.0, 16, cor_n)
	else:
		_texto(txt, Vector2(r.end.x + 8.0, r.position.y + r.size.y), 16, cor_n)

# Barra de defesa: azul-claro; vermelha enquanto a guarda está quebrada.
func _barra_guarda(r: Rect2, p, da_direita: bool) -> void:
	draw_rect(r, Color(0.12, 0.15, 0.2))
	var prop: float = clampf(float(p.guarda) / Personagem.GUARDA_MAX, 0.0, 1.0)
	var w: float = r.size.x * prop
	var x: float = r.position.x + (r.size.x - w if da_direita else 0.0)
	var quebrada: bool = p.estado == Personagem.Estado.GUARDA_QUEBRADA
	draw_rect(Rect2(x, r.position.y, w, r.size.y), Color(1.0, 0.3, 0.3) if quebrada else Color(0.4, 0.8, 1.0))
	draw_rect(r, Color(1.0, 1.0, 1.0, 0.5), false, 1.0)

# Barra PULSE (Quick). Cheia vira FLATLINE.
func _barra_pulse(r: Rect2, p, da_direita: bool) -> void:
	draw_rect(r, Color(0.12, 0.12, 0.15))
	var prop: float = clampf(float(p.pulse) / 100.0, 0.0, 1.0)
	var w: float = r.size.x * prop
	var x: float = r.position.x + (r.size.x - w if da_direita else 0.0)
	var cor: Color = Color(0.2, 0.9, 0.8).lerp(Color(1.0, 0.2, 0.2), prop)
	draw_rect(Rect2(x, r.position.y, w, r.size.y), cor)
	draw_rect(r, Color(1.0, 1.0, 1.0, 0.5), false, 1.0)
	var rotulo: String = "FLATLINE" if p.flatline else "PULSE"
	var cor_t: Color = Color(1.0, 0.3, 0.3) if p.flatline else Color(0.7, 0.9, 0.9)
	if da_direita:
		_texto_dir(rotulo, Vector2(r.position.x, r.end.y + 12.0), r.size.x, 11, cor_t)
	else:
		_texto(rotulo, Vector2(r.position.x, r.end.y + 12.0), 11, cor_t)

func _avisos(p, x: float, da_direita: bool) -> void:
	var texto: String = ""
	var cor: Color = Color.WHITE
	if p.parry_aviso > 0:
		texto = "JUST DEFENSE!"
		cor = Color(0.4, 1.0, 0.6)
	elif p.estado == Personagem.Estado.GUARDA_QUEBRADA:
		texto = "GUARD BREAK"
		cor = Color(1.0, 0.4, 0.4)
	if texto == "":
		return
	if da_direita:
		_texto_dir(texto, Vector2(x, 150.0), 410.0, 16, cor)
	else:
		_texto(texto, Vector2(x, 150.0), 16, cor)

func _desenhar_controles() -> void:
	if _modo_controle():
		return
	var tocado := _botoes_tocados()
	draw_circle(DPAD_C, DPAD_R, Color(1.0, 1.0, 1.0, 0.1))
	var dv: Vector2 = _vec_dpad()
	draw_circle(DPAD_C + dv * DPAD_R * 0.6, 26.0, Color(1.0, 1.0, 1.0, 0.4 if dv != Vector2.ZERO else 0.15))
	for k in BOTOES:
		var c: Vector2 = BOTOES[k]
		draw_circle(c, BOTAO_R, Color(1.0, 1.0, 1.0, 0.35 if tocado.has(k) else 0.12))
		draw_string(ThemeDB.fallback_font, c + Vector2(-BOTAO_R, 5.0), str(k), HORIZONTAL_ALIGNMENT_CENTER, BOTAO_R * 2.0, 14, Color(1.0, 1.0, 1.0, 0.8))
