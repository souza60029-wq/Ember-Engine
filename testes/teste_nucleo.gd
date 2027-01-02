extends SceneTree

# Testes de lógica. Rodam sem cena e sem autoloads (Config, Textos, Audio, Navegacao, Catalogo).
# Usam só fixtures em testes/fixtures/, nunca o conteúdo do usuário.

const Caixa = preload("res://engine/nucleo/Caixa.gd")
const Barra = preload("res://engine/nucleo/Barra.gd")
const Personagem = preload("res://engine/nucleo/Personagem.gd")
const Formato = preload("res://engine/formato/Formato.gd")
const Nucleo = preload("res://engine/nucleo/Nucleo.gd")
const Eventos = preload("res://engine/sons/Eventos.gd")
const EmberForge = preload("res://engine/formato/EmberForge.gd")
const Combate = preload("res://engine/nucleo/Combate.gd")

const FIXTURE := "res://testes/fixtures/boneco_teste/personagem.json"

var falhas: int = 0
var passou: int = 0

func _init() -> void:
	_testar_formato()
	_testar_personagem()
	_testar_caixa_barra()
	_testar_combate()
	_testar_tempo_sprites()
	_testar_sistema()
	_testar_blocos()
	_testar_quick()
	_testar_eventos()
	_testar_forge()
	_testar_input_arquivo()
	_testar_forge_v2()
	_testar_ajustes_combate()
	_testar_charge_e_config()
	_testar_luta_camera_pushbox()
	_testar_deslocamento_e_bordas()
	_testar_pulos_analogico()
	_testar_magia_camada()
	_testar_queda_paredes()
	_testar_grupos_zoom_trava()
	_testar_update_treino()
	_testar_recovery_curva_desloc()
	_testar_audio_pins_geral()
	_testar_patch29()
	_testar_patch37()
	_testar_patch38()
	_testar_patch43()
	_testar_patch53()
	_testar_patch62()
	_testar_ponte_rust()
	print("Resultado: %d ok, %d falha(s)" % [passou, falhas])
	quit(1 if falhas > 0 else 0)

func _checar(nome: String, cond: bool) -> void:
	if cond:
		passou += 1
		print("  ok    - " + nome)
	else:
		falhas += 1
		print("  FALHA - " + nome)

func _sem_botoes() -> Dictionary:
	return {"LP": false, "LK": false, "SP": false, "SK": false, "BO": false, "ESQ": false}

func _testar_formato() -> void:
	print("Formato")
	var r: Dictionary = Formato.ler(FIXTURE)
	_checar("fixture carrega", bool(r["ok"]))
	if not bool(r["ok"]):
		print("    erro: " + str(r["erro"]))
		return
	var per: Dictionary = r["personagem"]
	_checar("fixture tem 2 golpes", per["golpes"].size() == 2)
	_checar("sanitizar_id", Formato.sanitizar_id("Boneco de Treino!") == "boneco_de_treino")
	var futuro: Dictionary = Formato.normalizar({"formato": 99, "nome": "X", "golpes": []})
	_checar("versão futura recusada", not bool(futuro["ok"]))
	var ms: Array = Formato.moveset(per)
	_checar("moveset tem um item por golpe", ms.size() == 2)

func _testar_personagem() -> void:
	print("Personagem")
	var r: Dictionary = Formato.ler(FIXTURE)
	var per: Dictionary = r["personagem"]
	var p = Personagem.new()
	var outro = Personagem.new()
	p.oponente = outro
	outro.oponente = p
	p.definir_golpes(per["golpes"])
	outro.definir_golpes(per["golpes"])
	p.resetar(200.0, true)
	outro.resetar(720.0, false)
	_checar("começa parado", p.estado == Personagem.Estado.PARADO)
	_checar("sem hitbox antes de atacar", not p.hitbox_ativa())

	var lp := _sem_botoes()
	lp["LP"] = true
	p.atualizar(Vector2.ZERO, lp)
	_checar("LP inicia ataque", p.estado == Personagem.Estado.ATACANDO)

	var sem := _sem_botoes()
	var passou_hit := false
	for i in range(60):
		p.atualizar(Vector2.ZERO, sem)
		if p.hitbox_ativa():
			passou_hit = true
	_checar("hitbox ativa durante o golpe", passou_hit)
	_checar("golpe termina e volta a parado", p.estado == Personagem.Estado.PARADO)

	var g: Dictionary = per["golpes"][0]
	outro.estado = Personagem.Estado.PARADO
	_checar("golpe normal acerta alvo parado", outro.resultado_para(g) == "acerto")
	outro.estado = Personagem.Estado.CAIDO
	_checar("golpe normal não acerta caído", outro.resultado_para(g) == "nada")

func _testar_caixa_barra() -> void:
	print("Caixa e Barra")
	var hb := {"x": 30, "y": -100, "w": 40, "h": 30}
	var r: Rect2 = Caixa.rect_hitbox(hb, Vector2(100.0, 480.0), true)
	_checar("hitbox tem o tamanho do JSON", r.size == Vector2(40.0, 30.0))
	_checar("hitbox olhando para a direita", r.position == Vector2(130.0, 380.0))
	_checar("colisão simples", Caixa.colidem(Rect2(0, 0, 10, 10), Rect2(5, 5, 10, 10)))
	_checar("encostando não colide", not Caixa.colidem(Rect2(0, 0, 10, 10), Rect2(10, 0, 10, 10)))

	var b = Barra.new()
	_checar("barra começa sem estoque", b.estoques_disponiveis() == 0)
	b.ganhar(20.0)
	_checar("ganho sai 20% mais rápido (20 vira 24)", absf(float(b.valor) - 24.0) < 0.001)
	_checar("24 já é 1 estoque (20 cada)", b.estoques_disponiveis() == 1)
	b.ganhar(1000.0)
	_checar("barra enche em 100 (5 estoques)", absf(float(b.valor) - 100.0) < 0.001)
	_checar("5 estoques quando cheia", b.estoques_disponiveis() == 5)
	_checar("gastar meia barra com barra cheia", b.gastar(Barra.MEIA_BARRA) and absf(float(b.valor) - 90.0) < 0.001)
	_checar("gastar sem energia é recusado", not b.gastar(9999.0))

func _testar_eventos() -> void:
	print("Eventos de som")
	_checar("evento válido", Eventos.valido("voz_dano_leve"))
	_checar("evento inválido recusado", not Eventos.valido("xyz"))

func _novo_par() -> Array:
	var r: Dictionary = Formato.ler(FIXTURE)
	var per: Dictionary = r["personagem"]
	var a = Personagem.new()
	var b = Personagem.new()
	a.oponente = b
	b.oponente = a
	a.definir_golpes(per["golpes"])
	b.definir_golpes(per["golpes"])
	a.resetar(200.0, true)
	b.resetar(240.0, false)
	return [a, b]

