extends RefCounted

# Menu de pausa do modo treino (estilo KOF XV). Abre pelo botão MENU durante o treino.
# Aqui ficam: o que o P2 (o boneco de treino) faz sozinho, opções de exibição e barras, e a lista de comandos.
# Os ajustes valem só enquanto a luta estiver aberta (não são salvos em arquivo).
# A Luta desenha este menu por cima de tudo e manda os toques para cá. Não mexe no combate em si:
# só devolve a entrada do P2 (entrada_p2) e ajusta vida/barra dos lutadores (passo).

const Personagem = preload("res://engine/nucleo/Personagem.gd")
const VIEW_W := 960.0
const PAINEL := Rect2(50.0, 24.0, 860.0, 452.0)
const LINHA_Y0 := 92.0
const LINHA_H := 40.0
const VAL_X := 500.0        # onde começa a coluna dos valores
const VAL_W := 340.0

const ACOES := ["Nenhuma", "Pular", "Agachar", "Esquivar", "Andar para frente", "Andar para trás"]
const GOLPES := ["Nenhum", "Soco fraco (LP)", "Chute fraco (LK)", "Soco forte (HP)", "Chute forte (HK)", "Blow Off (BO)", "Quick Punch (QP)", "Quick Kick (QK)", "Quick Blow Off (QB)"]
const GOLPES_TECLA := ["", "LP", "LK", "HP", "HK", "BO", "QP", "QK", "QB"]
const INTERVALOS := ["1,0 s", "1,5 s", "2,0 s", "2,5 s", "3,0 s", "4,0 s", "5,0 s"]
const INTERVALOS_TICKS := [60, 90, 120, 150, 180, 240, 300]
const DEFESAS := ["Nenhuma", "Em pé", "Agachado"]
const CONTRA := ["Desligado", "Guard Cancel ao bloquear"]
const RECUP := ["Normal", "Levantar sempre (Recovery)"]
const CPU_OP := ["Desligada", "Nível 1 (fácil)", "Nível 2", "Nível 3", "Nível 4", "Nível 5 (difícil)"]
const LIGADO := ["Desligado", "Ligado"]
const HUD_OP := ["Ligado", "Desligado"]
const VIDA_OP := ["Normal", "Recuperação automática"]
const FORCA_OP := ["Normal", "Recuperação automática", "Infinita"]

# Cada página: lista de itens. tipo "op" = opção que troca de valor ao tocar; "btn" = botão de ação.
const PAGINAS := [
	{"titulo": "TREINO", "itens": [
		{"k": "reiniciar", "t": "Reiniciar", "tipo": "btn", "rotulo": "Reiniciar posições e barras"},
		{"k": "cpu", "t": "CPU controla o P2", "tipo": "op", "ops": CPU_OP},
		{"k": "acao", "t": "Ação do P2 (repete sempre)", "tipo": "op", "ops": ACOES},
		{"k": "golpe", "t": "Golpe do P2 (repete)", "tipo": "op", "ops": GOLPES},
		{"k": "intervalo", "t": "Intervalo do golpe", "tipo": "op", "ops": INTERVALOS},
		{"k": "defesa", "t": "Defesa do P2", "tipo": "op", "ops": DEFESAS},
		{"k": "contra", "t": "Contra-ataque do P2", "tipo": "op", "ops": CONTRA},
		{"k": "recup", "t": "Recuperação do P2", "tipo": "op", "ops": RECUP}]},
	{"titulo": "EXIBIÇÃO E BARRAS", "itens": [
		{"k": "hud", "t": "Exibição do HUD", "tipo": "op", "ops": HUD_OP},
		{"k": "dados_principais", "t": "Dados principais", "tipo": "op", "ops": LIGADO},
		{"k": "dados_ataque", "t": "Dados de ataque", "tipo": "op", "ops": LIGADO},
		{"k": "vida1", "t": "Barra de vida J1", "tipo": "op", "ops": VIDA_OP},
		{"k": "vida2", "t": "Barra de vida J2", "tipo": "op", "ops": VIDA_OP},
		{"k": "forca1", "t": "Barra de força J1", "tipo": "op", "ops": FORCA_OP},
		{"k": "forca2", "t": "Barra de força J2", "tipo": "op", "ops": FORCA_OP}]},
]