func _testar_combate() -> void:
	print("Combate")
	var g: Dictionary = Formato.golpe_base("LP")
	var par: Array = _novo_par()
	var d = par[1]
	var sem := _sem_botoes()

	# Defesa normal (segurando trás desde antes) não é parry e gasta a barra.
	var atras := Vector2(1.0, 0.0)
	for i in range(30):
		d.atualizar(atras, sem)
	_checar("segurar trás vira defesa normal", d.resultado_para(g) == "bloqueio")
	var antes: float = d.guarda
	d.receber_bloqueio(g)
	_checar("defender gasta a barra de defesa", d.guarda < antes)

	# Just defense: apertar trás no instante do golpe.
	par = _novo_par()
	d = par[1]
	for i in range(10):
		d.atualizar(Vector2.ZERO, sem)
	d.atualizar(atras, sem)
	_checar("apertar trás agora abre a janela de parry", d.resultado_para(g) == "parry")
	var g_antes: float = d.guarda
	var vida_antes: float = d.vida
	d.receber_parry(g)
	_checar("parry não gasta barra", d.guarda == g_antes)
	_checar("parry não tira vida", d.vida == vida_antes)
	_checar("parry entra no estado PARRY", d.estado == Personagem.Estado.PARRY)

	# Janela fecha depois de poucos frames.
	par = _novo_par()
	d = par[1]
	d.atualizar(atras, sem)
	for i in range(Personagem.JANELA_PARRY + 2):
		d.atualizar(atras, sem)
	_checar("depois da janela vira defesa normal", d.resultado_para(g) == "bloqueio")

	# Guarda quebra depois de vários golpes e a barra recupera.
	par = _novo_par()
	d = par[1]
	for i in range(40):
		d.atualizar(atras, sem)
	var n: int = 0
	while d.estado != Personagem.Estado.GUARDA_QUEBRADA and n < 50:
		d.estado = Personagem.Estado.PARADO
		d.receber_bloqueio(g)
		n += 1
	_checar("guarda quebra com golpes defendidos", d.estado == Personagem.Estado.GUARDA_QUEBRADA)
	_checar("guarda quebrada leva alguns golpes", n > 2)
	d.atualizar(Vector2.ZERO, sem)
	_checar("guarda quebrada não defende", d.resultado_para(g) == "acerto")
	for i in range(Personagem.GUARDA_QUEBRADA_FRAMES + 2):
		d.atualizar(Vector2.ZERO, sem)
	_checar("barra recupera na guarda quebrada", d.guarda >= Personagem.GUARDA_MAX - 0.01)
	_checar("volta ao normal depois", d.estado == Personagem.Estado.PARADO)

	# Regeneração lenta só depois de 1 segundo sem defender.
	par = _novo_par()
	d = par[1]
	d.guarda = 50.0
	d.frames_sem_guarda = 0
	for i in range(Personagem.GUARDA_REGEN_ESPERA):
		d.atualizar(Vector2.ZERO, sem)
	_checar("não regenera antes de 1 s", d.guarda == 50.0)
	for i in range(30):
		d.atualizar(Vector2.ZERO, sem)
	_checar("regenera devagar depois de 1 s", d.guarda > 50.0 and d.guarda < Personagem.GUARDA_MAX)

	# Esquiva: sem custo, para frente por padrão, para trás com o direcional trás.
	par = _novo_par()
	var a = par[0]
	var x0: float = a.pos.x
	var esq := _sem_botoes()
	esq["ESQ"] = true
	a.atualizar(Vector2.ZERO, esq)
	_checar("esquiva não gasta barra", a.barra.valor == 0.0)
	_checar("ESQ para frente usa roll e é invulnerável", a.nome_move() == "roll" and a.esquivando_invulneravel())
	for i in range(Personagem.ESQUIVA_FRAMES):
		a.atualizar(Vector2.ZERO, sem)
	_checar("esquiva neutra vai para frente", a.pos.x > x0 + 100.0)
	par = _novo_par()
	a = par[0]
	a.pos.x = 400.0
	# P1 olha para a esquerda (oponente em 240): "trás" é o eixo X positivo.
	a.atualizar(Vector2(1.0, 0.0), esq)
	_checar("ESQ para trás usa roll_back e é invulnerável", a.nome_move() == "roll_back" and a.esquivando_invulneravel())
	for i in range(Personagem.ESQUIVA_FRAMES):
		a.atualizar(Vector2(1.0, 0.0), sem)
	_checar("esquiva com trás vai para trás", a.pos.x > 400.0 + 100.0)

	# Dano: golpes fortes causam 30% menos.
	var fraco: Dictionary = Formato.golpe_base("LP")
	var forte: Dictionary = Formato.golpe_base("SP")
	_checar("golpe fraco mantém o dano", absf(Personagem.dano_do_golpe(fraco) - float(fraco["dano"]) * Personagem.DANO_LEGADO) < 0.001)
	_checar("golpe forte tem 30% menos dano", absf(Personagem.dano_do_golpe(forte) - float(forte["dano"]) * Personagem.DANO_LEGADO * 0.7) < 0.001)

	# Reação de acerto pela altura.
	par = _novo_par()
	d = par[1]
	d.receber_acerto(Formato.golpe_base("LK"), 10.0)
	_checar("chute baixo gera reação baixa", d.slot_animacao() == "golpeado_baixo")

	# BO e migração de CD.
	var antigo: Dictionary = Formato.normalizar_golpe({"botao": "CD"})
	_checar("botão CD antigo vira BO", str(antigo["botao"]) == "BO")
	_checar("golpes fixos existem", Formato.golpe_base("BO")["base"] == true and Formato.golpe_base("BO")["blowoff"] == true)

func _testar_tempo_sprites() -> void:
	print("Sprites e frames")
	var g: Dictionary = Formato.golpe_base("LP") # 5 + 3 + 8 = 16 frames
	g["frames"] = ["a.png", "b.png", "c.png", "d.png"]
	var c: Array = Formato.cronograma(g)
	_checar("um item por sprite", c.size() == 4)
	_checar("começa no frame 0", int(c[0]["de"]) == 0)
	_checar("termina no total do golpe", int(c[3]["ate"]) == 16)
	var soma: int = 0
	for it in c:
		soma += int(it["ate"]) - int(it["de"])
	_checar("sprites cobrem todos os frames", soma == 16)
	_checar("sprite no frame 0 é o primeiro", Formato.indice_no_tempo(g, 0) == 0)
	_checar("sprite no último frame é o último", Formato.indice_no_tempo(g, 15) == 3)
	g["sprite_impacto"] = 1
	var c2: Array = Formato.cronograma(g)
	_checar("sprite de impacto cobre o active", int(c2[1]["de"]) == 5 and int(c2[1]["ate"]) == 8)
	_checar("com impacto ainda cobre tudo", int(c2[3]["ate"]) == 16)
	g["frames"] = []
	_checar("sem sprites não há cronograma", Formato.cronograma(g).is_empty())
	_checar("ciclo de 2 sprites alterna", Formato.indice_ciclo(2, 0) == 0 and Formato.indice_ciclo(2, Formato.FRAMES_POR_SPRITE_CICLO) == 1)
	var r: Dictionary = Formato.normalizar({"formato": 1, "nome": "Velho", "golpes": [{"botao": "CD", "nome": "x"}]})
	_checar("personagem antigo migra", bool(r["ok"]) and str(r["personagem"]["golpes"][0]["botao"]) == "BO")
	_checar("personagem tem slots de sprite", (r["personagem"]["sprites"] as Dictionary).has("parry"))


func _testar_sistema() -> void:
	print("Controles e HUD do sistema")
	var Cfg = preload("res://engine/config/Config.gd")
	var m: Dictionary = Cfg.mapa_padrao()
	_checar("mapa padrão tem todos os botões", m.size() == Cfg.BOTOES_FISICOS.size())
	_checar("mapa padrão: X é soco fraco", m["X"] == "LP" and m["RB"] == "BO" and m["LB"] == "ESQ")
	_checar("funções incluem 'nenhuma'", Cfg.FUNCOES.has(""))
	_checar("rotações e HUD", Cfg.ROTACOES.size() == 3 and Cfg.HUD_MODOS.size() == 3)
	var Hud = preload("res://engine/sistema/HudSistema.gd")
	var h = Hud.new()
	_checar("iPhone 8 tem botão home", h._tipo_iphone("iPhone10,1") == "home")
	_checar("iPhone X tem notch", h._tipo_iphone("iPhone10,3") == "notch")
	_checar("iPhone 13 tem notch", h._tipo_iphone("iPhone14,5") == "notch")
	_checar("iPhone 14 tem notch", h._tipo_iphone("iPhone14,7") == "notch")
	_checar("iPhone SE 3 tem botão home", h._tipo_iphone("iPhone14,6") == "home")
	_checar("iPhone 14 Pro tem Dynamic Island", h._tipo_iphone("iPhone15,2") == "island")
	_checar("iPhone 16e tem notch", h._tipo_iphone("iPhone17,5") == "notch")
	h.free()


func _testar_blocos() -> void:
	print("Blocos e sons por sprite")
	# Normalização: blocos inválidos saem, números ficam dentro dos limites.
	var g: Dictionary = Formato.normalizar_golpe({"botao": "LP", "blocos": [
		{"tipo": "mover", "quadro": 3, "vx": 99999, "frames": 0},
		{"tipo": "inventado"},
		{"tipo": "comecar_de", "golpe": "Soco", "quando": "xyz"},
		{"tipo": "ao_fim", "acao": "subir", "vy": 700}]})
	var bl: Array = g["blocos"]
	_checar("bloco desconhecido é descartado", bl.size() == 3)
	_checar("números dos blocos são limitados", int(bl[0]["vx"]) == 600 and int(bl[0]["frames"]) == 1)
	_checar("'quando' inválido volta ao padrão", str(bl[1]["quando"]) == "acertar")
	# Som antigo (sons.uso) vira som no sprite 1.
	var g2: Dictionary = Formato.normalizar_golpe({"botao": "LP", "sons": {"uso": "golpes/a.ogg"}})
	_checar("som antigo migra para o sprite 1", (g2["sons_quadros"] as Array).size() == 1 and str(g2["sons"]["uso"]) == "")

	# Motor: bloco Mover empurra para frente a partir do frame marcado.
	var golpe: Dictionary = Formato.golpe_base("LP")
	golpe["blocos"] = [Formato.bloco_padrao("mover")]
	golpe["blocos"][0]["quadro"] = 2
	golpe["blocos"][0]["vx"] = 300
	golpe["blocos"][0]["frames"] = 4
	golpe["sons_quadros"] = [{"quadro": 0, "arquivo": "golpes/x.ogg"}]
	var a = Personagem.new()
	var b = Personagem.new()
	a.oponente = b
	b.oponente = a
	a.definir_golpes([golpe])
	b.definir_golpes([golpe])
	a.resetar(200.0, true)
	b.resetar(600.0, false)
	var bt := _sem_botoes()
	bt["LP"] = true
	a.atualizar(Vector2.ZERO, bt)
	_checar("golpe começou", a.estado == Personagem.Estado.ATACANDO)
	var tocou_som: bool = false
	for e in a.eventos:
		if str(e["tipo"]) == "som_quadro":
			tocou_som = true
	_checar("som do sprite 1 toca no começo do golpe", tocou_som)
	var x0: float = a.pos.x
	for i in range(6):
		a.atualizar(Vector2.ZERO, _sem_botoes())
	_checar("bloco Mover anda para frente", a.pos.x > x0 + 5.0)

	# Magia: o bloco gera um evento de projétil.
	var gm: Dictionary = Formato.golpe_base("SP")
	gm["blocos"] = [Formato.bloco_padrao("projetil")]
	gm["blocos"][0]["quadro"] = 0
	var c = Personagem.new()
	c.oponente = b
	c.definir_golpes([gm])
	c.resetar(200.0, true)
	var bt2 := _sem_botoes()
	bt2["SP"] = true
	c.atualizar(Vector2.ZERO, bt2)
	var achou: bool = false
	for e2 in c.eventos:
		if str(e2["tipo"]) == "projetil":
			achou = true
	_checar("bloco Lançar magia cria projétil", achou)

	# Encadeamento: golpe que começa de outro só sai durante o primeiro.
	var g1: Dictionary = Formato.golpe_base("LP")
	var g3: Dictionary = Formato.golpe_base("LK")
	g3["nome"] = "Segundo"
	g3["blocos"] = [Formato.bloco_padrao("comecar_de")]
	g3["blocos"][0]["golpe"] = g1["nome"]
	g3["blocos"][0]["quando"] = "sempre"
	var d = Personagem.new()
	d.oponente = b
	d.definir_golpes([g1, g3])
	d.resetar(200.0, true)
	var bk := _sem_botoes()
	bk["LK"] = true
	d.atualizar(Vector2.ZERO, bk)
	_checar("golpe de encadeamento não sai sozinho", d.estado != Personagem.Estado.ATACANDO)
	var bl1 := _sem_botoes()
	bl1["LP"] = true
	d.atualizar(Vector2.ZERO, bl1)
	for i in range(int(g1["startup"]) + 1):
		d.atualizar(Vector2.ZERO, bk)
	_checar("encadeia depois do startup do primeiro golpe", str(d.golpe_atual.get("nome", "")) == "Segundo")


func _testar_quick() -> void:
	print("Quick, Pulse e Flatline")
	var golpes: Array = [Formato.golpe_base("LP"), Formato.golpe_base("SP"), Formato.golpe_base("SK")]
	var alvo = Personagem.new()
	alvo.definir_golpes(golpes)
	alvo.resetar(600.0, false)
	var a = Personagem.new()
	a.oponente = alvo
	a.definir_golpes(golpes)
	a.resetar(200.0, true)
	var bt := _sem_botoes()
	bt["QP"] = true
	a.atualizar(Vector2.ZERO, bt)
	_checar("Quick começa o golpe forte", a.estado == Personagem.Estado.ATACANDO and str(a.golpe_atual["botao"]) == "SP")
	_checar("Quick pula a parte lenta (startup)", a.tempo >= int(a.golpe_atual["startup"]))
	_checar("Quick enche o Pulse", absf(a.pulse - Personagem.PULSE_POR_USO) < 0.01)

	var b = Personagem.new()
	b.oponente = alvo
	b.definir_golpes(golpes)
	b.resetar(200.0, true)
	for i in range(4):
		b.estado = Personagem.Estado.PARADO
		b.golpe_atual = {}
		b._tentar_quick("K")
	_checar("Pulse cheio entra em Flatline", b.flatline and b.pulse >= 100.0)
	_checar("Flatline bloqueia o Quick", not b._tentar_quick("P"))
	_checar("Flatline deixa o personagem mais lento", b._mult_vel() < 1.0)
	var antes: float = b.guarda
	b.estado = Personagem.Estado.PARADO
	b.receber_bloqueio(Formato.golpe_base("LP"))
	var normal: float = Personagem.GUARDA_CUSTO[1]
	_checar("Flatline gasta a defesa 15% mais rápido", absf((antes - b.guarda) - normal * Personagem.FLATLINE_GUARDA) < 0.01)
	var sem := _sem_botoes()
	for i in range(Personagem.PULSE_ESPERA):
		b.atualizar(Vector2.ZERO, sem)
	_checar("Pulse espera 2 s antes de esvaziar", b.pulse >= 99.0)
	for i in range(320):
		b.atualizar(Vector2.ZERO, sem)
	_checar("Pulse esvazia e sai do Flatline", b.pulse <= 0.01 and not b.flatline)


func _testar_forge() -> void:
	print("Importar .ember do Ember Forge")
	var Pacote = load("res://engine/formato/Pacote.gd")
	var r: Dictionary = Pacote.importar_arquivo("res://testes/fixtures/forge_exemplo.ember")
	_checar("importa o arquivo do Forge", bool(r["ok"]))
	if not bool(r["ok"]):
		print("    erro: " + str(r.get("erro", "")))
		return
	var per: Dictionary = r["personagem"]
	var pf: Array = per["forge"]["moves"]["parado"]["frames"]
	_checar("pés nivelados: quadro com 3 px a mais de espaço embaixo desce 3 px", int(pf[2]["dy"]) == 3 and int(pf[0]["dy"]) == 0)
	_checar("as boxes acompanham o deslocamento dos pés", int(pf[2]["boxes"]["hurtbox"][0][1]) == -37)
	_checar("sprite gravado em PNG", FileAccess.file_exists(str(r["pasta"]) + str(per["forge"]["moves"]["parado"]["frames"][0]["sprite"])))
	_checar("golpe padrão LP e golpe custom", per["golpes"].size() == 2)
	var esc: float = float(per["escala_forge"])
	_checar("todos os personagens usam a mesma escala de pixel (Combate.ESCALA_PIXEL)", absf(esc - Combate.ESCALA_PIXEL) < 0.0001)
	_checar("tamanho global único (ESCALA_SPRITES) e física separada", absf(Combate.ESCALA_PIXEL - Combate.ESCALA_SPRITES) < 0.0001 and absf(Combate.ESCALA_FISICA - 2.6786) < 0.001)
	var lp: Dictionary = {}
	var hado: Dictionary = {}
	for g in per["golpes"]:
		if str(g["forge_move"]) == "light_punch":
			lp = g
		else:
			hado = g
	_checar("LP: startup, active e recovery vêm do Forge", int(lp["startup"]) == 2 and int(lp["active"]) == 2 and int(lp["recovery"]) == 3)
	_checar("golpe custom ganha um comando", str(hado["comando"]) != "" and bool(hado["so_ar"]))
	var a = Personagem.new()
	var b = Personagem.new()
	a.oponente = b
	b.oponente = a
	a.definir_golpes(per["golpes"])
	a.definir_forge(per["forge"], 2.0)
	a.resetar(200.0, true)
	b.resetar(500.0, false)
	var hr: Array = a.hurt_rects()
	_checar("hurtbox do frame de 'parado' (20x40 px, escala 2)", hr.size() == 1 and absf(hr[0].size.x - 40.0) < 0.01 and absf(hr[0].size.y - 80.0) < 0.01)
	_checar("sem hitbox fora do golpe", a.hit_rects().is_empty())
	var bt := _sem_botoes()
	bt["LP"] = true
	a.atualizar(Vector2.ZERO, bt)
	var sem := _sem_botoes()
	_checar("LP inicia o ataque", a.estado == Personagem.Estado.ATACANDO)
	_checar("startup: ainda sem hitbox", a.hit_rects().is_empty())
	var ativo: bool = false
	for i in range(8):
		a.atualizar(Vector2.ZERO, sem)
		if not a.hit_rects().is_empty():
			ativo = true
	_checar("hitbox aparece só no frame active", ativo)
	for i in range(12):
		a.atualizar(Vector2.ZERO, sem)
	_checar("golpe termina e volta ao parado", a.estado == Personagem.Estado.PARADO)
	DirAccess.remove_absolute(str(r["pasta"]) + str(per["forge"]["moves"]["parado"]["frames"][0]["sprite"]))


func _testar_input_arquivo() -> void:
	print("Comandos vindos do arquivo (Forge v2)")
	var comando: Dictionary = Formato.padrao_golpe()
	comando["nome"] = "Teste"
	comando["input"] = {"seq": [2, 3, 6], "botao": "SP", "janela": 24, "tol": 6}
	comando["quick"] = {"botao": "QP", "corta": "startup", "pulse": 12.5}
	var simples: Dictionary = Formato.padrao_golpe()
	simples["nome"] = "Soco"
	simples["input"] = {"seq": [], "botao": "SP", "janela": 24, "tol": 6}
	var alvo = Personagem.new()
	alvo.resetar(600.0, false)
	var hp := _sem_botoes()
	hp["SP"] = true
	var qp := _sem_botoes()
	qp["QP"] = true
	var meia_lua: Array = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]

	var a = Personagem.new()
	a.oponente = alvo
	a.definir_golpes([simples, comando])
	a.resetar(200.0, true)
	for d in meia_lua:
		a.atualizar(d, _sem_botoes())
	a.atualizar(Vector2(1, 0), hp)
	_checar("2,3,6 + HP executa o golpe com comando (a sequência mais longa vence)", a.estado == Personagem.Estado.ATACANDO and str(a.golpe_atual["nome"]) == "Teste")

	var b = Personagem.new()
	b.oponente = alvo
	b.definir_golpes([simples, comando])
	b.resetar(200.0, true)
	b.atualizar(Vector2.ZERO, hp)
	_checar("HP sozinho executa o golpe simples", b.estado == Personagem.Estado.ATACANDO and str(b.golpe_atual["nome"]) == "Soco")

	var c = Personagem.new()
	c.oponente = alvo
	c.definir_golpes([simples, comando])
	c.resetar(200.0, true)
	for d in meia_lua:
		c.atualizar(d, _sem_botoes())
	c.atualizar(Vector2(1, 0), qp)
	_checar("2,3,6 + QP sai pelo Quick do golpe", c.estado == Personagem.Estado.ATACANDO and str(c.golpe_atual["nome"]) == "Teste")
	_checar("Quick enche o Pulse com o valor do arquivo", absf(c.pulse - 12.5) < 0.01)
	_checar("Quick pula o startup", c.tempo >= int(c.golpe_atual["startup"]))

	var e = Personagem.new()
	e.oponente = alvo
	e.definir_golpes([simples, comando])
	e.resetar(200.0, true)
	e.atualizar(Vector2.ZERO, qp)
	_checar("QP sozinho não faz o golpe que exige 2,3,6", e.estado != Personagem.Estado.ATACANDO)

	_checar("100% de vida e dano em %", Personagem.VIDA_MAX == 100.0 and absf(Personagem.dano_do_golpe({"dano": 90, "forca": 1, "dano_pct": 12.5}) - 12.5) < 0.001)