const PadraoMenu := {"cpu": 0, "acao": 0, "golpe": 0, "intervalo": 3, "defesa": 0, "contra": 0, "recup": 0,
	"hud": 0, "dados_principais": 0, "dados_ataque": 0, "vida1": 0, "vida2": 0, "forca1": 0, "forca2": 0}

var aberto: bool = false
var pagina: int = 0
var lista: bool = false          # mostrando a lista de comandos
var lista_pag: int = 0
var cfg: Dictionary = PadraoMenu.duplicate()
var _t: int = 0                  # ticks desde que o treino começou (relógio do P2)
var _sem_apanhar: Array = [0, 0]
var maior_combo: int = 0
var maior_dano: float = 0.0
var _ultimo_toque: int = -1000
var _rects: Array = []           # [{rect, acao}] do desenho atual, para os toques


# ---------- Estado ----------

func hud_ligado() -> bool:
	return int(cfg["hud"]) == 0


func abrir() -> void:
	aberto = true
	lista = false


func fechar() -> void:
	aberto = false
	lista = false


func alternar() -> void:
	if aberto:
		fechar()
	else:
		abrir()


func restaurar_padrao() -> void:
	cfg = PadraoMenu.duplicate()
	_t = 0
	maior_combo = 0
	maior_dano = 0.0


# ---------- Entrada do P2 (boneco de treino) ----------

# Devolve {"dir": Vector2, "raw": {tecla: bool}} que a Luta junta com o controle do P2.
func entrada_p2(l) -> Dictionary:
	var raw := {}
	for k in l.TECLAS:
		raw[k] = false
	var dir := Vector2.ZERO
	var p2 = l.p2
	var livre: bool = p2.estado == Personagem.Estado.PARADO or p2.estado == Personagem.Estado.ANDANDO or p2.estado == Personagem.Estado.PULANDO
	var frente: float = 1.0 if p2.direita else -1.0
	var costas: float = -frente
	var golpe: String = GOLPES_TECLA[int(cfg["golpe"])]
	var ciclo: int = INTERVALOS_TICKS[int(cfg["intervalo"])]
	var pulso: bool = golpe != "" and livre and (_t % ciclo) < 3     # aperta por 3 ticks a cada ciclo
	# Defesa: segura para trás (e para baixo), menos no momento de atacar.
	var d: int = int(cfg["defesa"])
	if d > 0 and not pulso and p2.estado != Personagem.Estado.ATACANDO:
		dir = Vector2(costas, 1.0 if d == 2 else 0.0)
	# Ação repetida
	match int(cfg["acao"]):
		1:
			if livre:
				dir = Vector2(0.0, -1.0)
		2:
			dir = Vector2(dir.x, 1.0)
		3:
			if livre and (_t % ciclo) >= ciclo - 3:
				raw["ESQ"] = true
		4:
			if livre:
				dir = Vector2(frente, dir.y)
		5:
			if livre:
				dir = Vector2(costas, dir.y)
	if pulso:
		raw[golpe] = true
	if int(cfg["contra"]) == 1 and p2.estado == Personagem.Estado.DEFENDENDO:
		raw["BO"] = true
	if int(cfg["recup"]) == 1 and p2.estado == Personagem.Estado.CAIDO and (_t % 4) < 2:
		raw["ESQ"] = true
	return {"dir": dir, "raw": raw}


# Um tick do treino (a Luta chama depois do combate): relógio do P2, recuperações de vida e barra, estatísticas.
func passo(l) -> void:
	_t += 1
	var ps: Array = [l.p1, l.p2]
	for i in range(2):
		var p = ps[i]
		var ruim: bool = p.estado == Personagem.Estado.GOLPEADO or p.estado == Personagem.Estado.CAIDO or p.estado == Personagem.Estado.GUARDA_QUEBRADA or p.estado == Personagem.Estado.KO
		_sem_apanhar[i] = 0 if ruim else int(_sem_apanhar[i]) + 1
		if int(cfg["vida" + str(i + 1)]) == 1 and int(_sem_apanhar[i]) > 90 and p.estado != Personagem.Estado.KO:
			p.vida = minf(Personagem.VIDA_MAX, p.vida + 2.0)
		var f: int = int(cfg["forca" + str(i + 1)])
		if f == 1:
			p.barra.encher(0.35)
		elif f == 2:
			p.barra.valor = p.barra.maximo
	if l.p1.combo > maior_combo:
		maior_combo = l.p1.combo
	if l.p1.dano_combo > maior_dano:
		maior_dano = l.p1.dano_combo


# ---------- Toques ----------

func toque(l, pos: Vector2) -> void:
	var agora: int = Time.get_ticks_msec()
	if agora - _ultimo_toque < 120:
		return   # toque + mouse emulado chegam juntos: conta um só
	_ultimo_toque = agora
	for r in _rects:
		if (r["rect"] as Rect2).has_point(pos):
			_acao(l, r)
			return


func _acao(l, r: Dictionary) -> void:
	match str(r["acao"]):
		"pag_ant":
			if lista:
				lista_pag = maxi(0, lista_pag - 1)
			else:
				pagina = (pagina + PAGINAS.size() - 1) % PAGINAS.size()
		"pag_prox":
			if lista:
				lista_pag += 1
			else:
				pagina = (pagina + 1) % PAGINAS.size()
		"op":
			var it: Dictionary = r["item"]
			var n: int = (it["ops"] as Array).size()
			var v: int = int(cfg[it["k"]])
			cfg[it["k"]] = (v + (n - 1 if bool(r["volta"]) else 1)) % n
		"reiniciar":
			l._reiniciar_luta()
			_t = 0
			maior_combo = 0
			maior_dano = 0.0
			fechar()
		"padrao":
			restaurar_padrao()
		"lista":
			lista = true
			lista_pag = 0
		"voltar_lista":
			lista = false
		"sair":
			if l.has_node("/root/Navegacao"):
				fechar()
				l.get_node("/root/Navegacao").ir_para_menu()
		"continuar":
			fechar()


# ---------- Desenho ----------

func _botao(l, r: Rect2, texto: String, acao: String, extra: Dictionary = {}) -> void:
	l._botao(r, texto)
	var d: Dictionary = {"rect": r, "acao": acao}
	d.merge(extra)
	_rects.append(d)


func desenhar(l) -> void:
	if not aberto:
		return
	_rects.clear()
	l.draw_rect(Rect2(0.0, 0.0, VIEW_W, 540.0), Color(0.0, 0.0, 0.0, 0.62))
	l.draw_rect(PAINEL, Color(0.07, 0.08, 0.12, 0.96))
	l.draw_rect(PAINEL, Color(0.8, 0.8, 0.9), false, 2.0)
	if lista:
		_desenhar_lista(l)
		return
	var pg: Dictionary = PAGINAS[pagina]
	l._texto("MENU DE PAUSA", Vector2(80.0, 62.0), 22)
	l._texto_dir("%s   %d/%d" % [pg["titulo"], pagina + 1, PAGINAS.size()], Vector2(300.0, 62.0), 560.0, 18, Color(1.0, 0.85, 0.4))
	_botao(l, Rect2(60.0, 32.0, 56.0, 24.0), "L1", "pag_ant")
	_botao(l, Rect2(844.0, 32.0, 56.0, 24.0), "R1", "pag_prox")
	var y: float = LINHA_Y0
	for it in pg["itens"]:
		var linha := Rect2(70.0, y, 820.0, LINHA_H - 6.0)
		l.draw_rect(linha, Color(0.13, 0.14, 0.2))
		l._texto(str(it["t"]), Vector2(86.0, y + 22.0), 16)
		if str(it["tipo"]) == "btn":
			_botao(l, Rect2(VAL_X, y + 2.0, VAL_W, LINHA_H - 10.0), str(it["rotulo"]), str(it["k"]))
		else:
			var ops: Array = it["ops"]
			var v: int = int(cfg[it["k"]])
			var area := Rect2(VAL_X, y, VAL_W, LINHA_H - 6.0)
			l.draw_rect(area, Color(0.2, 0.24, 0.36))
			l._texto_c(area, "<   " + str(ops[v]) + "   >", 15, Color(1.0, 0.95, 0.7))
			_rects.append({"rect": Rect2(VAL_X, y, VAL_W * 0.35, LINHA_H - 6.0), "acao": "op", "item": it, "volta": true})
			_rects.append({"rect": Rect2(VAL_X + VAL_W * 0.35, y, VAL_W * 0.65, LINHA_H - 6.0), "acao": "op", "item": it, "volta": false})
		y += LINHA_H
	# Botões de baixo
	var by: float = 428.0
	_botao(l, Rect2(70.0, by, 190.0, 36.0), "Restaurar padrão", "padrao")
	_botao(l, Rect2(270.0, by, 190.0, 36.0), "Lista de comandos", "lista")
	_botao(l, Rect2(470.0, by, 190.0, 36.0), "Sair do treino", "sair")
	_botao(l, Rect2(700.0, by, 190.0, 36.0), "Continuar", "continuar")