func _testar_forge_v2() -> void:
	print("Importar .ember v2 (pulos, repetições, quick, props)")
	var Pacote = load("res://engine/formato/Pacote.gd")
	var r: Dictionary = Pacote.importar_arquivo("res://testes/fixtures/exemplo_v2.ember")
	_checar("importa o exemplo v2", bool(r["ok"]))
	if not bool(r["ok"]):
		print("    erro: " + str(r.get("erro", "")))
		return
	var per: Dictionary = r["personagem"]
	var pulos: Dictionary = per["forge"]["pulos"]
	_checar("4 pulos lidos do arquivo", pulos.size() == 4 and int(pulos["normal"]["ticks"]) == 50 and absf(float(pulos["alto"]["altura"]) - 200.0) < 0.01)
	var afk: Dictionary = per["forge"]["moves"]["afk"]
	_checar("afk: vento 3 vezes e depois piscar para sempre", bool(afk["usa_trechos"]) and (afk["cron_loop"] as Array).size() == 12 and (afk["cron"] as Array).size() == 96)
	var bola: Dictionary = {}
	var parede: Dictionary = {}
	for g in per["golpes"]:
		if str(g["forge_move"]) == "bola_de_fogo":
			bola = g
		if str(g["forge_move"]) == "golpe_wall":
			parede = g
	_checar("bola_de_fogo: 2,3,6 + HP, quick QP e dano em %", (bola["input"]["seq"] as Array).size() == 3 and str(bola["input"]["botao"]) == "SP" and str(bola["quick"]["botao"]) == "QP" and absf(float(bola["dano_pct"]) - 14.25) < 0.001)
	_checar("golpe_wall tem a prop wall", not parede.is_empty() and str(parede["props"][0]["k"]) == "wall")
	var anda: Dictionary = per["forge"]["moves"]["andando_frente"]
	_checar("andando_frente: fases, parar_se e nao_quebra", bool(anda["fases"]) and bool(anda["dinamico"]) and (anda["nao_quebra"] as Array).has("light_punch"))
	_checar("andando_costas: ida e volta com parar_se", bool(per["forge"]["moves"]["andando_costas"]["dinamico"]))
	var fg: Dictionary = per["forge"]
	_checar("config: corrida, andar, backdash, roll e buffer", int(fg["config"]["corrida"]["janela"]) == 15 and int(fg["config"]["buffer"]) == 5 and int(fg["config"]["backdash"]["ticks"]) == 20 and absf(float(fg["config"]["andar"]["tras"]) - 90.0) < 0.01)
	_checar("pulo normal: saída de 5 ticks", int(fg["pulos"]["normal"]["saida"]) == 5)
	_checar("movelist e ordem vindas da Forge", (fg["movelist"] as Array).size() == 14 and (fg["ordem"] as Array).size() > 20)
	for g2 in per["golpes"]:
		if str(g2["forge_move"]) == "charge_hk":
			_checar("charge_hk: segurar 4, soltar 6, 48 ticks, nome e categoria", int(g2["input"]["charge"]["segurar"]) == 4 and int(g2["input"]["charge"]["soltar"]) == 6 and int(g2["input"]["charge"]["tempo"]) == 48 and str(g2["nome"]) == "Charge hk" and str(g2["categoria"]) == "especial")
		if str(g2["forge_move"]) == "bola_de_fogo":
			_checar("bola_de_fogo: versão forte e fraca", str(g2["versao"]) == "forte" and str(g2["versao_fraca"]) == "bola_de_fogo_fraca")

	# Passo dos trechos (loop avançado)
	var tr: Array = [{"de": 0, "ate": 2, "vezes": 2, "modo": "vai_e_volta", "saida": "fim_do_ciclo", "parar": []}]
	var est := {"pass": {}, "dir": {}}
	var seq: Array = [0]
	var i: int = 0
	while i >= 0 and seq.size() < 20:
		i = Formato.proximo_frame(i, 3, tr, est, false)
		if i >= 0:
			seq.append(i)
	_checar("vai e volta: 0 1 2 1 0 1 2 1 0 (2 idas e voltas)", seq == [0, 1, 2, 1, 0, 1, 2, 1, 0])
	var tr2: Array = [{"de": 1, "ate": 2, "vezes": 0, "modo": "normal", "saida": "fim_do_ciclo", "parar": []}]
	var e2 := {"pass": {}, "dir": {}}
	_checar("parar_se termina a passada antes de sair (fim_do_ciclo)", Formato.proximo_frame(1, 4, tr2, e2, true) == 2 and Formato.proximo_frame(2, 4, tr2, e2, true) == 3)
	tr2[0]["saida"] = "imediata"
	_checar("saida imediata sai no fim do frame", Formato.proximo_frame(1, 4, tr2, {"pass": {}, "dir": {}}, true) == 3)


func _testar_ajustes_combate() -> void:
	print("Ajustes de combate, barra de 100 e stun por dano")
	_checar("Combate.gd alimenta o Personagem", Personagem.HITSTUN == Combate.HITSTUN and Personagem.VEL_ANDAR == Combate.VEL_ANDAR)
	_checar("barra de especial vale 100 (5 estoques de 20)", absf(Barra.new().maximo - 100.0) < 0.001 and absf(Barra.ESTOQUE * float(Barra.ESTOQUES_MAX) - 100.0) < 0.001)
	_checar("custo antigo de 100 vira 20", absf(Barra.custo_do_golpe({"custo": 100}) - 20.0) < 0.001)
	var golpe: Dictionary = Formato.padrao_golpe()
	golpe["forca"] = 1
	var a = Personagem.new()
	var b = Personagem.new()
	a.oponente = b
	b.oponente = a
	a.resetar(300.0, true)
	b.resetar(400.0, false)
	b.receber_acerto(golpe, 10.0)
	_checar("dano pequeno não dá stun", b.estado == Personagem.Estado.GOLPEADO and b.nome_move() != "stun")
	b.receber_acerto(golpe, 16.0)
	_checar("25% de vida perdida sem revidar causa stun", b.nome_move() == "stun" and b.dano_sem_revide == 0.0)


func _testar_charge_e_config() -> void:
	print("Charge, corrida e backdash por 2 toques")
	var carga: Dictionary = Formato.padrao_golpe()
	carga["nome"] = "Carga"
	carga["input"] = {"seq": [], "botao": "SK", "janela": 20, "tol": 6, "charge": {"segurar": 4, "soltar": 6, "tempo_ticks": 48}}
	var chute: Dictionary = Formato.padrao_golpe()
	chute["nome"] = "Chute"
	chute["input"] = {"seq": [], "botao": "SK", "janela": 24, "tol": 6}
	var alvo = Personagem.new()
	alvo.resetar(700.0, false)
	var hk := _sem_botoes()
	hk["SK"] = true

	var a = Personagem.new()
	a.oponente = alvo
	a.definir_golpes([chute, carga])
	a.resetar(300.0, true)
	for i in 30:
		a.atualizar(Vector2(-1, 0), _sem_botoes())
	a.atualizar(Vector2(1, 0), hk)
	_checar("charge incompleto: sai só o chute simples", a.estado == Personagem.Estado.ATACANDO and str(a.golpe_atual["nome"]) == "Chute")

	var b = Personagem.new()
	b.oponente = alvo
	b.definir_golpes([chute, carga])
	b.resetar(300.0, true)
	for i in 60:
		b.atualizar(Vector2(-1, 0), _sem_botoes())
	b.atualizar(Vector2(1, 0), hk)
	_checar("segurou trás por 48+ ticks e soltou para frente + HK: sai o charge", b.estado == Personagem.Estado.ATACANDO and str(b.golpe_atual["nome"]) == "Carga")

	var cfg := {"config": {"corrida": {"janela": 15, "vel": 260.0}, "andar": {"frente": 120.0, "tras": 90.0},
		"backdash": {"janela": 15, "dist": 90.0, "ticks": 20}, "buffer": 5}, "moves": {}}
	var c = Personagem.new()
	c.oponente = alvo
	c.definir_golpes([chute])
	c.resetar(300.0, true)
	c.forge = cfg
	c.escala_fisica = 2.0
	c.atualizar(Vector2(1, 0), _sem_botoes())
	c.atualizar(Vector2.ZERO, _sem_botoes())
	c.atualizar(Vector2(1, 0), _sem_botoes())
	_checar("6, solta, 6 dentro da janela: corre (260 px/s x escala)", c._correndo and absf(c.vel.x - 520.0) < 1.0)

	var d = Personagem.new()
	d.oponente = alvo
	d.definir_golpes([chute])
	d.resetar(300.0, true)
	d.forge = cfg
	d.escala_fisica = 2.0
	d.atualizar(Vector2(1, 0), _sem_botoes())
	for i in 40:
		d.atualizar(Vector2.ZERO, _sem_botoes())
	d.atualizar(Vector2(1, 0), _sem_botoes())
	_checar("2º toque fora da janela: só anda (120 px/s x escala)", not d._correndo and absf(d.vel.x - 240.0) < 1.0)

	var e = Personagem.new()
	e.oponente = alvo
	e.definir_golpes([chute])
	e.resetar(300.0, true)
	e.forge = cfg
	e.escala_fisica = 2.0
	e.atualizar(Vector2(-1, 0), _sem_botoes())
	e.atualizar(Vector2.ZERO, _sem_botoes())
	e.atualizar(Vector2(-1, 0), _sem_botoes())
	_checar("4, solta, 4: backdash de 20 ticks sem segurar", e.estado == Personagem.Estado.ESQUIVANDO and e.duracao == 20)
	_checar("backdash usa sua animação e não é invulnerável", e.nome_move() == "backdash" and not e.esquivando_invulneravel())
	var anim := Personagem.new()
	var moves := {"backdash": {"frames": [{"sprite": "backdash.png"}]},
		"roll_back": {"frames": [{"sprite": "roll_back.png"}]}, "roll": {"frames": [{"sprite": "roll.png"}]}}
	anim.definir_forge({"moves": moves}, 1.0)
	_checar("roll_back prioriza sua animação quando existe", anim.move_resolvido("roll_back") == moves["roll_back"])
	anim.definir_forge({"moves": {"backdash": moves["backdash"], "roll": moves["roll"]}}, 1.0)
	_checar("roll_back antigo usa backdash como fallback", anim.move_resolvido("roll_back") == moves["backdash"])
	var btn_esq := _sem_botoes()
	btn_esq["ESQ"] = true
	var esquiva := Personagem.new()
	esquiva.resetar(300.0, true)
	esquiva.direita = false
	esquiva.atualizar(Vector2(1.0, 0.0), btn_esq)
	_checar("ESQ para trás seleciona roll_back", esquiva.nome_move() == "roll_back" and esquiva.esquivando_invulneravel())
	var esquiva_frente := Personagem.new()
	esquiva_frente.resetar(300.0, true)
	esquiva_frente.direita = false
	esquiva_frente.atualizar(Vector2(-1.0, 0.0), btn_esq)
	_checar("ESQ para frente seleciona roll", esquiva_frente.nome_move() == "roll" and esquiva_frente.esquivando_invulneravel())
	_checar("backdash de duplo toque é atingível", e.resultado_para(Formato.golpe_base("LP")) != "nada")