func _desenhar_lista(l) -> void:
	l._texto("LISTA DE COMANDOS", Vector2(80.0, 62.0), 22)
	_botao(l, Rect2(60.0, 32.0, 56.0, 24.0), "L1", "pag_ant")
	_botao(l, Rect2(844.0, 32.0, 56.0, 24.0), "R1", "pag_prox")
	var ml: Array = ((l.dados1.get("forge", {}) as Dictionary).get("movelist", []) as Array)
	var por_pag: int = 8
	var total_pag: int = maxi(1, int(ceil(float(ml.size()) / float(por_pag))))
	lista_pag = clampi(lista_pag, 0, total_pag - 1)
	l._texto_dir("%d/%d" % [lista_pag + 1, total_pag], Vector2(300.0, 62.0), 560.0, 18, Color(1.0, 0.85, 0.4))
	if ml.is_empty():
		l._texto("Este personagem não tem movelist.", Vector2(86.0, 130.0), 16, Color(0.8, 0.8, 0.8))
	var y: float = LINHA_Y0
	for i in range(lista_pag * por_pag, mini(ml.size(), (lista_pag + 1) * por_pag)):
		var e: Dictionary = ml[i]
		l.draw_rect(Rect2(70.0, y, 820.0, LINHA_H - 6.0), Color(0.13, 0.14, 0.2))
		l._texto(str(e.get("nome", "")), Vector2(86.0, y + 22.0), 16)
		l._texto("[" + str(e.get("categoria_nome", "")) + "]", Vector2(330.0, y + 22.0), 12, Color(0.7, 0.8, 1.0))
		l._texto_dir(str(e.get("comando_texto", "")), Vector2(430.0, y + 22.0), 440.0, 15, Color(1.0, 0.95, 0.7))
		y += LINHA_H
	_botao(l, Rect2(700.0, 428.0, 190.0, 36.0), "Voltar", "voltar_lista")


# Texto de "Dados principais" e "Dados de ataque" desenhado fora do menu (o treino continua rolando).
func desenhar_dados(l) -> void:
	var y: float = 150.0
	if int(cfg["dados_principais"]) == 1:
		for i in range(2):
			var p = l.p1 if i == 0 else l.p2
			var x: float = 20.0 if i == 0 else 940.0
			var s: String = "J%d  vida %d%%  força %d%%  %s" % [i + 1, int(round(p.vida / Personagem.VIDA_MAX * 100.0)), int(round(p.barra.valor / maxf(1.0, p.barra.maximo) * 100.0)), p.nome_estado()]
			if i == 0:
				l._texto(s, Vector2(x, y), 12, Color(0.8, 1.0, 0.8))
			else:
				l._texto_dir(s, Vector2(x - 410.0, y), 410.0, 12, Color(0.8, 1.0, 0.8))
		y += 16.0
	if int(cfg["dados_ataque"]) == 1:
		l._texto("Combo J1: %d hits   dano do combo: %d   maior combo: %d   maior dano: %d" % [l.p1.combo, int(l.p1.dano_combo), maior_combo, int(maior_dano)], Vector2(20.0, y), 12, Color(1.0, 0.9, 0.5))
		l._texto_dir("Combo J2: %d hits   dano: %d" % [l.p2.combo, int(l.p2.dano_combo)], Vector2(530.0, y), 410.0, 12, Color(1.0, 0.9, 0.5))