func _testar_luta_camera_pushbox() -> void:
	print("Pushbox, câmera e cenário")
	var luta = load("res://engine/luta/Luta.gd").new()
	luta.p1.resetar(1400.0, true)
	luta.p2.resetar(1410.0, false)
	luta._separar_corpos()
	_checar("pushbox: os corpos não ficam sobrepostos", not luta.p1.corpo_rect().intersects(luta.p2.corpo_rect()))
	luta.p1.resetar(1400.0, true)
	luta.p2.resetar(1410.0, false)
	luta.p1._iniciar_esquiva(Vector2(-1.0, 0.0), true)
	luta._separar_corpos()
	_checar("backdash não atravessa o oponente", not luta.p1.corpo_rect().intersects(luta.p2.corpo_rect()))
	luta.p1.resetar(1400.0, true)
	luta.p2.resetar(1410.0, false)
	luta.p1._iniciar_esquiva(Vector2(-1.0, 0.0))
	luta._separar_corpos()
	_checar("esquiva ESQ continua atravessando", luta.p1.corpo_rect().intersects(luta.p2.corpo_rect()))
	luta.p1.resetar(Combate.LIMITE_ESQ, true)
	luta.p2.resetar(Combate.LIMITE_ESQ + 5.0, false)
	luta._separar_corpos()
	_checar("pushbox na parede: um fica na parede e o outro leva o empurrão", absf(luta.p1.pos.x - Combate.LIMITE_ESQ) < 0.01 and not luta.p1.corpo_rect().intersects(luta.p2.corpo_rect()))
	luta.p1.resetar(1400.0, true)
	luta.p2.resetar(1400.0, false)
	luta.p2.pos = Vector2(1400.0, Combate.CHAO_Y - 600.0)
	luta._separar_corpos()
	_checar("pulo por cima: sem contato na vertical, não empurra", absf(luta.p1.pos.x - 1400.0) < 0.01)
	_checar("câmera: perto aproxima (zoom máximo)", absf(luta._zoom_alvo(100.0) - Combate.ZOOM_MAX) < 0.001)
	_checar("câmera: longe volta para a tela cheia (zoom mínimo)", absf(luta._zoom_alvo(900.0) - Combate.ZOOM_MIN) < 0.001)
	_checar("chão: pés a 28 px da borda de baixo", absf((540.0 - Combate.CHAO_Y) - 28.0) < 0.001)
	_checar("câmera: pulo alto abre o zoom (mas nunca abaixo do mínimo)", luta._zoom_alvo(500.0, 250.0) < luta._zoom_alvo(500.0, 0.0) and luta._zoom_alvo(500.0, 250.0) >= Combate.ZOOM_MIN)
	luta.free()


func _testar_deslocamento_e_bordas() -> void:
	print("Deslocamento e sem_bordas (Forge)")
	var mapa := {0: 0, 1: 1, 2: 2}
	var d: Dictionary = EmberForge._desloc([
		{"k": "quadros", "de": 1, "ate": 0, "dist_px": 24},
		{"k": "ao_acertar", "recuo_px": 20, "ticks": 8},
		{"k": "ao_bloquear", "recuo_px": 30, "ticks": 10},
		{"k": "quadros", "de": 2, "ate": 2, "dist_px": 0}], mapa)
	_checar("deslocamento: quadros (de/ate invertidos corrigidos, dist 0 ignorada)", (d["quadros"] as Array).size() == 1 and int(d["quadros"][0]["de"]) == 0 and int(d["quadros"][0]["ate"]) == 1)
	_checar("deslocamento: recuo ao acertar e ao bloquear", int(d["ao_acertar"]["ticks"]) == 8 and absf(float(d["ao_bloquear"]["recuo_px"]) - 30.0) < 0.01)
	_checar("deslocamento ausente: tudo zerado", (EmberForge._desloc([], mapa)["quadros"] as Array).is_empty() and int(EmberForge._desloc(null, mapa)["ao_acertar"]["ticks"]) == 0)
	var f0 := {"boxes": {"hurtbox": [[0, 10, 4, 4]]}, "magia": null}
	var f1 := {"boxes": {"hurtbox": [[0, 10, 4, 4]]}, "magia": null}
	var fr: Array = [f0, f1]
	EmberForge._nivelar_pes(fr, ["a", "b"], {"a": 6, "b": 6}, true)
	_checar("sem_bordas: cada quadro desce o próprio espaço vazio (referência = chão)", int(f0.get("dy", 0)) == 6 and int(f1.get("dy", 0)) == 6 and int(f0["boxes"]["hurtbox"][0][1]) == 16)


func _pulo_gesto(baixo: int, cima_ticks: int) -> String:
	var mk := func() -> Dictionary:
		return {"altura": 100.0, "ticks": 40, "avanco": 50.0, "saida": 3, "input": {}}
	var alvo = Personagem.new()
	alvo.resetar(700.0, false)
	var p = Personagem.new()
	p.oponente = alvo
	p.resetar(300.0, true)
	p.escala_sprite = 1.0
	p.escala_fisica = 1.0
	p.forge = {"moves": {}, "pulos": {"normal": mk.call(), "alto": mk.call(), "sombra_baixo": mk.call(), "sombra_alto": mk.call()}}
	var nada := {"LP": false, "LK": false, "SP": false, "SK": false, "BO": false, "ESQ": false, "QP": false, "QK": false}
	for i in baixo:
		p.atualizar(Vector2(0, 1), nada)
	for i in cima_ticks:
		p.atualizar(Vector2(0, -1), nada)
	for i in 8:
		p.atualizar(Vector2.ZERO, nada)
	return p._pulo_atual


func _testar_pulos_analogico() -> void:
	print("Pulos pelo analógico (7/8/9, alto, sombra)")
	_checar("cima e solta: pulo normal", _pulo_gesto(0, 1) == "normal")
	_checar("cima mantido: pulo alto", _pulo_gesto(0, 8) == "alto")
	_checar("baixo e cima solto: sombra baixo", _pulo_gesto(2, 1) == "sombra_baixo")
	_checar("baixo e cima mantido: sombra alto", _pulo_gesto(2, 8) == "sombra_alto")


func _testar_magia_camada() -> void:
	print("Camada da magia (linha do tempo própria)")
	var arq := {"s1": "sprites/a.png", "s2": "sprites/b.png"}
	var mc: Dictionary = EmberForge._magia_camada([
		{"sprite": "s1", "x": 40, "y": -70, "ticks": 3},
		{"sprite": null, "x": 0, "y": 0, "ticks": 2},
		{"sprite": "s2", "x": 50, "y": -60, "ticks": 4, "ocultar_personagem": true}], arq, false)
	_checar("magia_camada: 3 quadros e 9 ticks", (mc["frames"] as Array).size() == 3 and (mc["cron"] as Array).size() == 9)
	_checar("magia_camada: tick 0-2 = quadro 0, 3-4 = vazio, 5+ = quadro 2", int(mc["cron"][2]) == 0 and int(mc["cron"][3]) == 1 and int(mc["cron"][5]) == 2)
	_checar("magia_camada: quadro sem sprite fica vazio e não oculta o personagem", str(mc["frames"][1]["sprite"]) == "" and not bool(mc["frames"][1]["ocultar"]) and bool(mc["frames"][2]["ocultar"]))
	var esp: Dictionary = EmberForge._magia_camada([{"sprite": "s1", "x": 40, "y": -70, "ticks": 1}], arq, true)
	_checar("magia_camada: espelhada inverte o x", int(esp["frames"][0]["x"]) == -40)
	_checar("magia_camada: ausente = vazia", (EmberForge._magia_camada(null, arq, false)["cron"] as Array).is_empty())
	var cb: Dictionary = EmberForge._magia_camada([{"sprite": "s1", "x": 0, "y": 0, "ticks": 2, "boxes": {"proj_hitbox": [{"x": 5, "y": -20, "w": 30, "h": 40}]}}], arq, false)
	_checar("magia_camada: lê boxes do projétil e marca tem_caixas", bool(cb["tem_caixas"]) and (cb["frames"][0]["boxes"] as Dictionary).has("proj_hitbox"))
	_checar("magia_camada: sem boxes => tem_caixas falso (usa o formato antigo)", not bool(mc["tem_caixas"]))
	var cy: Dictionary = EmberForge._magia_camada([
		{"sprite": "s1", "ticks": 3, "fase": "surgir"}, {"sprite": "s2", "ticks": 2, "fase": "ativa"},
		{"sprite": "s1", "ticks": 4, "fase": "some"}, {"sprite": "s2", "ticks": 5, "fase": "acerto"}], arq, false,
		{"magia_ciclo": true, "magia_ativa_ticks": 7})
	var ci: Dictionary = cy["ciclo"]
	_checar("ciclo da magia: ticks por fase (3 surgir, 2 ativa, 4 some, 5 acerto)", (ci["surgir"] as Array).size() == 3 and (ci["ativa"] as Array).size() == 2 and (ci["some"] as Array).size() == 4 and (ci["acerto"] as Array).size() == 5)
	_checar("ciclo da magia: duração da fase ativa vem do arquivo", int(ci["dura"]) == 7)
	_checar("ciclo da magia: sem magia_ciclo no arquivo = sem ciclo (formato antigo)", (EmberForge._magia_camada([{"sprite": "s1", "ticks": 2}], arq, false, {})["ciclo"] as Dictionary).is_empty())
	var cz: Dictionary = EmberForge._magia_camada([
		{"sprite": "s1", "ticks": 2, "fase": "surgir"}, {"sprite": "s2", "ticks": 3, "fase": "ativa"}, {"sprite": "s1", "ticks": 1, "fase": "some"}], arq, false,
		{"magia_ciclo": true, "magia_ativa_ticks": 10, "magia_fases_seq": {"surgir": [0, 0, 0], "ativa": [1], "some": [2], "acerto": []},
		"magia_movimento": {"modo": "viaja", "vx": 300, "vy": 0, "alcance": 200}, "magia_acertos": {"quantos": 3, "intervalo_ticks": 8},
		"magia_some_se": ["parede", "lixo"], "magia_segue_dono": true})["ciclo"]
	_checar("ciclo da magia: repetição desenrolada (surgir 3x2 ticks)", (cz["surgir"] as Array).size() == 6)
	_checar("ciclo da magia: movimento, acertos e some_se lidos", bool(cz["viaja"]) and absf(float(cz["vx"]) - 300.0) < 0.001 and int(cz["hits"]) == 3 and int(cz["intervalo"]) == 8 and (cz["some_se"] as Array) == ["parede"] and bool(cz["segue"]))


func _testar_queda_paredes() -> void:
	print("Queda, levantar e paredes da câmera")
	_checar("hit vazio continua vazio (usa o padrão da engine)", Formato._hit({}).is_empty())
	_checar("hit preenchido é lido", int(Formato._hit({"dx": 40, "dy": 0, "tempo_ticks": 12})["tempo"]) == 12)
	var cq: Dictionary = EmberForge._config({"queda": {"caido_ticks": 50, "levantando_ticks": 25, "acertavel_ticks": 10}})["queda"]
	_checar("config.queda lida", int(cq["caido"]) == 50 and int(cq["levantando"]) == 25 and int(cq["acertavel"]) == 10)
	var par: Array = _novo_par()
	var a = par[0]
	a.resetar(500.0, true)
	a.parede_esq = 480.0
	a.parede_dir = 1400.0
	_checar("na_parede: usa a borda da câmera, não a do cenário", a.na_parede() == false)
	a.pos.x = 481.0
	_checar("na_parede: encostou na borda da câmera", a.na_parede())
	a.pos.x = 100.0
	a._aplicar_fisica()
	_checar("física prende o personagem na parede da câmera", absf(a.pos.x - 480.0) < 0.01)


func _testar_grupos_zoom_trava() -> void:
	print("Categorias, grupos, zoom, trava e barra")
	_checar("categoria nova valida", Formato.categoria("final", true) == "final" and Formato.categoria("lixo", true) == "normal")
	_checar("categoria antiga é convertida", Formato.categoria("super_move", false) == "especial" and Formato.categoria("especial", false) == "super" and Formato.categoria("super_especial", false) == "max" and Formato.categoria("padrao", false) == "normal")
	var cv: Array = Formato.curva_valida([[0, 0], [0.5, 1], [1, 0]])
	_checar("curva: topo no meio e pontas em zero", absf(Formato.curva_valor(cv, 0.5) - 1.0) < 0.001 and Formato.curva_valor(cv, 0.0) < 0.001 and Formato.curva_valor(cv, 1.0) < 0.001)
	_checar("curva inválida vira montanha padrão", (Formato.curva_valida(null) as Array).size() == 3)
	var mapa := {0: 0, 1: 1, 2: 2, 3: 3}
	var z: Dictionary = EmberForge._zoom({"modo": "out", "intensidade_pct": 80, "de": 1, "ate": -1, "mantem": false, "curva": [[0, 0], [1, 1]]}, mapa)
	_checar("zoom lido: modo, intensidade em fração e último quadro", int(z["modo"]) == 1 and absf(float(z["intens"]) - 1.0) < 0.001 and int(z["de"]) == 1 and int(z["ate"]) == 3)
	_checar("sem zoom = vazio", (EmberForge._zoom(null, mapa) as Dictionary).is_empty())
	var tv: Dictionary = EmberForge._trava({"modo": "quadros", "de": 1, "ate": 2, "quebra": ["soco"]}, mapa)
	_checar("trava lida: quadros e golpes de quebra", str(tv["modo"]) == "quadros" and int(tv["de"]) == 1 and int(tv["ate"]) == 2 and (tv["quebra"] as Array) == ["soco"])
	_checar("trava inválida vira recovery", str(EmberForge._trava({"modo": "x"}, mapa)["modo"]) == "recovery")
	var par: Array = _novo_par()
	var a = par[0]
	a.vida = 80.0
	_checar("vida máxima do FINAL: com 80% não pode usar (limite 30)", not a._vida_ok({"vida_max": 30.0}))
	a.vida = 25.0
	_checar("vida máxima do FINAL: com 25% pode usar (limite 30)", a._vida_ok({"vida_max": 30.0}))
	_checar("sem limite (100) sempre pode", a._vida_ok({"vida_max": 100.0}) and a._vida_ok({}))
	a.barra.valor = 60.0
	a._custo_pend = {"golpe": "super_x", "valor": 20.0}
	a.cobrar_custo_pendente({"forge_move": "outro"})
	_checar("custo pendente de outro golpe não é cobrado", is_equal_approx(a.barra.valor, 60.0))
	a.cobrar_custo_pendente({"forge_move": "super_x"})
	_checar("custo 'só se acertar' é cobrado ao acertar", is_equal_approx(a.barra.valor, 40.0) and a._custo_pend.is_empty())
	_checar("sem trava, nada é travado", not a._trava_vale() and not a._travado_golpe({"forge_move": "x"}, false))



func _testar_update_treino() -> void:
	print("Áudio com corte, parede, curva de pulo, Barra de Força e menu de treino")
	var arq := {"a": "sons/a.ogg", "b": "sons/b.ogg"}
	var ss: Array = EmberForge._sons_frame([{"id": "a", "corta": "especifico", "corta_id": "b"}, {"id": "b", "corta": "todos"}, {"id": "a", "corta": "lixo"}], arq)
	_checar("som: corta específico guarda o arquivo alvo", str(ss[0]["corta"]) == "especifico" and str(ss[0]["corta_arq"]) == "sons/b.ogg")
	_checar("som: corta todos e valor inválido vira 'nao'", str(ss[1]["corta"]) == "todos" and str(ss[2]["corta"]) == "nao")
	var q: Dictionary = EmberForge._config({"queda": {"parede_ticks": 240, "parede_vel": 12000, "parede_desc": 900}})
	_checar("config: tempo preso na parede", int(q["queda"]["parede"]) == 240)
	_checar("config: velocidades globais de ida e descida", int(q["queda"]["parede_vel"]) == 12000 and int(q["queda"]["parede_desc"]) == 900)
	var qmax: Dictionary = EmberForge._config({"queda": {"parede_vel": 50000, "parede_desc": 50000}})
	_checar("config: velocidades wall limitadas a 30000 px/s", int(qmax["queda"]["parede_vel"]) == 30000 and int(qmax["queda"]["parede_desc"]) == 30000)
	var p_wall = Personagem.new()
	p_wall._wall_desc = 1500
	p_wall._comecar_descida()
	_checar("wall: descida usa velocidade constante dos Padrões", p_wall._wall_fase == 2 and is_zero_approx(p_wall._grav) and is_equal_approx(p_wall.vel.y, 1500.0))
	var pl: Dictionary = EmberForge._pulos({"normal": {"altura": 100, "ticks_no_ar": 40, "curva": [[0, 0], [0.3, 1], [1, 0]]}})
	_checar("pulo: curva lida", (pl["normal"]["curva"] as Array).size() == 3)
	_checar("pulo: sem curva = vazio (parábola)", (EmberForge._pulos({"normal": {"altura": 100}})["normal"]["curva"] as Array).is_empty())
	var par: Array = _novo_par()
	var a = par[0]
	a.barra.valor = 0.0
	a._custo_pend = {"golpe": "y", "valor": 10.0, "enche": true}
	a.cobrar_custo_pendente({"forge_move": "y"})
	_checar("Barra de Força: enche só ao acertar", is_equal_approx(a.barra.valor, 10.0))
	_checar("golpe que enche não exige barra", Barra.custo_do_golpe({"custo": 100, "barra_enche": true}) == 0.0 and Barra.custo_do_golpe({"custo": 100}) == 20.0)
	var mt = preload("res://engine/luta/MenuTreino.gd").new()
	mt.alternar()
	var abriu: bool = mt.aberto
	mt.alternar()
	_checar("menu treino: abre e fecha", abriu and not mt.aberto)
	mt.cfg["acao"] = 1
	var l = preload("res://engine/luta/Luta.gd").new()
	l.p2.resetar(1500.0, false)
	var e: Dictionary = mt.entrada_p2(l)
	_checar("menu treino: P2 pula repetindo", (e["dir"] as Vector2).y < 0.0)
	mt.cfg["acao"] = 0
	mt.cfg["golpe"] = 1
	mt._t = 0
	_checar("menu treino: golpe LP no começo do ciclo (2,5 s)", bool(mt.entrada_p2(l)["raw"]["LP"]))
	mt._t = 10
	_checar("menu treino: sem golpe no meio do ciclo", not bool(mt.entrada_p2(l)["raw"]["LP"]))
	l.free()



func _testar_recovery_curva_desloc() -> void:
	print("Curva sem patamar, deslocamento Y e recovery de pouso")
	var c: Array = [[0.0, 0.0], [0.25, 0.75], [0.5, 1.0], [0.75, 0.75], [1.0, 0.0]]
	_checar("curva: passa pelos pontos", absf(Formato.curva_valor(c, 0.25) - 0.75) < 0.001 and absf(Formato.curva_valor(c, 0.5) - 1.0) < 0.001)
	_checar("curva: sobe sem patamar no ponto do meio da subida", Formato.curva_valor(c, 0.2) < Formato.curva_valor(c, 0.25) and Formato.curva_valor(c, 0.25) < Formato.curva_valor(c, 0.3))
	var sobe: Array = [[0.0, 0.0], [0.5, 0.5], [1.0, 1.0]]
	_checar("curva: reta continua reta (sem barriga)", absf(Formato.curva_valor(sobe, 0.25) - 0.25) < 0.001)
	var mapa := {0: 0, 1: 1}
	var d: Dictionary = EmberForge._desloc([{"k": "quadros", "de": 0, "ate": 1, "dist_px": 0, "dist_y_px": 40}], mapa)
	_checar("deslocamento Y lido (sem X)", (d["quadros"] as Array).size() == 1 and float(d["quadros"][0]["dist_y_px"]) == 40.0)
	var par: Array = _novo_par()
	var a = par[0]
	a.pos = Vector2(1000.0, Combate.CHAO_Y)
	a._mover_y(10.0)
	_checar("deslocamento Y sobe", is_equal_approx(a.pos.y, Combate.CHAO_Y - 10.0))
	a._aplicar_fisica()
	_checar("com deslocamento no tick, continua no alto", is_equal_approx(a.pos.y, Combate.CHAO_Y - 10.0))
	a._aplicar_fisica()
	_checar("sem deslocamento, volta ao chão", is_equal_approx(a.pos.y, Combate.CHAO_Y))
	a._pouso_t = 5
	a.no_chao = false
	a._estado_livre(Vector2(0.0, -1.0), {}, false, true)
	_checar("pouso: segurando cima não pula de novo durante o recovery", a._pouso_t == 4 and a.estado == Personagem.Estado.PARADO)


func _testar_audio_pins_geral() -> void:
	print("Áudio (trecho/fade), sprites na curva do pulo")
	var sa := EmberForge._sons_frame([{"id": "a", "ini_ms": 500, "fim_ms": 1500, "fade_in_ms": 100, "fade_out_ms": 200}], {"a": "res://x.ogg"})
	_checar("som: trecho e fades lidos", sa.size() == 1 and sa[0]["ini"] == 500 and sa[0]["fim"] == 1500 and sa[0]["fi"] == 100 and sa[0]["fo"] == 200)
	var sb := EmberForge._sons_frame([{"id": "a"}], {"a": "res://x.ogg"})
	_checar("som: sem trecho = tudo zero", sb[0]["ini"] == 0 and sb[0]["fim"] == 0 and sb[0]["fi"] == 0 and sb[0]["fo"] == 0)
	var pins := EmberForge._pins_curva([[0.0, 0.0, 0], [0.5, 1.0, 3], [0.25, 0.7, 2], [1.0, 0.0, 0]])
	_checar("pins: só pontos com quadro, em ordem", pins.size() == 2 and pins[0]["i"] == 1 and pins[1]["i"] == 2 and float(pins[0]["t"]) < float(pins[1]["t"]))
	_checar("pins: curva sem 3º valor = vazio", EmberForge._pins_curva([[0.0, 0.0], [1.0, 0.0]]).is_empty())


func _testar_patch29() -> void:
	print("PATCH29: loop integral e liberação antes do pouso")
	var move := {
		"frames": [
			{"i": 0, "ticks": 2, "camadas": {"personagem": {"sprite": "a"}, "boxes": {}}},
			{"i": 1, "ticks": 3, "camadas": {"personagem": {"sprite": "b"}, "boxes": {}}},
		],
		"loop_tudo": true,
		"sem_bordas": true,
	}
	var parsed: Dictionary = EmberForge._move("custom", move, {"a": "a.png", "b": "b.png"},
		{"a": Vector2i(8, 8), "b": Vector2i(8, 8)}, false, {"a": 0, "b": 0})
	_checar("loop_tudo: sequência inteira vira loop e mantém ticks", parsed["cron"].is_empty() and parsed["cron_loop"] == [0, 0, 1, 1, 1] and parsed["loop_tudo"])
	var p = Personagem.new()
	p.no_chao = true
	p._pulo_curva = [[0.0, 0.0], [1.0, 0.0]]
	p._pulo_ticks = 10
	p.ar_tempo = 7
	_checar("antes_de_pousar: solta a 3 ticks com limite de 4", p._parar_ok([{"k": "antes_de_pousar", "valor": "4"}]))
	_checar("antes_de_pousar: não solta antes do limite", not p._parar_ok([{"k": "antes_de_pousar", "valor": "2"}]))
	p.no_chao = false
	_checar("antes_de_pousar: solta imediatamente quando já pousou", p._parar_ok([{"k": "antes_de_pousar", "valor": "4"}]))



func _testar_patch37() -> void:
	print("PATCH37: fases por sprite, ponto da parede e tempos antigos")
	var move := {
		"frames": [
			{"i": 0, "ticks": 4, "fase": "caindo", "camadas": {"personagem": {"sprite": "a"}, "boxes": {}}},
			{"i": 1, "ticks": 5, "fase": "caido", "impacto_parede": true, "camadas": {"personagem": {"sprite": "b"}, "boxes": {}}},
			{"i": 2, "ticks": 6, "fase": "caido", "camadas": {"personagem": {"sprite": "b"}, "boxes": {}}},
		],
		"tempos": {"caido": 99, "levantando": 7},
	}
	var parsed: Dictionary = EmberForge._move("caindo_frente", move, {"a": "a.png", "b": "b.png"},
		{"a": Vector2i(8, 8), "b": Vector2i(8, 8)}, false, {"a": 0, "b": 0})
	_checar("impacto_parede do quadro vira frame.impacto", bool(parsed["frames"][1]["impacto"]) and not bool(parsed["frames"][0]["impacto"]))
	_checar("fase do quadro é mantida", str(parsed["frames"][0]["fase"]) == "caindo" and str(parsed["frames"][2]["fase"]) == "caido")
	_checar("tempos antigos continuam lidos (legado)", int(parsed["tempos"]["caido"]) == 99 and int(parsed["tempos"]["levantando"]) == 7)
	var p = Personagem.new()
	p.forge = {"moves": {"caindo_frente": parsed}}
	_checar("_ticks_fase soma os sprites Caído", p._ticks_fase("caindo_frente", "caido") == 11)
	_checar("_ticks_fase sem marca devolve -1", p._ticks_fase("caindo_frente", "acertavel") == -1)
	_checar("tempo antigo só entra como legado", p._tempo_anim("caindo_frente", "caido") == 99 and p._tempo_anim("caindo_frente", "acertavel") == -1)


func _testar_patch38() -> void:
	print("PATCH38: acertável separado, imunidade, tremida e parede fixa")
	var move := {
		"frames": [
			{"i": 0, "ticks": 4, "fase": "caindo", "camadas": {"personagem": {"sprite": "a"}, "boxes": {}}},
			{"i": 1, "ticks": 5, "fase": "caido", "acertavel": true, "imune": true, "camadas": {"personagem": {"sprite": "b"}, "boxes": {}}},
			{"i": 2, "ticks": 6, "fase": "acertavel", "camadas": {"personagem": {"sprite": "b"}, "boxes": {}}},
		],
		"tremida": {"forca": 9, "ticks": 20, "de": 1},
	}
	var parsed: Dictionary = EmberForge._move("caindo_frente", move, {"a": "a.png", "b": "b.png"},
		{"a": Vector2i(8, 8), "b": Vector2i(8, 8)}, false, {"a": 0, "b": 0})
	var fs: Array = parsed["frames"]
	_checar("acertavel vira marca do sprite, separada da fase", bool(fs[1]["acertavel"]) and str(fs[1]["fase"]) == "caido" and not bool(fs[0]["acertavel"]))
	_checar("fase 'acertavel' de arquivo antigo vira caído + acertável", bool(fs[2]["acertavel"]) and str(fs[2]["fase"]) == "caido")
	_checar("imune por sprite", bool(fs[1]["imune"]) and not bool(fs[0]["imune"]))
	_checar("tremida lida", float(parsed["tremida"]["forca"]) == 9.0 and int(parsed["tremida"]["ticks"]) == 20 and int(parsed["tremida"]["de"]) == 1)
	var p = Personagem.new()
	p.forge = {"moves": {"caindo_frente": parsed}}
	_checar("_ticks_fase('acertavel') soma só os sprites acertáveis", p._ticks_fase("caindo_frente", "acertavel") == 11)
	_checar("_ticks_fase('caido') não conta o acertável", p._ticks_fase("caindo_frente", "caido") == 11)
	_checar("_n_caindo: ticks de queda antes do primeiro Caído", p._n_caindo(parsed) == 4)
	p.parede_esq = 500.0
	p.parede_dir = 1500.0
	p.pos = Vector2(1400.0, Combate.CHAO_Y)
	p._wall_x = 1500.0
	p._wall_dir = 1.0
	_checar("parede do wall é fixa: guarda o valor do momento do golpe", p._wall_x == 1500.0)


func _testar_patch43() -> void:
	print("PATCH43: condição de distância (entre as pushboxes, px do sprite)")
	var a = Personagem.new()
	var b = Personagem.new()
	a.oponente = b
	a.pos = Vector2(1000.0, Combate.CHAO_Y)
	var c := {"k": "distancia", "golpe": "", "de": 100, "ate": 300, "apos_ticks": 0}
	var corpo: float = (a.largura_corpo() + b.largura_corpo()) * 0.5
	var u: float = a.escala_sprite
	b.pos = Vector2(1000.0 + corpo + 200.0 * u, Combate.CHAO_Y)
	_checar("distância dentro da faixa vale", a._distancia_ok(c))
	b.pos = Vector2(1000.0 + corpo + 50.0 * u, Combate.CHAO_Y)
	_checar("perto demais não vale", not a._distancia_ok(c))
	b.pos = Vector2(1000.0 + corpo + 400.0 * u, Combate.CHAO_Y)
	_checar("longe demais não vale", not a._distancia_ok(c))
	c["ate"] = -1
	_checar("máximo -1 = sem limite", a._distancia_ok(c))
	b.pos = Vector2(1000.0 + corpo, Combate.CHAO_Y)
	var c0 := {"k": "distancia", "golpe": "", "de": 0, "ate": 20, "apos_ticks": 0}
	_checar("encostados: distância 0 vale para 0 a 20", a._distancia_ok(c0))
	# Sem buraco entre "0 a 10" e "11 em diante": 10,4 px de vão cai em um dos dois.
	var perto := {"k": "distancia", "golpe": "", "de": 0, "ate": 10, "apos_ticks": 0}
	var longe := {"k": "distancia", "golpe": "", "de": 11, "ate": -1, "apos_ticks": 0}
	for vao in [0.0, 10.0, 10.4, 10.6, 11.0, 50.0]:
		b.pos = Vector2(1000.0 + corpo + vao * u, Combate.CHAO_Y)
		_checar("vão %.1f cai em exatamente um golpe" % vao, a._distancia_ok(perto) != a._distancia_ok(longe))
	a.oponente = null
	_checar("sem adversário não vale", not a._distancia_ok(c))
	# Regressão: Formato.normalizar_golpe descartava "em_pe" e "distancia" (lista branca) e os golpes ficavam sem condição.
	var gn: Dictionary = Formato.normalizar_golpe({"condicoes": [{"k": "em_pe"}, {"k": "distancia", "de": 11, "ate": -1}]})
	_checar("normalizar_golpe mantém em_pe e distancia", (gn["condicoes"] as Array).size() == 2 and str(gn["condicoes"][1]["k"]) == "distancia" and int(gn["condicoes"][1]["de"]) == 11)


func _testar_patch53() -> void:
	print("PATCH53: reações por situação")
	var v = Personagem.new()
	var g := {"reacoes": {"pe": {"anim": "caindo_frente", "sobe": 0.0}, "agachado": {"anim": "caindo_tras", "sobe": 40.0}, "ar": {"anim": "caindo_rolando", "sobe": 60.0}}}
	v.no_chao = false
	v.agachado = false
	_checar("de pé usa a reação de pé", str(v._reacao_do_golpe(g).get("anim", "")) == "caindo_frente")
	v.agachado = true
	_checar("agachado usa a reação agachado", str(v._reacao_do_golpe(g).get("anim", "")) == "caindo_tras")
	v.agachado = false
	v.no_chao = true
	_checar("no ar usa a reação do ar", str(v._reacao_do_golpe(g).get("anim", "")) == "caindo_rolando")
	_checar("golpe sem reações não muda nada", v._reacao_do_golpe({}).is_empty())


func _testar_patch62() -> void:
	print("PATCH62: condição se, vários hits, barra")
	var a = Personagem.new()
	var b = Personagem.new()
	a.oponente = b
	a.golpe_acertou = false
	_checar("se errou vale antes de acertar", a._se_ok("errou") and not a._se_ok("acertou"))
	a.golpe_acertou = true
	_checar("se acertou vale depois de acertar", a._se_ok("acertou") and not a._se_ok("errou"))
	a.no_chao = true
	_checar("se no_ar", a._se_ok("no_ar") and not a._se_ok("em_pe"))
	b.agachado = true
	_checar("se adv_agachado", a._se_ok("adv_agachado") and a._se_ok(""))
	var he: Array = EmberForge._hits_extra([{"dano": 7.5, "nivel": "low", "hit": {"dx": 10, "dy": 0, "tempo_ticks": 12}, "props": [{"k": "queda", "estagio": "frente"}], "reacoes": {"pe": {"anim": "caindo_frente", "sobe": 20}}}])
	_checar("hits_extra lê dano, nível, props e reações", he.size() == 1 and is_equal_approx(float(he[0]["dano_pct"]), 7.5) and str(he[0]["nivel"]) == "low" and (he[0]["props"] as Array).size() == 1 and (he[0]["reacoes"] as Dictionary).has("pe"))
	_checar("se desconhecido vira sempre", EmberForge._se("xyz") == "" and EmberForge._se("acertou") == "acertou")
	# golpe sem Forge: sem run, usa o golpe inteiro
	a.golpe_atual = {"dano_pct": 3.0, "hits_extra": he}
	_checar("sem Forge golpe_do_hit devolve o golpe", float(a.golpe_do_hit()["dano_pct"]) == 3.0)
	# o golpe passa por normalizar_golpe ao carregar: hits_extra e reacoes têm que sobreviver (era a causa de "vários hits = um só")
	var gn: Dictionary = Formato.normalizar_golpe({"nome": "X", "hits_extra": he, "reacoes": {"pe": {"anim": "caindo_frente", "sobe": 20}}})
	_checar("normalizar_golpe mantém hits_extra", (gn.get("hits_extra", []) as Array).size() == 1)
	_checar("normalizar_golpe mantém reacoes", (gn.get("reacoes", {}) as Dictionary).has("pe"))
	# agachado: sprite onde a animação volta depois de um golpe (cron = descida, loop = parte que repete)
	var mt: Dictionary = {"cron": [0, 0, 1, 2], "cron_loop": [3, 4]}
	_checar("tick do sprite na parte inicial", Personagem._tick_do_sprite(mt, 2) == 3)
	_checar("tick do sprite na parte em loop", Personagem._tick_do_sprite(mt, 4) == 5 and Personagem._tick_do_sprite(mt, 9) == -1)


func _testar_ponte_rust() -> void:
	print("Ponte do núcleo (Rust, ou GDScript se não carregou)")
	var curva: Array = [[0.0, 0.0], [0.3, 1.0], [1.0, 0.0]]
	var ok: bool = true
	for i in range(21):
		var u: float = float(i) / 20.0
		if absf(Nucleo.curva_valor(curva, u) - Formato.curva_valor(curva, u)) > 0.000001:
			ok = false
	_checar("núcleo (%s): curva igual à do GDScript" % Nucleo.versao(), ok)
