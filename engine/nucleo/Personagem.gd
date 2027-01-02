extends RefCounted

# Regras de um lutador: estados, física, golpes e combo.
# Não desenha nada e não lê arquivos.
# Pulo: decolagem no chão (4 frames no normal, 2 na sombra). A direção é escolhida
# na decolagem e fica travada até cair. Sem controle aéreo.
# Escala: corpo e hitbox crescem; velocidade e altura do pulo ficam em px.

const Barra = preload("res://engine/nucleo/Barra.gd")
const Combate = preload("res://engine/nucleo/Combate.gd")
const Formato = preload("res://engine/formato/Formato.gd")
const Nucleo = preload("res://engine/nucleo/Nucleo.gd")

enum Estado { PARADO, ANDANDO, PULANDO, DEFENDENDO, ATACANDO, GOLPEADO, CAIDO, LEVANTANDO, ESQUIVANDO, KO, DECOLANDO, PARRY, GUARDA_QUEBRADA }

const NOMES_ESTADO := ["PARADO", "ANDANDO", "PULANDO", "DEFENDENDO", "ATACANDO", "GOLPEADO", "CAIDO", "LEVANTANDO", "ESQUIVANDO", "KO", "DECOLANDO", "PARRY", "GUARDA_QUEBRADA"]
const DT: float = 1.0 / 60.0
# Todos os pulos: 20% mais baixos e 20% mais curtos no ar. Com o mesmo impulso (v), gravidade x1,25:
# altura = v^2 / (2g) cai 20% e tempo no ar = 2v / g também cai 20%.
const GRAVIDADE: float = Combate.GRAVIDADE

# Velocidade inicial do pulo (px/s; negativo sobe). Sombra: 25% acima do normal.
const VEL_NORMAL_ALTO: float = Combate.VEL_NORMAL_ALTO
const VEL_NORMAL_BAIXO: float = Combate.VEL_NORMAL_BAIXO
const VEL_SOMBRA_ALTO: float = Combate.VEL_SOMBRA_ALTO
const VEL_SOMBRA_BAIXO: float = Combate.VEL_SOMBRA_BAIXO
# Frames de decolagem no chão antes de sair do chão.
const DECOLAGEM_NORMAL: int = Combate.DECOLAGEM_NORMAL
const DECOLAGEM_SOMBRA: int = Combate.DECOLAGEM_SOMBRA

const VEL_ANDAR: float = Combate.VEL_ANDAR
const CHAO_Y: float = Combate.CHAO_Y
const LIMITE_ESQ: float = Combate.LIMITE_ESQ
const LIMITE_DIR: float = Combate.LIMITE_DIR
# Blow Off: o oponente é arremessado para longe (ARREMESSO_DISTANCIA). Se ele estiver na metade da tela
# em direção à qual está sendo jogado (perto da parede), é arremessado contra a parede.
const ARREMESSO_FRAMES: int = Combate.ARREMESSO_FRAMES
const ARREMESSO_DISTANCIA: float = Combate.ARREMESSO_DISTANCIA
const IMPOSING_FRAMES: int = Combate.IMPOSING_FRAMES
const STUN_FRAMES: int = Combate.STUN_FRAMES
# Comando padrão dos 4 pulos quando o arquivo não traz "input" (valores de fábrica da Forge).
const PULOS_PADRAO := {
	"normal": {"seq": [8], "botao": "", "janela": 20, "tol": 6},
	"alto": {"seq": [2, 8], "botao": "", "janela": 20, "tol": 6},
	"sombra_baixo": {"seq": [8], "botao": "ESQ", "janela": 20, "tol": 6},
	"sombra_alto": {"seq": [2, 8], "botao": "ESQ", "janela": 20, "tol": 6},
}
# Todas as barras valem 100 (100%). O dano de golpes do .ember vem em % da vida (dano_pct).
# Golpes antigos (personagem.json) guardam o dano numa escala de 1000; DANO_LEGADO converte para %.
const VIDA_MAX: float = 100.0
const DANO_LEGADO: float = 0.1
const HITSTUN: int = Combate.HITSTUN
const HITSTUN_BLOWBACK: int = Combate.HITSTUN_BLOWBACK
const BLOQUEIO: int = Combate.BLOQUEIO
const CAIDO_FRAMES: int = Combate.CAIDO_FRAMES
const CAIDO_BLOWOFF: int = Combate.CAIDO_BLOWOFF
const LEVANTAR_FRAMES: int = Combate.LEVANTAR_FRAMES
# Esquiva: distância fixa para todos (22 frames x 330 px/s = 121 px), sem custo.
# Para frente atravessa o oponente; com o direcional para trás, rola para trás.
const ESQUIVA_FRAMES: int = Combate.ESQUIVA_FRAMES
const ESQUIVA_VEL: float = Combate.ESQUIVA_VEL
const ESQUIVA_RECARGA: int = Combate.ESQUIVA_RECARGA
const CUSTO_LEVANTAR: float = Combate.CUSTO_LEVANTAR

# Just defense (parry): apertar para trás logo antes do golpe encostar.
# Segurar para trás desde antes é defesa normal. Janela de 5 frames (~83 ms).
const JANELA_PARRY: int = Combate.JANELA_PARRY
const PARRY_RECARGA: int = 24
const PARRY_FRAMES: int = Combate.PARRY_FRAMES
const PARRY_AVISO: int = Combate.PARRY_AVISO

# Barra de defesa: cada golpe defendido gasta uma parte. Chegou a zero, a guarda quebra.
const GUARDA_MAX: float = Combate.GUARDA_MAX
const GUARDA_CUSTO := Combate.GUARDA_CUSTO
const GUARDA_QUEBRADA_FRAMES: int = Combate.GUARDA_QUEBRADA_FRAMES
const GUARDA_REGEN_ESPERA: int = Combate.GUARDA_REGEN_ESPERA
const GUARDA_REGEN_POR_FRAME: float = Combate.GUARDA_REGEN_POR_FRAME

# Golpes fortes (força 2 ou 3) causam 30% menos dano.
const FORCA_FORTE: int = Combate.FORCA_FORTE

# Quick (QP, QK): executa o golpe forte (SP, SK) na hora, sem a parte lenta
# (startup). No controle: os dois socos = QP, os dois chutes = QK. Cada uso enche a barra PULSE. Ela esvazia sozinha (99 -> 0 em 5 s), mas só depois de
# 2 s sem usar Quick. Cheia (100), entra em FLATLINE: o personagem pisca vermelho, perde a defesa
# 15% mais rápido, anda mais devagar e não pode usar Quick até o Pulse zerar.
const PULSE_POR_USO: float = Combate.PULSE_POR_USO
const PULSE_ESPERA: int = Combate.PULSE_ESPERA
const PULSE_DECAI_FRAME: float = Combate.PULSE_DECAI_FRAME
const FLATLINE_VEL: float = Combate.FLATLINE_VEL
const FLATLINE_GUARDA: float = Combate.FLATLINE_GUARDA
const QUICK_JANELA_COMBO: int = Combate.QUICK_JANELA_COMBO
const REDUCAO_DANO_FORTE: float = Combate.REDUCAO_DANO_FORTE
const CUSTO_GUARD_CANCEL: float = Combate.CUSTO_GUARD_CANCEL
const CORPO_LARGURA: float = 50.0
const CORPO_ALTURA: float = 120.0
const ESCALA_MIN: float = 0.5
const ESCALA_MAX: float = 6.0
# TAMANHO GERAL dos personagens do formato antigo (multiplica altura_px). Era 2.7; agora 2.0 (cerca de
# 25% menor). Para personagens do .ember o tamanho é Combate.ESCALA_PIXEL.
const TAMANHO_GERAL: float = 2.0 * Combate.TAMANHO
const JANELA_PULO_SOMBRA: int = Combate.JANELA_PULO_SOMBRA
const JANELA_SOMBRA_ARQUIVO: int = 15   # pulos do .ember: ticks desde que o analógico esteve para baixo
const JANELA_COMBO: int = Combate.JANELA_COMBO
const DIRECAO_SALTO_MIN: float = Combate.DIRECAO_SALTO_MIN

var golpes: Array = []
var barra = Barra.new()
var escala: float = 1.0
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var no_chao: bool = false
var direita: bool = true
var vida: float = VIDA_MAX
var estado: Estado = Estado.PARADO
var tempo: int = 0
var duracao: int = 0
var total_ataque: int = 0
var golpe_atual: Dictionary = {}
var golpe_acertou: bool = false
var _run_acertado: int = -1          # golpe com vários hits: índice do último bloco active que acertou
var combo: int = 0
var janela_combo: int = 0
var dano_combo: float = 0.0
var oponente = null
var bloqueando: bool = false
var bloqueado: bool = false
var caido_recuperavel: bool = true
var arremessado: bool = false  # voando até a parede por um Blow Off (sem atrito no ar)
var _modo_arquivo: bool = false     # os golpes têm "input" do .ember: a engine só lê e executa
var _hist_bt: Array = []            # por tick: botões que acabaram de ser apertados
var _bt_antes: Dictionary = {}
var _grav: float = GRAVIDADE        # gravidade do momento (os pulos do arquivo mudam)
var _pulo_atual: String = ""        # normal, alto, sombra_alto ou sombra_baixo (pulos do arquivo)
var _pulo_ticks: int = 0
var _pulo_curva: Array = []   # curva da Forge para a altura do pulo (vazio = parábola da física)
var _pulo_alt: float = 0.0
var _pulo_pins: Array = []            # sprites fixados nos pontos da curva: [{t, i}] (quadro i a partir do instante t)
var _pouso_t: int = 0                # ticks de recovery de aterrissagem que faltam (quadros "recovery" no fim do pulo)
var _trv_solto: bool = false          # a trava de movimento já foi solta por condição/estado
var _trava_ate: int = -1              # golpe com trava: só pode acabar depois deste tick
var _trava_t: int = 0                 # ticks que o golpe aéreo está parado no último quadro ("Trava")
var _tentou: Dictionary = {}           # golpes de "chance única" já tentados: chave -> estava no ar quando tentou
var _anim_off: int = 0                 # ticks somados ao relógio da animação (voltar de um golpe no sprite escolhido, ex.: agachado)
var _ret_nome: String = ""            # animação (ex.: agachado) guardada quando um golpe começa sem sair do estado
var _ar_anim: Dictionary = {}          # animação do pulo guardada quando um golpe aéreo começa (volta de onde parou, não do quadro 0)
var _pulo_espera: int = 0              # ticks que faltam para poder pular de novo (intervalo entre saltos)
var _manter_t: int = 0
var _pouso_move: String = ""         # move do pulo que está tocando o recovery
var _dy_acum: float = 0.0            # deslocamento Y (px, + = para cima) aplicado pelo bloco Deslocamento
var _dy_tick: bool = false           # houve deslocamento Y neste tick
var _anim_nome: String = ""         # animação do Forge em curso e há quantos ticks ela toca
var _anim_t: int = 0
var _som_nome: String = ""
var _som_idx: int = -1
var _stun: bool = false
var _imposing: bool = false
var _wall: bool = false             # golpe com a prop wall: animação arremessado_parede
var _ricochete: bool = false        # vai bater na parede e voltar
var _ricochete_volta: bool = false  # já está voltando: animação rebatido
var _wall_fase: int = 0             # wall: 0 = voando até a parede, 1 = grudado nela (último sprite), 2 = caindo até o chão (caindo_indefeso)
var _wall_grudado: int = 0          # ticks grudado na parede, no último sprite do arremesso
var _wall_desc: int = 0             # velocidade da descida até o chão, px/s (0 = o tempo da animação caindo_indefeso)
var _wall_dir: float = 1.0          # lado da parede (+1 direita, -1 esquerda)
var _wall_t_caido: int = 0          # wall, fase 3 (no chão): tick em que começa o estágio Caído (depois de tocar todos os sprites de queda)
var _ult_t: int = 0                 # último tick de animação calculado por _indice_forge (para Acertável por ticks)
var _wall_x: float = LIMITE_DIR     # posição da parede do wall: a borda visível da câmera NO MOMENTO do golpe; não anda depois
var _wall_tc: int = 0               # ticks de voo até bater na parede
var _wall_t0: int = 0               # `tempo` em que começou a animação da fase atual
var _wall_prox: float = 0.0         # 0 a 1: quão perto da parede estava (altura da volta do ricochete)
var _queda_tras: bool = false
# Cursor de animação dos moves com "parar_se" (andando_*, correndo...): anda frame a frame lendo o analógico.
var _cur_i: int = 0
var _cur_t: int = 0
var _cur_est: Dictionary = {"pass": {}, "dir": {}}
var _cur_fim: bool = false          # a animação terminou (o último frame fica parado)
var _cur_forcar: bool = false       # sair do loop na hora (trocou de movimento ou golpe em nao_quebra)
var _manter: String = ""            # movimento com fases que está tocando o recovery antes de sair
var _pendente: Dictionary = {}      # golpe que espera o recovery do movimento (nao_quebra)
var _pendente_t: int = 0
var _correndo: bool = false         # correndo (comando [6,6] do arquivo), enquanto segura para frente
var _roll_back: bool = false        # quick recovery: levantando com a animação roll_back
var dano_sem_revide: float = 0.0    # % de vida perdida sem causar dano ao oponente (25% = stun)
var _prox_visto: bool = false       # "proximo": o evento que o frame espera já aconteceu
var _prox_espera: int = 0
var _prox_total: int = 0
var _res_cache: Dictionary = {}     # move_resolvido por nome (a cadeia de fallback é fixa por personagem)
var _cargas: Dictionary = {}        # golpes charge: ticks segurando a direção e folga depois de soltar
var _disparo_ago: int = 999         # ticks desde o último comando disparado (buffer não repete o mesmo toque)
var _esq_vel: float = Combate.ESQUIVA_VEL   # velocidade da esquiva em curso (backdash e roll vêm da config)
var carga_tras_t: float = 0.0
var carga_baixo_t: float = 0.0
var frames_desde_baixo: int = 999
var pulo_sombra: bool = false
var pulo_direcao_x: float = 0.0
var guarda: float = GUARDA_MAX
var frames_sem_guarda: int = 0
var parry_janela: int = 0
var parry_trava: int = 0
var parry_aviso: int = 0
var guarda_aviso: int = 0
var esquiva_dir: float = 1.0
var _esq_backdash: bool = false
var _esq_alt: float = 0.0           # altura (px físicos) do arco do backdash; 0 = rente ao chão
var esquiva_trava: int = 0
var reacao: String = "alto"
var relogio: int = 0
var _tras_antes: bool = false
var pulse: float = 0.0
var pulse_ocioso: int = 0
var flatline: bool = false
# --- Ember Forge: dados por frame (boxes, ticks, magia) ---
var forge: Dictionary = {}
var escala_sprite: float = TAMANHO_GERAL   # desenho e boxes do .ember (Combate.ESCALA_PIXEL)
var escala_fisica: float = TAMANHO_GERAL   # px do sprite -> px de mundo em movimento (Combate.ESCALA_FISICA)
var agachado: bool = false
var ar_tempo: int = 0
var parado_t: int = 0
var defesa_aviso: int = 0
var reacao_nivel: String = "mid"
var _corpo_l: Vector2 = Vector2.ZERO   # pushbox suavizada: bordas (menor, maior) para a frente
var _corpo_ok: bool = false
var _hist: Array = []
var _hist_golpes: Array = []
var _ult_idx_tag: int = -1
var _magia_nasceu: bool = false     # magia com ciclo de vida: já nasceu neste golpe
var _solta_tick: int = -1           # tick do golpe em que a magia foi solta (-1 = ainda presa / sem magia)
# Blocos de golpe: movimento programado, sons por sprite e encadeamento.
var _mov_frames: int = 0
var _mov_vx: float = 0.0
# Deslocamento do Forge ("deslocamentos"): extra somado à velocidade do golpe.
var _desl_vx: float = 0.0      # o que foi somado em vel.x no tick anterior
var parede_esq: float = LIMITE_ESQ   # paredes = bordas visíveis da câmera (a Luta atualiza todo tick)
var parede_dir: float = LIMITE_DIR
var _trv_nome: String = ""           # move cuja trava de movimento está valendo ("" = nenhuma)
var _trv_t: int = 0                  # ticks desde que esse move começou
var _custo_pend: Dictionary = {}     # custo de barra que só é cobrado se o golpe acertar: {golpe, valor}
var _levanta_costas: bool = false    # caiu de costas: levanta com levantando_costas
var _lev_forca: String = ""         # levantar escolhido na Forge no golpe de queda: "frente", "costas" ou "" (padrão)
var _lev_da_parede: bool = false     # levantando depois de cair pela parede: o limite da sala segura, não a câmera
var _anim_sit: String = ""           # animação de quem apanha escolhida para a situação (de pé / agachado / no ar) pelo golpe; ganha da _anim_hit
var _anim_hit: String = ""           # animação de hit escolhida na Forge para quem cai por este golpe ("" = a do próprio hit)
var _recuo_t: int = 0          # ticks de recuo que faltam (ao acertar / ao bloquear)
var _recuo_vx: float = 0.0     # velocidade do recuo (px/s, já com escala e direção)
var _cadeia: int = 0
var _ultimo_idx_som: int = -2
# Fila de eventos para a Luta tocar sons: {"tipo": String, "golpe": Dictionary}
var eventos: Array = []


# Dano de um golpe depois da redução dos golpes fortes.
static func dano_do_golpe(g: Dictionary) -> float:
	# .ember: o dano é o valor exato definido na Forge (% da vida), sem redução por força.
	if float(g.get("dano_pct", -1.0)) >= 0.0:
		return float(g["dano_pct"])
	var d: float = float(g["dano"]) * DANO_LEGADO
	if int(g["forca"]) >= FORCA_FORTE:
		d *= 1.0 - REDUCAO_DANO_FORTE
	return d

# ---------- Ciclo de vida ----------

func definir_golpes(lista: Array) -> void:
	golpes = []
	_modo_arquivo = false
	for g in lista:
		if typeof(g) == TYPE_DICTIONARY:
			var n: Dictionary = Formato.normalizar_golpe(g)
			golpes.append(n)
			if not (n["input"] as Dictionary).is_empty():
				_modo_arquivo = true


func definir_forge(f: Dictionary, esc: float) -> void:
	forge = f
	# Personagem do Forge (.ember v2) sempre usa os comandos do arquivo (correr, backdash, pulo), mesmo sem nenhum golpe ainda.
	if not f.is_empty():
		_modo_arquivo = true
	_res_cache = {}
	escala = clampf(esc, ESCALA_MIN, ESCALA_MAX)
	escala_sprite = escala
	escala_fisica = Combate.ESCALA_FISICA


# Prefixo dos movimentos de sprite do pulo atual: normal = "pulando", alto = "pulando_alto", etc.
func _prefixo_pulo() -> String:
	match _pulo_atual:
		"alto":
			return "pulando_alto"
		"sombra_baixo":
			return "pulando_sombra_baixo"
		"sombra_alto":
			return "pulando_sombra_alto"
	return "pulando"


func tem_forge() -> bool:
	return not forge.is_empty()


# Move do Forge que a engine toca agora, com as reservas obrigatórias do formato.
func nome_move() -> String:
	if _pouso_t > 0 and estado == Estado.PARADO and _pouso_move != "":
		return _pouso_move
	if _trv_nome != "" and (estado == Estado.PARADO or estado == Estado.ANDANDO or estado == Estado.DEFENDENDO) and _trava_vale():
		return _trv_nome   # trava de movimento: a animação do move fica até a regra acabar
	if _manter != "" and (estado == Estado.PARADO or estado == Estado.ANDANDO or estado == Estado.DEFENDENDO):
		return _manter
	var frente: float = 1.0 if direita else -1.0
	match estado:
		Estado.ATACANDO:
			return str(golpe_atual.get("forge_move", ""))
		Estado.PARADO:
			if agachado:
				return "defesa_agachado" if defesa_aviso > 0 else "agachado"
			if defesa_aviso > 0:
				return "defesa_neutra"
			return "afk" if parado_t > 600 else "parado"
		Estado.ANDANDO:
			return "correndo" if (_correndo and not _move_ok("correndo").is_empty()) else "andando_frente"
		Estado.DEFENDENDO:
			if agachado:
				return "defesa_agachado" if defesa_aviso > 0 else "agachado"
			return "defesa_neutra" if (defesa_aviso > 0 or guarda_aviso > 0) else "andando_costas"
		Estado.DECOLANDO:
			# A animação do pulo só começa depois que sai do chão: antes disso, a agachada (ou o parado).
			return "agachado" if not _move_ok("agachado").is_empty() else "parado"
		Estado.PULANDO:
			# Cada um dos 4 pulos tem o seu conjunto de sprites; sem quadros nele, cai no do pulo normal (move_resolvido).
			var pre: String = _prefixo_pulo()
			if pulo_direcao_x * frente > 0.1:
				return pre + "_frente"
			if pulo_direcao_x * frente < -0.1:
				return pre + "_tras"
			return pre
		Estado.GOLPEADO:
			if bloqueado:
				if no_chao:
					return "defesa_aerea"
				if agachado:
					return "defesa_agachado"
				return "defesa_alta" if reacao_nivel == "overhead" else "defesa_neutra"
			if _imposing:
				return "caindo_indefeso"
			if _anim_sit != "":
				return _anim_sit
			if _stun:
				return "stun"
			return "hit_" + reacao_nivel
		Estado.CAIDO, Estado.KO:
			if _wall:
				if _wall_fase >= 2:
					return "caindo_indefeso"   # desceu da parede: cai sem poder fazer nada até o chão
				return _anim_hit if _anim_hit != "" else "arremessado_parede"
			if _anim_sit != "" and not _ricochete_volta:
				return _anim_sit
			if _anim_hit != "" and not _ricochete_volta:
				return _anim_hit
			if _ricochete_volta:
				return "rebatido"
			if _queda_tras:
				return "caindo_tras"
			return "caindo_rolando" if reacao == "rasteira" else "caindo_frente"
		Estado.LEVANTANDO:
			if _roll_back:
				return "roll_back"
			return "levantando_costas" if _levanta_costas else "levantando_frente"
		Estado.ESQUIVANDO:
			if _esq_backdash:
				return "backdash"
			return "roll_back" if esquiva_dir * frente < 0.0 else "roll"
		Estado.PARRY:
			return "parry"
		Estado.GUARDA_QUEBRADA:
			return "guarda_quebrada"
	return "parado"


func _move_ok(nome: String) -> Dictionary:
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome, {})
	return m if not (m.get("frames", []) as Array).is_empty() else {}


func move_resolvido(nome: String) -> Dictionary:
	if _res_cache.has(nome):
		return _res_cache[nome]
	var cadeia: Array = [nome]
	if nome.begins_with("pulando_") and nome != "pulando_frente" and nome != "pulando_tras":
		# pulando_alto_frente -> pulando_alto -> pulando_frente -> pulando
		var dir: String = ""
		var base: String = nome
		for d in ["_frente", "_tras"]:
			if nome.ends_with(d):
				dir = d
				base = nome.trim_suffix(d)
		cadeia.append(base)
		cadeia.append("pulando" + dir)
		cadeia.append("pulando")
	match nome:
		"defesa_alta":
			cadeia.append("defesa_neutra")
		"defesa_aerea":
			cadeia.append("defesa_agachado")
		"pulando_frente", "pulando_tras":
			cadeia.append("pulando")
		"andando_costas":
			cadeia.append("defesa_neutra")
		"levantando_costas":
			cadeia.append("levantando_frente")
		"levantando_frente":
			cadeia.append("levantando_costas")
		"caindo_tras":
			cadeia.append("caindo_frente")
		"caindo_rolando", "caindo_indefeso", "rebatido", "arremessado_parede":
			cadeia.append("caindo_frente")
		"hit_overhead", "hit_low":
			cadeia.append("hit_mid")
		"roll_back":
			cadeia.append("backdash")
			cadeia.append("roll")
		"backdash":
			cadeia.append("roll_back")
			cadeia.append("roll")
		"afk":
			cadeia.append("parado")
	cadeia.append("parado")
	var achado: Dictionary = {}
	for n in cadeia:
		var m: Dictionary = _move_ok(str(n))
		if not m.is_empty():
			achado = m
			break
	_res_cache[nome] = achado
	return achado


# Índice do frame no tick t do move: passadas com repetições (cron), depois o trecho que repete para
# sempre (cron_loop) ou, se não houver, o último frame fica parado.
static func _idx_cron(m: Dictionary, t: int) -> int:
	var cron: Array = m["cron"]
	var lp: Array = m.get("cron_loop", [])
	if t < cron.size():
		return int(cron[maxi(t, 0)])
	if not lp.is_empty():
		return int(lp[(t - cron.size()) % lp.size()])
	return int(cron[cron.size() - 1])


# Ticks do pulo que tocam no ar: tudo antes dos quadros "recovery" do fim (que tocam na aterrissagem).
func _n_ar(m: Dictionary) -> int:
	var cron: Array = m["cron"]
	var frames: Array = m["frames"]
	for t in range(1, cron.size()):
		var fr: Dictionary = frames[int(cron[t])]
		if str(fr.get("fase", "")) == "recovery":
			return t
	return cron.size()


# Intervalo mínimo (ticks) entre saltos do pulo atual, conforme a Forge.
func _intervalo_do_pulo() -> int:
	if forge.is_empty():
		return 0
	var dp: Dictionary = (forge.get("pulos", {}) as Dictionary).get(_pulo_atual, {})
	return int(dp.get("intervalo", 0))


# Começa o recovery de aterrissagem (quadros "recovery" do move do pulo), se houver.
func _iniciar_pouso() -> void:
	_pouso_t = 0
	if forge.is_empty():
		return
	_pulo_espera = _intervalo_do_pulo()   # intervalo mínimo entre saltos (config da Forge)
	var nm: String = nome_move()
	var m: Dictionary = move_resolvido(nm)
	# Pulo com trechos (movimento dinâmico): o recovery da aterrissagem é tocado pelo cursor (_manter), não por aqui.
	if m.is_empty() or bool(m.get("dinamico", false)) or not (m.get("cron_loop", []) as Array).is_empty():
		return
	var n: int = (m["cron"] as Array).size()
	var k: int = _n_ar(m)
	if k > 0 and k < n:
		_pouso_t = n - k
		_pouso_move = nm


# Frame do Forge que está na tela agora (vazio se o personagem não usa o formato novo).
func quadro_forge() -> Dictionary:
	if forge.is_empty():
		return {}
	var m: Dictionary = move_resolvido(nome_move())
	var i: int = _indice_forge(m)
	return {} if i < 0 else (m["frames"] as Array)[i]


# Índice do frame do move m que está na tela agora (-1 = nenhum).
func _indice_forge(m: Dictionary, nome_f: String = "") -> int:
	if m.is_empty():
		return -1
	var nome: String = nome_f if nome_f != "" else nome_move()
	var cron: Array = m["cron"]
	var n: int = cron.size()
	if n == 0 and (m.get("cron_loop", []) as Array).is_empty():
		return -1
	var frames: Array = m["frames"]
	if estado == Estado.PULANDO and not _pulo_pins.is_empty() and _pulo_ticks > 0 and not frames.is_empty():
		# Sprites fixados na curva do pulo: vale o do último ponto já alcançado.
		var u: float = float(ar_tempo) / float(_pulo_ticks)
		var q: int = 0
		for pin in _pulo_pins:
			if float(pin["t"]) <= u:
				q = int(pin["i"])
		return clampi(q, 0, frames.size() - 1)
	if bool(m.get("dinamico", false)) and estado != Estado.ATACANDO:
		return clampi(_cur_i if nome == _anim_nome else 0, 0, frames.size() - 1)
	var t: int = 0
	if estado == Estado.ATACANDO:
		t = tempo - 1
	elif bool(m["loop"]) and n > 0:
		t = relogio % n
	elif _pouso_t > 0 and estado == Estado.PARADO and nome == _pouso_move:
		t = n - _pouso_t   # recovery da aterrissagem: os quadros finais tocam no chão
	elif estado == Estado.PULANDO or estado == Estado.DECOLANDO:
		t = ar_tempo
		if _pulo_ticks > 0 and n > 0:
			var n_ar: int = _n_ar(m)
			t = mini(int(float(ar_tempo) / float(_pulo_ticks) * float(n_ar)), n_ar - 1)
	elif _wall and estado == Estado.CAIDO:
		# wall: o voo e a queda tocam os sprites desde o primeiro, nos ticks de cada um; grudado na parede fica no último sprite
		if _wall_fase == 1:
			# Grudado: já no sprite de impacto (marcado na Forge; sem marca, o último), sem espera.
			for k in range(frames.size()):
				if bool(frames[k].get("impacto", false)):
					return k
			t = n - 1
		else:
			t = tempo - _wall_t0
			if _wall_fase >= 2:
				# caindo_indefeso toca TODOS os sprites de queda, sem pular nenhum, e só então fica no sprite Caído.
				var nc: int = _n_caindo(m)
				if _wall_fase == 2:
					t = mini(t, maxi(nc - 1, 0))          # ainda no ar: segura no último sprite de queda
				elif tempo >= _wall_t_caido:
					t = nc + (tempo - _wall_t_caido)       # no chão: estágio Caído (fica no sprite até acabar o tempo)
	elif bool(m.get("usa_trechos", false)):
		t = _anim_t + (_anim_off if nome == _anim_nome else 0)
	else:
		t = tempo + (_anim_off if nome == _anim_nome else 0)
	_ult_t = t
	return _idx_cron(m, t)


# Quantos ticks da animação são de queda (antes do primeiro sprite marcado Caído; sem marcas, a animação toda).
func _n_caindo(m: Dictionary) -> int:
	var cron: Array = m["cron"]
	var frames: Array = m["frames"]
	for t in range(cron.size()):
		if str(frames[int(cron[t])].get("fase", "")) == "caido":
			return t
	return cron.size()


func _rects_forge(f: Dictionary, tipo: String, origem: Vector2 = Vector2.INF) -> Array:
	var r: Array = []
	if f.is_empty():
		return r
	var o: Vector2 = pos if origem == Vector2.INF else origem
	for b in (f["boxes"] as Dictionary).get(tipo, []):
		var w: float = float(b[2]) * escala_sprite
		var x: float = float(b[0]) * escala_sprite
		r.append(Rect2(o.x + x if direita else o.x - x - w, o.y + float(b[1]) * escala_sprite, w, float(b[3]) * escala_sprite))
	return r


# Onde o personagem pode ser acertado (várias hurtboxes). Sem dados do Forge: o corpo inteiro.
func hurt_rects() -> Array:
	if tem_forge():
		var r: Array = _rects_forge(quadro_forge(), "hurtbox")
		if not r.is_empty():
			return r
	return [corpo_rect()]


# Hitboxes que causam dano agora (só em frames "active" do Forge).
func hit_rects() -> Array:
	if tem_forge() and estado == Estado.ATACANDO:
		var f: Dictionary = quadro_forge()
		if f.is_empty() or str(f["fase"]) != "active":
			return []
		return _rects_forge(f, "hitbox")
	if hitbox_ativa():
		return [hitbox_rect()]
	return []


# Throwbox (agarrão) só vale em quadros "active", como a hitbox.
func throw_rects() -> Array:
	if tem_forge() and estado == Estado.ATACANDO and not golpe_atual.is_empty():
		var f: Dictionary = quadro_forge()
		if f.is_empty() or str(f["fase"]) != "active":
			return []
		return _rects_forge(f, "throwbox")
	return []


func armadura_ativa() -> bool:
	return tem_forge() and not _rects_forge(quadro_forge(), "armor").is_empty()


func proxguard_rects() -> Array:
	return _rects_forge(quadro_forge(), "proxguard") if tem_forge() else []


# Quadro da camada da magia (linha do tempo própria) preso ao corpo neste tick. {} = não há, já foi solta
# ou a camada acabou. Só vale em golpe cujo arquivo traz "magia_camada".
func magia_anexada() -> Dictionary:
	if not tem_forge() or estado != Estado.ATACANDO or _solta_tick >= 0:
		return {}
	var m: Dictionary = move_resolvido(nome_move())
	if m.is_empty():
		return {}
	var mc: Dictionary = m.get("magia_cam", {})
	if not (mc.get("ciclo", {}) as Dictionary).is_empty():
		return {}                  # com ciclo de vida a magia é uma entidade própria (nasce no quadro marcado)
	var cron: Array = mc.get("cron", [])
	var t: int = maxi(tempo - 1, 0) - magia_ticks(m).x      # a camada só começa no quadro marcado
	if t < 0 or t >= cron.size():
		return {}
	return (mc["frames"] as Array)[int(cron[t])]


# Ticks do golpe em que a magia COMEÇA (x) e em que passa a CAUSAR DANO (y): a primeira vez que o quadro
# marcado na Forge aparece na linha do tempo do golpe (com repetições, se houver).
func magia_ticks(m: Dictionary) -> Vector2i:
	if m.has("_magia_t"):
		return m["_magia_t"]
	var ini: int = int(m.get("magia_ini", 0))
	var dano: int = int(m.get("magia_dano", ini))
	var ti: int = -1
	var td: int = -1
	var lim: int = (m["cron"] as Array).size() + (m.get("cron_loop", []) as Array).size() + 2
	if lim > 2:
		for t in range(lim):
			var i: int = _idx_cron(m, t)
			if ti < 0 and i == ini:
				ti = t
			if td < 0 and i == dano:
				td = t
			if ti >= 0 and td >= 0:
				break
	var r := Vector2i(maxi(ti, 0), maxi(td, 0))
	m["_magia_t"] = r
	return r


# Solta a magia no frame marcado com a tag "solta".
func _forge_tags() -> void:
	if not tem_forge() or estado != Estado.ATACANDO:
		return
	var m: Dictionary = move_resolvido(nome_move())
	if m.is_empty():
		return
	var cron: Array = m["cron"]
	if cron.is_empty():
		return
	var idx: int = _idx_cron(m, maxi(tempo - 1, 0))
	var ciclo: bool = not ((m.get("magia_cam", {}) as Dictionary).get("ciclo", {}) as Dictionary).is_empty()
	if ciclo and not _magia_nasceu and maxi(tempo - 1, 0) >= magia_ticks(m).x:
		_magia_nasceu = true
		eventos.append({"tipo": "magia_ciclo", "golpe": golpe_atual, "move": m, "idx": idx, "t0": maxi(tempo - 1, 0)})
	if idx == _ult_idx_tag:
		return
	_ult_idx_tag = idx
	for t in (m["frames"][idx]["tags"] as Array):
		if ciclo:
			break                  # com ciclo, "Soltar magia" não é usado
		if str(t["k"]) == "solta":
			if _solta_tick < 0:
				_solta_tick = maxi(tempo - 1, 0)
			eventos.append({"tipo": "projetil_forge", "golpe": golpe_atual, "move": m, "idx": idx, "tag": t, "t0": maxi(tempo - 1, 0)})


# Vida máxima para usar o golpe (FINAL): só sai com a vida (em %) igual ou abaixo de "vida_max".
func _vida_ok(g: Dictionary) -> bool:
	var vm: float = float(g.get("vida_max", 100.0))
	return vm >= 100.0 or vida / VIDA_MAX * 100.0 <= vm


# Trava de movimento: vale enquanto o move em andamento (_trv_nome) está dentro da regra dele (ticks, quadros X..Y ou recovery).
func _trava_vale() -> bool:
	if _trv_nome == "":
		return false
	var tv: Dictionary = _move_ok(_trv_nome).get("trava_mov", {})
	if tv.is_empty():
		return false
	if _trv_solto:
		return false
	var solta: Array = tv.get("solta", [])
	if not solta.is_empty() and _parar_ok(solta):
		_trv_solto = true   # uma condição/estado soltou a trava: não volta a travar neste movimento
		return false
	var modo: String = str(tv["modo"])
	if modo == "ticks":
		return _trv_t < int(tv["ticks"])
	if _anim_nome != _trv_nome:
		return false   # saiu da animação: as travas por quadro/recovery terminam
	if modo == "golpe":
		return true
	var mt: Dictionary = move_resolvido(_trv_nome)
	var fi: int = _indice_forge(mt, _trv_nome)
	if fi < 0:
		return false
	var f: Dictionary = (mt["frames"] as Array)[fi]
	if modo == "recovery":
		return str(f.get("fase", "")) == "recovery"
	var i: int = int(f.get("i", 0))
	var ate: int = int(tv["ate"])
	return i >= int(tv["de"]) and (ate < 0 or i <= ate)


# Um golpe/ação com estes nomes está travado agora? Quick e os golpes de "quebra" passam por cima da trava.
func _travado_nome(nomes: Array) -> bool:
	if not _trava_vale():
		return false
	for q in (_move_ok(_trv_nome)["trava_mov"] as Dictionary)["quebra"]:
		if nomes.has(str(q)):
			return false
	return true


func _travado_golpe(g: Dictionary, rapido: bool) -> bool:
	if rapido or not _trava_vale():
		return false
	for q in (_move_ok(_trv_nome)["trava_mov"] as Dictionary)["quebra"]:
		if _eh_golpe(g, str(q)):
			return false
	return true


# Chamado ao começar uma animação nova: abre a trava do move, ou encerra a anterior.
func _trv_iniciar(nm: String) -> void:
	if not _move_ok(nm).get("trava_mov", {}).is_empty():
		_trv_nome = nm
		_trv_t = 0
		_trv_solto = false
		return
	if _trv_nome == "":
		return
	var tv: Dictionary = _move_ok(_trv_nome).get("trava_mov", {})
	var ocioso: bool = estado == Estado.PARADO or estado == Estado.ANDANDO or estado == Estado.DEFENDENDO
	if tv.is_empty() or str(tv["modo"]) != "ticks" or not ocioso:
		_trv_nome = ""


# Custo de barra "só se acertar": cobrado quando o golpe (ou a magia dele) acerta de verdade.
func cobrar_custo_pendente(g: Dictionary) -> void:
	if _custo_pend.is_empty() or str(g.get("forge_move", "")) != str(_custo_pend["golpe"]):
		return
	if bool(_custo_pend.get("enche", false)):
		barra.encher(float(_custo_pend["valor"]))
	else:
		barra.gastar(minf(float(_custo_pend["valor"]), barra.valor))
	_custo_pend = {}


# Zoom da câmera pedido pelo golpe em andamento: {modo, u (0-1 no trecho), curva, intens, mantem} ou {}.
func zoom_tick() -> Dictionary:
	if estado != Estado.ATACANDO or golpe_atual.is_empty():
		return {}
	var z: Dictionary = golpe_atual.get("zoom", {})
	if z.is_empty():
		return {}
	var m: Dictionary = _move_ok(str(golpe_atual.get("forge_move", "")))
	if m.is_empty():
		return {}
	var cron: Array = m["cron"]
	var t0: int = -1
	var t1: int = -1
	for t in range(cron.size()):
		var i: int = int(cron[t])
		if i >= int(z["de"]) and i <= int(z["ate"]):
			if t0 < 0:
				t0 = t
			t1 = t
	var agora: int = tempo - 1
	if t0 < 0 or agora < t0:
		return {}
	return {"modo": int(z["modo"]), "u": clampf(float(agora - t0) / float(maxi(t1 - t0, 1)), 0.0, 1.0), "curva": z["curva"],
		"intens": float(z["intens"]), "mantem": bool(z["mantem"])}


func _condicoes_ok(g: Dictionary) -> bool:
	if not _vida_ok(g):
		return false
	for c in g.get("condicoes", []):
		match str(c["k"]):
			"no_ar":
				if not no_chao:
					return false
			"no_chao":
				if no_chao:
					return false
			"em_pe":
				if no_chao or agachado:
					return false
			"agachado":
				if not agachado:
					return false
			"depois_de", "depois_de_acertar":
				if not _depois_de_ok(c):
					return false
			"distancia":
				if not _distancia_ok(c):
					return false
	return true


# Condição "adversário a X de distância": distância horizontal entre os corpos dos dois personagens (borda a borda, 0 = encostados), em px do sprite da
# Forge (x escala física). "de" = mínimo; "ate" = máximo (-1 = sem limite). Sem adversário, não vale.
func _distancia_ok(c: Dictionary) -> bool:
	if oponente == null:
		return false
	# Arredonda para o inteiro que o debug mostra (dist:N): sem isso, 10,4 ficava fora de "0 a 10" e de "11 em diante" ao mesmo tempo.
	var d: float = roundf(distancia_corpos_px())
	if d < float(c.get("de", 0)):
		return false
	var mx: int = int(c.get("ate", -1))
	return mx < 0 or d <= float(mx)


# Vão horizontal entre as pushboxes (caixas de corpo) dos dois, em px do sprite da Forge (0 = encostados).
# As caixas ficam em px de mundo (já multiplicadas pela escala do sprite); aqui divide-se de volta pela escala.
func distancia_corpos_px() -> float:
	if oponente == null:
		return 0.0
	var ra: Rect2 = corpo_rect()
	var rb: Rect2 = oponente.corpo_rect()
	var gap: float = maxf(maxf(rb.position.x - (ra.position.x + ra.size.x), ra.position.x - (rb.position.x + rb.size.x)), 0.0)
	return gap / maxf(escala_sprite, 0.0001)


# Quanto o golpe exige da situação do personagem: serve de desempate entre golpes com o mesmo comando.
func _peso_condicoes(g: Dictionary) -> int:
	var p: int = 0
	for c in g.get("condicoes", []):
		match str(c["k"]):
			"no_ar", "em_pe", "agachado", "distancia":
				p += 2
			"no_chao":
				p += 1
	return mini(p, 7)


func _eh_golpe(g: Dictionary, nome: String) -> bool:
	return nome != "" and (str(g.get("forge_move", "")) == nome or str(g.get("nome", "")) == nome)


# "Depois de": vale enquanto o golpe anterior toca um frame entre "de" e "ate" (-1 = até o último),
# e por mais "apos_ticks" depois que ele termina. depois_de_acertar exige que o anterior tenha acertado.
func _depois_de_ok(c: Dictionary) -> bool:
	var alvo: String = str(c.get("golpe", ""))
	var acertar: bool = str(c["k"]) == "depois_de_acertar"
	if estado == Estado.ATACANDO and _eh_golpe(golpe_atual, alvo):
		if acertar and not golpe_acertou:
			return false
		var f: Dictionary = quadro_forge()
		var idx: int = int(f.get("i", 0)) if not f.is_empty() else 0
		var ate: int = int(c.get("ate", -1))
		return idx >= int(c.get("de", 0)) and (ate < 0 or idx <= ate)
	for h in _hist_golpes:
		if (str(h["nome"]) == alvo or str(h.get("move", "")) == alvo) and relogio - int(h["t"]) <= int(c.get("apos_ticks", 0)):
			if not acertar or bool(h["acertou"]):
				return true
	return false


func _digito_dir(dir: Vector2) -> int:
	var frente: float = 1.0 if direita else -1.0
	var x: int = 1 if dir.x * frente > 0.5 else (-1 if dir.x * frente < -0.5 else 0)
	var y: int = 1 if dir.y > 0.5 else (-1 if dir.y < -0.5 else 0)
	if y == 1:
		return 3 if x == 1 else (1 if x == -1 else 2)
	if y == -1:
		return 9 if x == 1 else (7 if x == -1 else 8)
	return 6 if x == 1 else (4 if x == -1 else 5)


func _casa_dir(d: int, alvo: int) -> bool:
	if d == alvo:
		return true
	match d:
		3:
			return alvo == 2 or alvo == 6
		1:
			return alvo == 2 or alvo == 4
		9:
			return alvo == 8 or alvo == 6
		7:
			return alvo == 8 or alvo == 4
	return false


# Reconhecimento de comando do arquivo: {seq, botao, janela, tol, charge}. Devolve o tamanho da sequência
# se o comando foi cumprido, ou -1. botao_alt troca o botão (Quick usa o mesmo comando com QP/QK).
# O botão pode vir até "tol" ticks antes ou depois do último passo. Com buffer_ticks (config), o comando
# cumprido enquanto o personagem não podia agir ainda vale por esse tempo, uma vez só.
func _casa_input(inp: Dictionary, botao_alt: String = "", chave: String = "") -> int:
	var botao: String = botao_alt if botao_alt != "" else str(inp.get("botao", ""))
	var tol: int = int(inp.get("tol", 6))
	var n: int = _hist.size()
	if n == 0:
		return -1
	if not (inp.get("charge", {}) as Dictionary).is_empty():
		return _casa_charge(inp["charge"], botao, tol, chave)
	var seq: Array = inp.get("seq", [])
	var janela: int = int(inp.get("janela", 24))
	var buf: int = _buffer()
	if seq.is_empty() and botao == "":
		return -1
	if seq.is_empty():
		for k in range(buf + 1):
			if n - 1 - k < 0 or k >= _disparo_ago:
				break
			if bool((_hist_bt[n - 1 - k] as Dictionary).get(botao, false)):
				return 0
		return -1
	var ultimo: int = int(seq[seq.size() - 1])
	var ts_min: int = maxi(0, n - 1 - tol - buf) if botao != "" else maxi(0, n - 1 - buf)
	for ts in range(n - 1, ts_min - 1, -1):
		if not _casa_dir(int(_hist[ts]), ultimo) or not _passos_anteriores(seq, ts, janela):
			continue
		if botao == "":
			if n - 1 - ts < _disparo_ago:
				return seq.size()
			continue
		for tb in range(maxi(0, ts - tol), mini(n - 1, ts + tol) + 1):
			if bool((_hist_bt[tb] as Dictionary).get(botao, false)):
				var idade: int = n - 1 - maxi(ts, tb)
				if idade <= buf and idade < _disparo_ago:
					return seq.size()
	return -1


# Golpe charge: segurou "segurar" por "tempo" ticks (com folga de "janela" ticks depois de soltar), está em
# "soltar" agora e, se tiver botão, apertou até "tol" ticks atrás. Devolve 2 (duas direções) ou -1.
func _casa_charge(ch: Dictionary, botao: String, tol: int, chave: String) -> int:
	var c: Dictionary = _cargas.get(chave, {})
	if c.is_empty() or int(c["t"]) < int(ch["tempo"]):
		return -1
	var n: int = _hist.size()
	if not _casa_dir(int(_hist[n - 1]), int(ch["soltar"])):
		return -1
	if botao != "":
		var achou: bool = false
		for tb in range(maxi(0, n - 1 - tol), n):
			if bool((_hist_bt[tb] as Dictionary).get(botao, false)):
				achou = true
		if not achou:
			return -1
	return 2


func _chave_golpe(g: Dictionary) -> String:
	return str(g.get("forge_move", "")) if str(g.get("forge_move", "")) != "" else str(g.get("nome", ""))


# Atualiza a carga de cada comando charge (golpes e pulos): conta enquanto segura a direção, guarda por
# "janela" ticks depois de soltar e zera quando a folga acaba.
func _atualizar_cargas(dig: int) -> void:
	if not _modo_arquivo:
		return
	for g in golpes:
		var inp: Dictionary = g["input"]
		if not (inp.get("charge", {}) as Dictionary).is_empty():
			_carga_passo(_chave_golpe(g), inp["charge"], int(inp["janela"]), dig)
	var pulos: Dictionary = forge.get("pulos", {})
	for nome in pulos.keys():
		var pin: Dictionary = (pulos[nome] as Dictionary).get("input", {})
		if not (pin.get("charge", {}) as Dictionary).is_empty():
			_carga_passo("pulo_" + str(nome), pin["charge"], int(pin["janela"]), dig)


func _carga_passo(chave: String, ch: Dictionary, folga: int, dig: int) -> void:
	var c: Dictionary = _cargas.get(chave, {"t": 0, "folga": 0})
	if _casa_dir(dig, int(ch["segurar"])):
		c["t"] = int(c["t"]) + 1
		c["folga"] = folga
	elif int(c["folga"]) > 0:
		c["folga"] = int(c["folga"]) - 1
	else:
		c["t"] = 0
	_cargas[chave] = c


func _cfg(nome: String) -> Dictionary:
	return (forge.get("config", {}) as Dictionary).get(nome, {})


# Ticks que um comando cumprido enquanto o personagem não podia agir fica guardado (config.buffer_ticks).
# Tempos de queda do config (padrões da Forge); sem config usa as constantes da engine.
# Fases por sprite das animações de queda (marcadas na Forge): "caindo", "caido" ou "acertavel".
# Soma dos ticks dos sprites marcados com `fase` na animação `nome`; -1 se nenhum sprite tem essa marca.
func _ticks_fase(nome: String, fase: String) -> int:
	if forge.is_empty():
		return -1
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome, {})
	var total: int = 0
	var achou: bool = false
	for fr in m.get("frames", []):
		if (bool(fr.get("acertavel", false)) if fase == "acertavel" else str(fr.get("fase", "")) == fase):
			total += int(fr.get("ticks", 1))
			achou = true
	return total if achou else -1


# Legado: tempo numérico de arquivos antigos ("caido", "acertavel" ou "levantando"); -1 = não há.
func _tempo_anim(nome: String, chave: String) -> int:
	if forge.is_empty():
		return -1
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome, {})
	var t: Dictionary = m.get("tempos", {})
	return int(t[chave]) if t.has(chave) else -1


# Fase do sprite que está na tela agora ("" se a animação não tem fases marcadas).
func _fase_atual() -> String:
	if forge.is_empty():
		return ""
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome_move(), {})
	if m.is_empty():
		return ""
	var i: int = _indice_forge(m)
	var frames: Array = m.get("frames", [])
	if i < 0 or i >= frames.size():
		return ""
	return str(frames[i].get("fase", ""))


# Imunidade (marca por sprite feita na Forge): neste sprite não leva golpe, projétil nem agarrão. Vale em qualquer estado ou golpe.
func imune_agora() -> bool:
	if forge.is_empty():
		return false
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome_move(), {})
	if m.is_empty():
		return false
	var i: int = _indice_forge(m)
	var frames: Array = m.get("frames", [])
	return i >= 0 and i < frames.size() and bool(frames[i].get("imune", false))


# Tremida da câmera pedida pela animação em andamento (bloco Tremida da Forge): começa ao chegar no sprite escolhido e dura `ticks`.
# Devolve a força (px do mundo) enquanto está tremendo; 0 fora disso. A Luta chama uma vez por tick.
var _trem_mv: String = ""
var _trem_feito: bool = false
var _trem_t: int = 0
var _trem_forca: float = 0.0


func tremida_tick() -> float:
	if not forge.is_empty():
		var nome: String = nome_move()
		var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome, {})
		var tr: Dictionary = m.get("tremida", {}) if not m.is_empty() else {}
		if nome != _trem_mv:
			_trem_mv = nome
			_trem_feito = false
		if not tr.is_empty():
			var i: int = _indice_forge(m)
			var frames: Array = m.get("frames", [])
			if i >= 0 and i < frames.size():
				var fi: int = int(frames[i].get("fi", i))
				if fi < int(tr["de"]):
					_trem_feito = false
				elif not _trem_feito:
					_trem_feito = true
					_trem_t = int(tr["ticks"])
					_trem_forca = float(tr["forca"])
	if _trem_t > 0:
		_trem_t -= 1
		return _trem_forca
	return 0.0


# Acertável é uma marca à parte da fase: o sprite que está na tela agora é acertável?
func _acertavel_agora() -> bool:
	if forge.is_empty():
		return false
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome_move(), {})
	if m.is_empty():
		return false
	var i: int = _indice_forge(m)
	var frames: Array = m.get("frames", [])
	if i < 0 or i >= frames.size() or not bool(frames[i].get("acertavel", false)):
		return false
	var lim: int = int(frames[i].get("acertavel_ticks", 0))   # 0 = o sprite todo; N = só os N primeiros ticks dele
	if lim <= 0:
		return true
	var cron: Array = m["cron"]
	var k: int = mini(_ult_t, cron.size() - 1)
	var ini: int = k
	while ini > 0 and int(cron[ini - 1]) == int(cron[k]):
		ini -= 1
	return _ult_t - ini < lim


func _t_caido(blowoff: bool) -> int:
	var ov: int = _ticks_fase(nome_move(), "caido")   # soma dos sprites marcados como Caído na Forge
	if ov < 0:
		ov = _tempo_anim(nome_move(), "caido")   # legado
	if ov >= 0:
		return maxi(ov, CAIDO_BLOWOFF if blowoff else 1)
	var q: Dictionary = _cfg("queda")
	if q.is_empty():
		return CAIDO_BLOWOFF if blowoff else CAIDO_FRAMES
	return maxi(int(q["caido"]), CAIDO_BLOWOFF if blowoff else 1)


# Ticks que fica preso na parede depois do efeito Wall (config.queda.parede, padrão 150).
func _t_parede() -> int:
	var q: Dictionary = _cfg("queda")
	return 150 if q.is_empty() else int(q.get("parede", 150))


func _t_levantando() -> int:
	var ov: int = _tempo_anim("levantando_costas" if _levanta_costas else "levantando_frente", "levantando")   # legado
	if ov >= 1:
		return ov
	var q: Dictionary = _cfg("queda")
	return LEVANTAR_FRAMES if q.is_empty() else int(q["levantando"])


func _buffer() -> int:
	return int((forge.get("config", {}) as Dictionary).get("buffer", 0))


# Toque duplo na direção alvo: apertou, soltou e apertou de novo em até "janela" ticks (contados desde que
# soltou). Devolve true no tick do segundo toque. Usado por correr (frente, segurando) e backdash (trás).
func _toque_duplo(alvo: int, janela: int) -> bool:
	var n: int = _hist.size()
	if n < 3 or not _casa_dir(int(_hist[n - 1]), alvo) or _casa_dir(int(_hist[n - 2]), alvo):
		return false
	var i: int = n - 2
	var soltos: int = 0
	while i >= 0 and not _casa_dir(int(_hist[i]), alvo):
		soltos += 1
		i -= 1
	return i >= 0 and soltos <= janela


# Passos antes do último, em ordem, dentro da janela. Passo repetido ([4,4]) exige soltar entre os toques.
func _passos_anteriores(seq: Array, ts: int, janela: int) -> bool:
	var q: int = ts
	for k in range(seq.size() - 2, -1, -1):
		var alvo: int = int(seq[k])
		var p: int = q - 1
		var achou: bool = false
		while p >= 0 and ts - p <= janela:
			if _casa_dir(int(_hist[p]), alvo):
				achou = true
				break
			p -= 1
		if not achou:
			return false
		if alvo == int(seq[k + 1]):
			var solto: bool = false
			for x in range(p + 1, q):
				if not _casa_dir(int(_hist[x]), alvo):
					solto = true
			if not solto:
				return false
		q = p
	return true


# Chance única: devolve a tentativa quando a situação do golpe acaba. Com condição de postura (no ar, de pé,
# agachado, no solo) vale enquanto ela valer; sem ela, renova ao trocar entre chão e ar.
func _renovar_tentativas() -> void:
	if _tentou.is_empty():
		return
	for g in golpes:
		var k: String = _chave_golpe(g)
		if not _tentou.has(k):
			continue
		var tem_estado: bool = false
		var ok: bool = true
		for c in g.get("condicoes", []):
			match str(c["k"]):
				"no_ar":
					tem_estado = true
					ok = ok and no_chao
				"no_chao":
					tem_estado = true
					ok = ok and not no_chao
				"em_pe":
					tem_estado = true
					ok = ok and not no_chao and not agachado
				"agachado":
					tem_estado = true
					ok = ok and agachado
		if (tem_estado and not ok) or (not tem_estado and bool(_tentou[k]) != no_chao):
			_tentou.erase(k)


func _tem_condicao_depois(g: Dictionary) -> bool:
	for c in g.get("condicoes", []):
		if str(c["k"]) == "depois_de" or str(c["k"]) == "depois_de_acertar":
			return true
	return false


# Escolhe o golpe cujo comando do arquivo foi cumprido. Vence a sequência mais longa; com a mesma
# quantidade, o que tem direção ganha do que só tem botão. Devolve {g, quick} ou {}.
func _escolher_golpe_arquivo(apertados: Dictionary, encadeando: bool = false) -> Dictionary:
	var melhor: Dictionary = {}
	var melhor_peso: int = -1
	for x in golpes:
		var d: Dictionary = x
		var inp: Dictionary = d["input"]
		if inp.is_empty() or (encadeando and not _tem_condicao_depois(d)):
			continue
		if not _condicoes_ok(d) or Barra.custo_do_golpe(d) > barra.valor or (bool(d["so_ar"]) and not no_chao):
			continue
		if encadeando and _eh_golpe(golpe_atual, str(d.get("forge_move", ""))):
			continue
		var chave: String = _chave_golpe(d)
		if bool(d.get("uma_tentativa", false)) and _tentou.has(chave):
			continue   # chance única: já tentou nesta situação
		var n: int = _casa_input(inp, "", chave)
		var rapido: bool = false
		var q: Dictionary = d["quick"]
		if n < 0 and not q.is_empty() and not flatline and bool(apertados.get(str(q["botao"]), false)):
			n = _casa_input(inp, str(q["botao"]), chave)
			rapido = n >= 0
		if n < 0:
			continue
		if _travado_golpe(d, rapido):
			continue   # trava de movimento: só Quick e os golpes de "quebra" interrompem
		# Mesmo comando: vence o golpe que exige mais da situação (agachado/de pé/no ar) em vez do primeiro da lista.
		var peso: int = (n * 2 + (1 if n > 0 else 0)) * 8 + _peso_condicoes(d)
		if peso > melhor_peso:
			melhor_peso = peso
			melhor = {"g": d, "quick": rapido}
	return melhor


# Executa o golpe do arquivo. Por Quick: corta a fase marcada (startup ou recovery) e enche o Pulse.
func _executar_arquivo(sel: Dictionary, encadeado: bool = false) -> void:
	var g: Dictionary = sel["g"]
	_cargas.erase(_chave_golpe(g))   # disparou: consome a carga
	_disparo_ago = 0
	_executar(g, encadeado)
	if not bool(sel["quick"]):
		return
	var q: Dictionary = g["quick"]
	if str(q["corta"]) == "startup":
		var inicio: int = int(g["startup"])
		for t in range(1, inicio + 1):
			tempo = t
			_blocos_do_quadro()
		tempo = inicio
		_sons_do_quadro()
	else:
		total_ataque = maxi(int(g["startup"]) + int(g["active"]), 1)
	pulse_ocioso = 0
	pulse = minf(100.0, pulse + float(q["pulse"]))
	if pulse >= 100.0:
		flatline = true
	eventos.append({"tipo": "quick", "golpe": {}})


# Velocidades (px/s na tela): vêm da config do .ember (px do sprite x escala) ou do Combate.gd.
func _vel_andar(frente_: bool) -> float:
	var a: Dictionary = _cfg("andar")
	if a.is_empty():
		return VEL_ANDAR if frente_ else VEL_ANDAR * Combate.VEL_ANDAR_COSTAS
	return float(a["frente" if frente_ else "tras"]) * escala_fisica


func _vel_correr() -> float:
	var c: Dictionary = _cfg("corrida")
	return Combate.VEL_CORRER if c.is_empty() else float(c["vel"]) * escala_fisica


# Direção do analógico que ativa um movimento contínuo (andando_frente, andando_costas, agachado).
# Vem do input do arquivo (um passo só); sem input, usa a padrão.
func _dir_mov(nome: String, padrao: int) -> int:
	var mv: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome, {})
	var seq: Array = (mv.get("input", {}) as Dictionary).get("seq", [])
	return int(seq[0]) if seq.size() == 1 else padrao


# O comando de um movimento (backdash, correndo) foi cumprido agora? Usa o input do arquivo ou o padrão.
func _entrada_mov(nome: String, seq_padrao: Array) -> bool:
	var mv: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome, {})
	var inp: Dictionary = mv.get("input", {})
	if inp.is_empty():
		inp = {"seq": seq_padrao, "botao": "", "janela": 20, "tol": 6}
	return _casa_input(inp) >= 0


# "Próximo sprite se...": o frame espera um evento (colisão, acertou, botão) e depois espera_ms.
func _prox_reset() -> void:
	_prox_visto = false
	_prox_espera = 0
	_prox_total = 0


func _prox_pronto(f: Dictionary) -> bool:
	var p: Dictionary = f.get("proximo", {})
	if p.is_empty():
		return true
	_prox_total += 1
	if _prox_total > Combate.PROXIMO_TIMEOUT:
		return true
	if not _prox_visto and _prox_ok(p):
		_prox_visto = true
	if not _prox_visto:
		return false
	_prox_espera += 1
	return _prox_espera > int(p["espera"])


# Parede = borda visível da câmera (limitada ao cenário).
func na_parede() -> bool:
	if _wall and estado == Estado.CAIDO:
		return _wall_fase >= 1   # no voo do wall, "colidiu com a parede" só vale quando bateu nela de verdade
	return pos.x <= maxf(parede_esq, LIMITE_ESQ) + 1.0 or pos.x >= minf(parede_dir, LIMITE_DIR) - 1.0


func _prox_ok(p: Dictionary) -> bool:
	var sub: String = str(p["sub"])
	match str(p["se"]):
		"colisao":
			if sub == "parede":
				return na_parede()
			if sub == "chao":
				return not no_chao
			if sub == "oponente":
				return oponente != null and absf(pos.x - oponente.pos.x) < (largura_corpo() + oponente.largura_corpo()) * 0.5
		"acertou":
			return golpe_acertou
		"botao":
			return bool(_bt_antes.get(sub, false))
	return false


# Pulos do arquivo, pelo analógico (o "input" dos pulos no arquivo não é mais usado):
#  - subir para 7, 8 ou 9 (trás, neutro, frente): pulo normal se soltar, pulo alto se manter;
#  - se o analógico foi para baixo (1, 2 ou 3) pouco antes de subir: pulo de sombra
#    (baixo se soltar, alto se manter).
# Aqui só se decide se há pulo e se é de sombra; alto x baixo é decidido no fim da agachada
# (ver _processar_decolagem). Devolve o nome provisório ("" = nenhum pulo).
func _escolher_pulo(cima: bool) -> String:
	var pulos: Dictionary = forge.get("pulos", {})
	if not cima or pulos.is_empty():
		return ""
	if frames_desde_baixo <= JANELA_SOMBRA_ARQUIVO:
		return "sombra_baixo" if pulos.has("sombra_baixo") else ("sombra_alto" if pulos.has("sombra_alto") else "normal")
	return "normal" if pulos.has("normal") else "alto"


# Nome final do pulo ao sair do chão: segurou cima = alto, soltou = baixo/normal. Se o arquivo não
# tiver esse pulo, cai no mais parecido.
func _pulo_final(provisorio: String, alto: bool) -> String:
	var pulos: Dictionary = forge.get("pulos", {})
	var sombra: bool = provisorio.begins_with("sombra")
	var ordem: Array = ["sombra_alto", "sombra_baixo", "alto", "normal"] if (sombra and alto) else \
		(["sombra_baixo", "sombra_alto", "normal", "alto"] if sombra else (["alto", "normal"] if alto else ["normal", "alto"]))
	for n in ordem:
		if pulos.has(n):
			return str(n)
	return provisorio


func _limpar_reacoes() -> void:
	_trv_nome = ""
	_custo_pend = {}
	_stun = false
	_imposing = false
	_wall = false
	_wall_fase = 0
	_roll_back = false
	_ricochete = false
	_ricochete_volta = false
	_queda_tras = false
	arremessado = false


# Há quantos ticks a animação atual toca (reinicia quando troca de animação), cursor dos moves com
# "parar_se" e sons do início do frame.
func _atualizar_anim() -> void:
	if forge.is_empty():
		return
	_trv_t += 1
	if _manter != "":
		# Segurança: um recovery nunca prende o personagem por mais de 4 s.
		_manter_t += 1
		if _manter_t > 240:
			_cur_fim = true
	else:
		_manter_t = 0
	if _manter != "":
		# Acabou o recovery, ou voltou a fazer o mesmo movimento (ex.: correr de novo): recomeça a animação do zero.
		var salvo: String = _manter
		_manter = ""
		var natural: String = nome_move()
		if _cur_fim or natural == salvo:
			_anim_nome = ""
		else:
			_manter = salvo
	var nm: String = nome_move()
	if nm != _anim_nome:
		var ant: Dictionary = {} if _anim_nome == "" else move_resolvido(_anim_nome)
		var livre: bool = estado == Estado.PARADO or estado == Estado.ANDANDO or estado == Estado.DEFENDENDO
		if _manter == "" and livre and not _cur_fim and bool(ant.get("dinamico", false)) and bool(ant.get("fases", false)):
			# Saiu de um movimento com fases (ex.: soltou o analógico): toca o recovery antes de seguir.
			_manter = _anim_nome
			_cur_forcar = true
			nm = _anim_nome
		else:
			_manter = ""
			_anim_nome = nm
			_trv_iniciar(nm)
			_anim_t = 0
			_anim_off = 0
			_cur_i = 0
			_cur_t = 0
			_cur_est = {"pass": {}, "dir": {}}
			_cur_fim = false
			_cur_forcar = false
	else:
		_anim_t += 1
		_cur_passo()
	_sons_forge()


# Um tick do cursor: ao acabar os ticks do frame, escolhe o próximo (trechos, vai_e_volta, parar_se).
func _cur_passo() -> void:
	var m: Dictionary = move_resolvido(_anim_nome)
	if m.is_empty() or not bool(m.get("dinamico", false)) or _cur_fim or estado == Estado.ATACANDO:
		return
	var frames: Array = m["frames"]
	_cur_i = clampi(_cur_i, 0, frames.size() - 1)
	_cur_t += 1
	if _cur_t < int(frames[_cur_i]["ticks"]):
		return
	if not _prox_pronto(frames[_cur_i]):
		_cur_t = int(frames[_cur_i]["ticks"]) - 1   # segura neste frame até o evento acontecer
		return
	_prox_reset()
	var trechos: Array = m["trechos"]
	var k: int = Formato.trecho_de(trechos, _cur_i)
	var parar: bool = k >= 0 and _parar_ok(trechos[k]["parar"])
	var prox: int = Formato.proximo_frame(_cur_i, frames.size(), trechos, _cur_est, parar, _cur_forcar)
	_cur_t = 0
	if prox < 0 and bool(m.get("loop_tudo", false)) and not _cur_forcar:
		_cur_est = {"pass": {}, "dir": {}}   # "Repete tudo": volta ao primeiro quadro, com as repetições de novo
		_cur_i = 0
	elif prox < 0:
		_cur_fim = true
	else:
		_cur_i = prox


# Condições "parar_se" do trecho (analógico relativo ao lado do personagem, botões, colisão, acerto).
func _parar_ok(lista: Array) -> bool:
	var dig: int = int(_hist[_hist.size() - 1]) if not _hist.is_empty() else 5
	for c in lista:
		var v: String = str(c["valor"])
		match str(c["k"]):
			"analogico_igual":
				if dig == v.to_int():
					return true
			"analogico_diferente":
				if dig != v.to_int():
					return true
			"botao_apertado":
				if bool(_bt_antes.get(v, false)):
					return true
			"botao_solto":
				if not bool(_bt_antes.get(v, false)):
					return true
			"estado":
				if v == "pousou" and not no_chao:
					return true
				if v == "no_ar" and no_chao:
					return true
				if v == "agachado" and agachado:
					return true
				if v == "parado" and not no_chao and dig == 5:
					return true
			"colisao":
				if v == "parede" and na_parede():
					return true
				if v == "chao" and not no_chao:
					return true
				if v == "oponente" and oponente != null and absf(pos.x - oponente.pos.x) < (largura_corpo() + oponente.largura_corpo()) * 0.5:
					return true
			"acertou":
				if golpe_acertou:
					return true
			"antes_de_pousar":
				# Solta N ticks ANTES de tocar o chão (ou já no chão): a animação de ataque não termina "dura" no chão.
				if not no_chao or _ticks_para_pousar() <= v.to_int():
					return true
	return false


# Quantos ticks faltam para o personagem tocar o chão (0 = já está no chão). Usa a mesma física de _aplicar_fisica.
func _ticks_para_pousar() -> int:
	if not no_chao:
		return 0
	if not _pulo_curva.is_empty() and _pulo_ticks > 0:
		return maxi(_pulo_ticks - ar_tempo, 0)
	var y: float = pos.y
	var vy: float = vel.y
	for n in range(1, 400):
		vy += _grav * DT
		y += vy * DT
		if y >= CHAO_Y:
			return n
	return 400


# Há um movimento com fases em andamento que não aceita ser quebrado por este golpe (nao_quebra)?
func _espera_recovery(g: Dictionary) -> bool:
	if _anim_nome == "" or _cur_fim:
		return false
	if _manter != "":
		return true   # recovery em andamento: nenhum golpe entra antes de acabar (ele fica na fila)
	var m: Dictionary = move_resolvido(_anim_nome)
	if not bool(m.get("fases", false)) or not bool(m.get("dinamico", false)):
		return false
	for nome in m.get("nao_quebra", []):
		if _eh_golpe(g, str(nome)):
			return true
	return false


func _sons_forge() -> void:
	var f: Dictionary = quadro_forge()
	if f.is_empty():
		return
	var idx: int = int(f["i"])
	if _anim_nome == _som_nome and idx == _som_idx:
		return
	_som_nome = _anim_nome
	_som_idx = idx
	_emitir_sons(f, "inicio")


# Condição "se" (ver EmberForge.SE_OK) avaliada AGORA. "" = sempre.
func _se_ok(se: String) -> bool:
	match se:
		"acertou":
			return golpe_acertou
		"errou":
			return not golpe_acertou
		"no_ar":
			return no_chao
		"no_chao":
			return not no_chao
		"em_pe":
			return not no_chao and not agachado
		"agachado":
			return agachado
		"adv_no_ar":
			return oponente != null and oponente.no_chao
		"adv_agachado":
			return oponente != null and oponente.agachado
	return true


func _emitir_sons(f: Dictionary, quando: String) -> void:
	for s in f.get("sons", []):
		if str(s["quando"]) == quando and _se_ok(str(s.get("se", ""))):
			eventos.append({"tipo": "som_forge", "golpe": {}, "arquivo": str(s["arquivo"]), "vol": float(s["vol"]), "canal": str(s["canal"]),
				"corta": str(s.get("corta", "nao")), "corta_arq": str(s.get("corta_arq", "")),
				"ini": int(s.get("ini", 0)), "fim": int(s.get("fim", 0)), "fi": int(s.get("fi", 0)), "fo": int(s.get("fo", 0))})


# Sons "acertar" e "bloqueado" do frame atual do golpe (a Luta chama quando o golpe conecta).
func emitir_sons_golpe(quando: String) -> void:
	if tem_forge():
		_emitir_sons(quadro_forge(), quando)


# Comando de golpe especial, por exemplo "236P" (meia-lua para a frente + soco).
func _comando_ok(cmd: String) -> bool:
	var seq: String = cmd.left(cmd.length() - 1)
	var idx: int = seq.length() - 1
	var i: int = _hist.size() - 1
	var ultimo: int = -1
	var olhou: int = 0
	while i >= 0 and idx >= 0 and olhou < 26:
		if _casa_dir(int(_hist[i]), int(seq[idx])):
			if ultimo < 0:
				ultimo = _hist.size() - 1 - i
			idx -= 1
		i -= 1
		olhou += 1
	return idx < 0 and ultimo <= 10


func definir_escala(e: float) -> void:
	escala = clampf(e, ESCALA_MIN, ESCALA_MAX)


func largura_corpo() -> float:
	return corpo_rect().size.x if tem_forge() else CORPO_LARGURA * escala


func altura_corpo() -> float:
	return CORPO_ALTURA * escala


func resetar(x: float, olhando_direita: bool) -> void:
	pos = Vector2(x, CHAO_Y)
	_corpo_ok = false
	_levanta_costas = false
	_trv_nome = ""
	_custo_pend = {}
	vel = Vector2.ZERO
	no_chao = false
	direita = olhando_direita
	vida = VIDA_MAX
	barra.valor = 0.0
	combo = 0
	janela_combo = 0
	dano_combo = 0.0
	estado = Estado.PARADO
	tempo = 0
	duracao = 0
	total_ataque = 0
	golpe_atual = {}
	golpe_acertou = false
	bloqueando = false
	bloqueado = false
	caido_recuperavel = true
	arremessado = false
	carga_tras_t = 0.0
	carga_baixo_t = 0.0
	frames_desde_baixo = 999
	pulo_sombra = false
	pulo_direcao_x = 0.0
	guarda = GUARDA_MAX
	frames_sem_guarda = 0
	parry_janela = 0
	parry_trava = 0
	parry_aviso = 0
	guarda_aviso = 0
	esquiva_dir = 1.0
	_esq_backdash = false
	esquiva_trava = 0
	reacao = "alto"
	relogio = 0
	_tras_antes = false
	_mov_frames = 0
	_desl_vx = 0.0
	_recuo_t = 0
	_recuo_vx = 0.0
	_cadeia = 0
	_ultimo_idx_som = -2
	pulse = 0.0
	pulse_ocioso = 0
	flatline = false
	_grav = GRAVIDADE
	_pulo_atual = ""
	_pulo_espera = 0
	_tentou = {}
	_ar_anim = {}
	_pulo_ticks = 0
	_pulo_curva = []
	_pulo_pins = []
	_pouso_t = 0
	_dy_acum = 0.0
	_hist.clear()   # os dois históricos andam juntos: limpar só um deixava direções antigas casando golpes novos
	_hist_bt.clear()
	_bt_antes = {}
	_anim_nome = ""
	_anim_t = 0
	_anim_off = 0
	_ret_nome = ""
	_som_nome = ""
	_som_idx = -1
	_manter = ""
	_pendente = {}
	_correndo = false
	_res_cache = {}
	_cargas = {}
	_disparo_ago = 999
	dano_sem_revide = 0.0
	_prox_reset()
	_limpar_reacoes()

# ---------- Entrada e estados ----------

func atualizar(dir: Vector2, apertados: Dictionary) -> void:
	_atualizar_corpo()
	relogio += 1
	pulse_ocioso += 1
	if pulse > 0.0 and pulse_ocioso > PULSE_ESPERA:
		pulse = maxf(0.0, pulse - PULSE_DECAI_FRAME)
		if flatline and pulse <= 0.0:
			flatline = false
	if parry_aviso > 0:
		parry_aviso -= 1
	if guarda_aviso > 0:
		guarda_aviso -= 1
	if defesa_aviso > 0:
		defesa_aviso -= 1
	if esquiva_trava > 0:
		esquiva_trava -= 1
	if estado != Estado.GUARDA_QUEBRADA and estado != Estado.KO:
		frames_sem_guarda = mini(frames_sem_guarda + 1, 9999)
		if frames_sem_guarda > GUARDA_REGEN_ESPERA and guarda < GUARDA_MAX:
			guarda = minf(GUARDA_MAX, guarda + GUARDA_REGEN_POR_FRAME)
	if estado == Estado.KO:
		_aplicar_fisica()
		_atualizar_anim()
		return
	# Vira para o oponente só no chão, em estado livre. No ar a direção fica travada.
	if oponente != null and not no_chao and estado in [Estado.PARADO, Estado.ANDANDO, Estado.DEFENDENDO]:
		direita = oponente.pos.x >= pos.x
	var frente: float = 1.0 if direita else -1.0
	var atras: bool = dir.x * frente < -0.5
	var cima: bool = dir.y < -0.5
	var baixo: bool = dir.y > 0.5
	_hist.append(_digito_dir(dir))
	if _hist.size() > 40:
		_hist.pop_front()
	var borda := {}
	for k in apertados.keys():
		if bool(apertados[k]) and not bool(_bt_antes.get(k, false)):
			borda[k] = true
	_bt_antes = apertados.duplicate()
	_hist_bt.append(borda)
	if _hist_bt.size() > 40:
		_hist_bt.pop_front()
	var dig: int = int(_hist[_hist.size() - 1])
	_disparo_ago = mini(_disparo_ago + 1, 999)
	_atualizar_cargas(dig)
	_renovar_tentativas()
	if estado in [Estado.PARADO, Estado.ANDANDO, Estado.DEFENDENDO]:
		# Com .ember v2 a direção que agacha vem do input de "agachado" (padrão: 2).
		var agacha: bool = _casa_dir(dig, _dir_mov("agachado", 2)) if _modo_arquivo else baixo
		agachado = agacha and not no_chao
	elif estado != Estado.ATACANDO and estado != Estado.GOLPEADO:
		agachado = false
	carga_tras_t = carga_tras_t + DT if atras else 0.0
	carga_baixo_t = carga_baixo_t + DT if baixo else 0.0
	frames_desde_baixo = 0 if baixo else mini(frames_desde_baixo + 1, 999)
	_atualizar_parry(atras and not _tras_antes, atras)
	bloqueando = atras and estado in [Estado.PARADO, Estado.ANDANDO, Estado.PULANDO, Estado.DEFENDENDO, Estado.GOLPEADO]
	match estado:
		Estado.PARADO, Estado.ANDANDO, Estado.PULANDO, Estado.DEFENDENDO:
			_estado_livre(dir, apertados, atras, cima)
		Estado.DECOLANDO:
			_processar_decolagem(dir)
		Estado.ATACANDO:
			_processar_ataque(apertados)
		Estado.GOLPEADO:
			if bloqueado and apertados.get("BO", false) and barra.valor >= CUSTO_GUARD_CANCEL and oponente != null:
				_guard_cancel()
			else:
				_processar_golpeado()
		Estado.CAIDO:
			_processar_caido(apertados)
		Estado.LEVANTANDO, Estado.ESQUIVANDO, Estado.PARRY, Estado.GUARDA_QUEBRADA:
			_processar_temporizado()
	parado_t = parado_t + 1 if (estado == Estado.PARADO and not agachado) else 0
	_deslocar_animacao()
	_aplicar_fisica()
	_atualizar_anim()


func _estado_livre(dir: Vector2, apertados: Dictionary, atras: bool, cima: bool) -> void:
	var pulos_arquivo: bool = not (forge.get("pulos", {}) as Dictionary).is_empty()
	if _pulo_espera > 0:
		_pulo_espera -= 1
	if _pouso_t > 0 and not no_chao:
		# Recovery da aterrissagem: nenhuma ação (golpe, pulo, esquiva, andar) até os quadros acabarem.
		_pouso_t -= 1
		vel.x = 0.0
		agachado = false
		estado = Estado.PARADO
		return
	# Recovery de um movimento com fases (soltou o analógico no meio dele): só a fila de golpe vale.
	var rec: bool = _manter != "" and not _cur_fim
	# Só a corrida: o recovery/startup de andar ou correr não segura o toque duplo; senão o 2º toque cai dentro dele e não faz nada.
	var rec_andar: bool = rec and (_manter == "andando_frente" or _manter == "andando_costas" or _manter == "correndo")
	var trv: bool = _trava_vale()   # trava de movimento: sem andar, correr, pular nem esquivar (golpes de quebra passam)
	if _modo_arquivo:
		# Formato 2: o comando de cada golpe e de cada pulo vem do arquivo.
		if not _pendente.is_empty():
			# Golpe que esperava o recovery do movimento (nao_quebra): sai quando o recovery acaba.
			_pendente_t += 1
			_cur_forcar = true
			if _cur_fim or _pendente_t > 90 or not _espera_recovery(_pendente["g"]):
				var ped: Dictionary = _pendente
				_pendente = {}
				_executar_arquivo(ped)
				return
		var sel: Dictionary = _escolher_golpe_arquivo(apertados)
		if not sel.is_empty():
			if _pendente.is_empty() and _espera_recovery(sel["g"]):
				_pendente = sel
				_pendente_t = 0
				_cur_forcar = true
			else:
				_executar_arquivo(sel)
				return
		if pulos_arquivo and not no_chao and not rec and _pulo_espera <= 0:
			var pulo: String = _escolher_pulo(cima)
			if pulo != "" and not _travado_nome(["pulando", "pulando_frente", "pulando_tras", "pulando_alto", "pulando_alto_frente", "pulando_alto_tras", "pulando_sombra_baixo", "pulando_sombra_baixo_frente", "pulando_sombra_baixo_tras", "pulando_sombra_alto", "pulando_sombra_alto_frente", "pulando_sombra_alto_tras"]):
				_iniciar_decolagem(dir, pulo)
				return
		if not no_chao and (not rec or rec_andar) and esquiva_trava == 0 and not _travado_nome(["backdash"]):
			var bd: Dictionary = _cfg("backdash")
			# Backdash: 4, solta, 4 dentro da janela (config). Sem config, usa o input [4,4] do move.
			if (_toque_duplo(4, int(bd["janela"])) if not bd.is_empty() else _entrada_mov("backdash", [4, 4])):
				if rec_andar:
					_manter = ""
					_anim_nome = ""
				_iniciar_esquiva(Vector2(-1.0 if direita else 1.0, 0.0), true)
				return
		if not no_chao and not _correndo and (not rec or rec_andar) and not trv:
			var cr: Dictionary = _cfg("corrida")
			# Correr: 6, solta, 6 dentro da janela e mantido. Sem config, usa o input [6,6] do move.
			if (_toque_duplo(6, int(cr["janela"])) if not cr.is_empty() else (not _move_ok("correndo").is_empty() and _entrada_mov("correndo", [6, 6]))):
				_correndo = true
				if rec_andar:
					# Começou a correr: o recovery de andar acaba aqui.
					_manter = ""
					_anim_nome = ""
					rec = false
	if apertados.get("ESQ", false) and not no_chao and not rec and esquiva_trava == 0 and not _travado_nome(["roll", "roll_back"]):
		_iniciar_esquiva(dir)
		return
	if not _modo_arquivo:
		var rev: String = _quick_pedido(apertados)
		if rev != "" and _tentar_quick(rev):
			return
	var g: Dictionary = {} if rec else _escolher_golpe(apertados)
	if not g.is_empty():
		_executar(g)
		return
	if no_chao:
		# No ar: a direção foi escolhida na decolagem. Sem controle aéreo.
		estado = Estado.PULANDO
		return
	if rec or trv:
		# Preso: só o deslocamento X/Y do bloco Deslocamento mexe no personagem.
		vel.x = 0.0
		if estado == Estado.ANDANDO or estado == Estado.DEFENDENDO:
			estado = Estado.PARADO
		return
	if agachado and not cima:
		estado = Estado.DEFENDENDO if atras else Estado.PARADO
		vel.x = 0.0
		return
	if cima and _pulo_espera <= 0 and (not pulos_arquivo or not _modo_arquivo):
		# Sem comandos de golpe no arquivo, os pulos do arquivo também valem (mesma regra do analógico).
		_iniciar_decolagem(dir, _escolher_pulo(cima) if pulos_arquivo else "")
		return
	var dig: int = int(_hist[_hist.size() - 1])
	var costas: bool = atras
	var frente_mov: bool = absf(dir.x) > 0.3 and not atras
	if _modo_arquivo:
		# Com .ember v2 as direções de andar vêm do input de andando_costas / andando_frente (6 e 4).
		costas = _casa_dir(dig, _dir_mov("andando_costas", 4))
		frente_mov = _casa_dir(dig, _dir_mov("andando_frente", 6))
	if not frente_mov:
		_correndo = false
	if costas:
		estado = Estado.DEFENDENDO
		vel.x = dir.x * _vel_andar(false) * _mult_vel()
	elif frente_mov:
		estado = Estado.ANDANDO
		vel.x = dir.x * (_vel_correr() if _correndo else _vel_andar(true)) * _mult_vel()
	else:
		estado = Estado.PARADO
		vel.x = 0.0


func _escolher_golpe(apertados: Dictionary) -> Dictionary:
	for g in golpes:
		var cmd: String = str(g.get("comando", ""))
		if cmd == "":
			continue
		var soco: bool = apertados.get("LP", false) or apertados.get("SP", false)
		var chute: bool = apertados.get("LK", false) or apertados.get("SK", false)
		if (cmd.ends_with("P") and soco) or (cmd.ends_with("K") and chute):
			if _comando_ok(cmd) and _condicoes_ok(g) and Barra.custo_do_golpe(g) <= barra.valor and (not g["so_ar"] or no_chao):
				return g
	for g in golpes:
		var d: Dictionary = g
		if str(d.get("comando", "")) != "" or not (d["input"] as Dictionary).is_empty() or not _condicoes_ok(d):
			continue
		if not apertados.get(d["botao"], false):
			continue
		if not _bloco_do_tipo(d, "comecar_de").is_empty():
			continue
		if d["carga"] == "tras" and carga_tras_t < float(d["carga_seg"]):
			continue
		if d["carga"] == "baixo" and carga_baixo_t < float(d["carga_seg"]):
			continue
		if d["so_ar"] and not no_chao:
			continue
		if Barra.custo_do_golpe(d) > barra.valor:
			continue
		return d
	return {}


func _executar(g: Dictionary, encadeado: bool = false) -> void:
	if bool(g.get("uma_tentativa", false)):
		_tentou[_chave_golpe(g)] = no_chao
	_prox_reset()
	if not encadeado:
		_cadeia = 0
	_mov_frames = 0
	_limpar_deslocamento()
	_ultimo_idx_som = -2
	if str(g["carga"]) != "":
		carga_tras_t = 0.0
		carga_baixo_t = 0.0
	var custo: float = Barra.custo_do_golpe(g)
	var ganho: float = Barra.ganho_do_golpe(g)
	_custo_pend = {}
	if ganho > 0.0:
		if bool(g.get("custo_so_acerto", false)):
			_custo_pend = {"golpe": str(g.get("forge_move", "")), "valor": ganho, "enche": true}   # enche só se acertar
		else:
			barra.encher(ganho)
	elif custo > 0.0:
		if bool(g.get("custo_so_acerto", false)):
			_custo_pend = {"golpe": str(g.get("forge_move", "")), "valor": custo}   # cobrado só se acertar
		else:
			barra.gastar(custo)
	_ar_anim = {}
	_ret_nome = ""
	if agachado and not no_chao and not forge.is_empty() and _anim_nome != "":
		var ma: Dictionary = move_resolvido(_anim_nome)
		if not ma.is_empty() and int(ma.get("retoma", -1)) >= 0:
			_ret_nome = _anim_nome   # golpe saindo de um estado com "continuar depois de um golpe"
	if no_chao and estado == Estado.PULANDO and not forge.is_empty():
		_ar_anim = {"nome": _anim_nome, "t": _anim_t, "i": _cur_i, "ct": _cur_t, "est": _cur_est.duplicate(true), "fim": _cur_fim, "forcar": _cur_forcar}
	golpe_atual = g.duplicate(true)
	eventos.append({"tipo": "golpe", "golpe": golpe_atual})
	golpe_acertou = false
	_run_acertado = -1
	_trava_t = 0
	_ult_idx_tag = -1
	_solta_tick = -1
	_magia_nasceu = false
	estado = Estado.ATACANDO
	tempo = 0
	total_ataque = int(g["startup"]) + int(g["active"]) + int(g["recovery"])
	if not no_chao:
		vel.x = 0.0
	_blocos_do_quadro()
	_sons_do_quadro()
	_forge_tags()


# "Ao chegar no fim: Trava" com condições de soltar: ao chegar ao quadro de trava o golpe fica nele, sem contar o
# tempo do golpe (não precisa de startup/active/recovery), até uma condição ou estado (pousou, no ar, agachado,
# parado, botão, analógico, colisão, acertou) acontecer. Aí o golpe termina na hora. Sem condições: vale o tempo
# normal do golpe. Devolve true quando tratou o tick. Limite de 10 s para nunca prender o personagem.
func _trava_do_golpe() -> bool:
	_trava_ate = -1
	if forge.is_empty():
		return false
	var m: Dictionary = move_resolvido(nome_move())
	if m.is_empty() or not bool(m.get("trava", false)):
		return false
	var soltas: Array = m.get("trava_solta", [])
	if soltas.is_empty():
		return false
	var n: int = (m["cron"] as Array).size()
	if tempo < n:
		_trava_ate = n   # ainda tocando até o quadro de trava: o tempo do golpe não encerra antes disso
		return false
	if _parar_ok(soltas) or _trava_t >= 600:
		_fim_do_golpe()
		return true
	_trava_t += 1
	tempo = n
	return true


func _processar_ataque(apertados: Dictionary) -> void:
	if not forge.is_empty() and tempo > 0:
		var ma: Dictionary = move_resolvido(nome_move())
		if not ma.is_empty() and not (ma["cron"] as Array).is_empty():
			var atual: int = _idx_cron(ma, tempo - 1)
			if _idx_cron(ma, tempo) != atual:
				var fa: Dictionary = ma["frames"][atual]
				if not (fa.get("proximo", {}) as Dictionary).is_empty():
					if not _prox_pronto(fa):
						return   # o frame espera o evento (acertou, botão, colisão) antes de seguir
					_prox_reset()
	tempo += 1
	if _trava_do_golpe():
		return
	if tempo > total_ataque and tempo >= _trava_ate:
		_fim_do_golpe()
		return
	# Formato 2: golpe com condição "depois de" interrompe o atual e começa no frame 0.
	if _modo_arquivo and _cadeia < 6:
		var enc: Dictionary = _escolher_golpe_arquivo(apertados, true)
		if not enc.is_empty():
			_cadeia += 1
			_executar_arquivo(enc, true)
			return
	# Quick logo depois de começar um golpe (soco fraco e depois o forte) vira o golpe forte na hora.
	if tempo <= QUICK_JANELA_COMBO and not _modo_arquivo:
		var rev: String = _quick_pedido(apertados)
		if rev != "" and _tentar_quick(rev):
			return
	_blocos_do_quadro()
	_sons_do_quadro()
	_forge_tags()
	vel.x -= _desl_vx
	_desl_vx = 0.0
	if _mov_frames > 0:
		vel.x = _mov_vx
		_mov_frames -= 1
	elif not no_chao:
		vel.x = 0.0
	_aplicar_deslocamento()
	_tentar_encadear(apertados)


# A esquiva pelo botão ESQ é invulnerável e atravessa; o backdash não tem essas propriedades.
func esquivando_invulneravel() -> bool:
	return estado == Estado.ESQUIVANDO and not _esq_backdash


# Deslocamento Y do bloco Deslocamento (px, + = para cima). Fora dele o personagem volta ao chão (ver _aplicar_fisica).
func _mover_y(dy_px: float) -> void:
	pos.y -= dy_px
	_dy_acum += dy_px
	_dy_tick = true


func _limpar_deslocamento() -> void:
	vel.x -= _desl_vx
	_desl_vx = 0.0
	_recuo_t = 0
	_recuo_vx = 0.0


# "deslocamentos" do Forge, só em golpes: (1) andar durante os quadros de..ate (dist_px no total,
# repartido pelos ticks desses quadros); (2) recuo depois de acertar/bloquear. Soma em vel.x;
# paredes e separação de corpos continuam valendo (pos é limitada em _aplicar_fisica).
func _aplicar_deslocamento() -> void:
	if forge.is_empty():
		return
	var m: Dictionary = move_resolvido(nome_move())
	if m.is_empty() or not m.has("desloc"):
		return
	var frente: float = 1.0 if direita else -1.0
	var extra: float = 0.0
	var cron: Array = m["cron"]
	if not cron.is_empty() or not (m.get("cron_loop", []) as Array).is_empty():
		var idx: int = _idx_cron(m, tempo - 1)
		var frames: Array = m["frames"]
		for q in (m["desloc"] as Dictionary)["quadros"]:
			if idx < int(q["de"]) or idx > int(q["ate"]) or not _se_ok(str(q.get("se", ""))):
				continue
			var soma: int = 0
			for i in range(int(q["de"]), mini(int(q["ate"]), frames.size() - 1) + 1):
				soma += maxi(int(frames[i]["ticks"]), 1)
			if soma > 0:
				extra += float(q["dist_px"]) / float(soma) / DT * escala_fisica * frente
				if float(q.get("dist_y_px", 0.0)) != 0.0:
					_mover_y(float(q["dist_y_px"]) / float(soma) * escala_fisica)
	if _recuo_t > 0:
		extra += _recuo_vx
		_recuo_t -= 1
	if extra != 0.0:
		vel.x += extra
		_desl_vx = extra


# "deslocamentos" (quadros) em qualquer estado que não seja golpe: anda dist_px durante os quadros de..ate
# da animação que está tocando (andar, pular, cair, levantar, esquiva, reações...). Move pos direto.
func _deslocar_animacao() -> void:
	if forge.is_empty() or estado == Estado.ATACANDO or estado == Estado.KO:
		return
	var m: Dictionary = move_resolvido(nome_move())
	if m.is_empty() or not m.has("desloc"):
		return
	var qs: Array = (m["desloc"] as Dictionary)["quadros"]
	if qs.is_empty():
		return
	var idx: int = _indice_forge(m)
	if idx < 0:
		return
	var frames: Array = m["frames"]
	var frente: float = 1.0 if direita else -1.0
	for q in qs:
		if idx < int(q["de"]) or idx > int(q["ate"]) or not _se_ok(str(q.get("se", ""))):
			continue
		var soma: int = 0
		for i in range(int(q["de"]), mini(int(q["ate"]), frames.size() - 1) + 1):
			soma += maxi(int(frames[i]["ticks"]), 1)
		if soma > 0:
			pos.x += float(q["dist_px"]) / float(soma) * escala_fisica * frente
			if float(q.get("dist_y_px", 0.0)) != 0.0:
				_mover_y(float(q["dist_y_px"]) / float(soma) * escala_fisica)


# Chamado pela Luta quando este personagem acerta ("acerto") ou é bloqueado ("bloqueio") em
# corpo a corpo: começa o recuo previsto no golpe (deslocamentos ao_acertar / ao_bloquear).
func iniciar_recuo(res: String) -> void:
	if forge.is_empty() or estado != Estado.ATACANDO:
		return
	var m: Dictionary = move_resolvido(nome_move())
	if m.is_empty() or not m.has("desloc"):
		return
	var r: Dictionary = (m["desloc"] as Dictionary)["ao_acertar" if res == "acerto" else "ao_bloquear"]
	var n: int = int(r["ticks"])
	if n <= 0 or float(r["recuo_px"]) <= 0.0:
		return
	var frente: float = 1.0 if direita else -1.0
	_recuo_t = n
	_recuo_vx = -float(r["recuo_px"]) / float(n) / DT * escala_fisica * frente


func _mult_vel() -> float:
	return FLATLINE_VEL if flatline else 1.0


func _quick_pedido(apertados: Dictionary) -> String:
	if bool(apertados.get("QP", false)):
		return "P"
	if bool(apertados.get("QK", false)):
		return "K"
	return ""


# Executa o golpe forte (SP, SK) direto na parte ativa. Devolve false se não deu.
func _tentar_quick(tipo: String) -> bool:
	if flatline:
		return false
	var botao: String = "SP" if tipo == "P" else ("SK" if tipo == "K" else "BO")
	var g: Dictionary = {}
	for x in golpes:
		var d: Dictionary = x
		if bool(d["base"]) and str(d["botao"]) == botao:
			g = d
			break
	if g.is_empty() or (bool(g["so_ar"]) and not no_chao):
		return false
	_executar(g)
	var inicio: int = int(g["startup"])
	for t in range(1, inicio + 1):
		tempo = t
		_blocos_do_quadro()
	tempo = inicio
	_sons_do_quadro()
	pulse_ocioso = 0
	pulse = minf(100.0, pulse + PULSE_POR_USO)
	if pulse >= 100.0:
		flatline = true
	eventos.append({"tipo": "quick", "golpe": {}})
	return true


func _bloco_do_tipo(g: Dictionary, tipo: String) -> Dictionary:
	for b in g.get("blocos", []):
		if str((b as Dictionary)["tipo"]) == tipo:
			return b
	return {}


func _golpe_por_nome(nome: String) -> Dictionary:
	for g in golpes:
		if str((g as Dictionary)["nome"]) == nome:
			return g
	return {}


# Blocos que acontecem num frame do golpe: mover, pular, parar e lançar magia.
func _blocos_do_quadro() -> void:
	for b in golpe_atual.get("blocos", []):
		var d: Dictionary = b
		var tipo: String = str(d["tipo"])
		if not d.has("quadro") or int(d["quadro"]) != tempo:
			continue
		match tipo:
			"mover":
				_mov_vx = float(d["vx"]) * (1.0 if direita else -1.0)
				_mov_frames = int(d["frames"])
			"pular":
				vel.y = -absf(float(d["vy"]))
				no_chao = true
			"parar":
				_mov_frames = 0
				vel.x = 0.0
			"projetil":
				eventos.append({"tipo": "projetil", "golpe": golpe_atual, "bloco": d})


# Sons marcados em sprites do golpe: tocam quando o sprite aparece.
func _sons_do_quadro() -> void:
	var sons: Array = golpe_atual.get("sons_quadros", [])
	if sons.is_empty():
		return
	var idx: int = Formato.indice_no_tempo(golpe_atual, tempo)
	if idx == _ultimo_idx_som:
		return
	_ultimo_idx_som = idx
	for s in sons:
		if int((s as Dictionary)["quadro"]) == maxi(idx, 0):
			eventos.append({"tipo": "som_quadro", "golpe": {}, "arquivo": str((s as Dictionary)["arquivo"])})


# Golpe que "começa de outro": a partir do fim do startup, se o botão dele for apertado.
func _tentar_encadear(apertados: Dictionary) -> void:
	if _cadeia >= 6 or tempo < int(golpe_atual["startup"]):
		return
	for g in golpes:
		var d: Dictionary = g
		var b: Dictionary = _bloco_do_tipo(d, "comecar_de")
		if b.is_empty() or str(b["golpe"]) != str(golpe_atual["nome"]):
			continue
		if str(b["quando"]) == "acertar" and not golpe_acertou:
			continue
		if not apertados.get(d["botao"], false):
			continue
		if bool(d["so_ar"]) and not no_chao:
			continue
		if Barra.custo_do_golpe(d) > barra.valor:
			continue
		_cadeia += 1
		_executar(d, true)
		return


# Fim do golpe: bloco "Quando o golpe terminar" (subir ou ir para outro golpe).
# Primeiro tick (na lista de ticks, contando o trecho em loop) em que o sprite q aparece; -1 se não aparece.
static func _tick_do_sprite(m: Dictionary, q: int) -> int:
	var cron: Array = m["cron"]
	for t in range(cron.size()):
		if int(cron[t]) == q:
			return t
	var lp: Array = m.get("cron_loop", [])
	for t in range(lp.size()):
		if int(lp[t]) == q:
			return cron.size() + t
	return -1


# Acabou um golpe e o personagem continua no mesmo estado (ex.: agachado): a animação volta no sprite escolhido (não repete a descida).
func _retomar_anim_do_estado() -> void:
	var nome: String = _ret_nome
	_ret_nome = ""
	if nome == "" or estado == Estado.PULANDO or not agachado or nome_move() != nome:
		return
	var m: Dictionary = move_resolvido(nome)
	if m.is_empty() or int(m.get("retoma", -1)) < 0:
		return
	var q: int = mini(int(m["retoma"]), (m["frames"] as Array).size() - 1)
	var t0: int = _tick_do_sprite(m, q)
	if t0 < 0:
		return
	_anim_nome = nome
	_anim_t = 0
	_anim_off = t0
	_cur_i = q
	_cur_t = 0
	_cur_est = {"pass": {}, "dir": {}}
	_cur_fim = false
	_cur_forcar = false
	_manter = ""


# Voltou ao pulo depois de um golpe aéreo: a animação do pulo continua de onde estava (sem passar pela pose de saída).
func _retomar_anim_do_pulo() -> void:
	var a: Dictionary = _ar_anim
	_ar_anim = {}
	if a.is_empty() or estado != Estado.PULANDO or str(a["nome"]) == "" or nome_move() != str(a["nome"]):
		return
	_anim_nome = str(a["nome"])
	_anim_t = int(a["t"])
	_cur_i = int(a["i"])
	_cur_t = int(a["ct"])
	_cur_est = a["est"]
	_cur_fim = bool(a["fim"])
	_cur_forcar = bool(a["forcar"])


func _fim_do_golpe() -> void:
	var g: Dictionary = golpe_atual
	if not g.is_empty():
		_hist_golpes.append({"nome": str(g.get("nome", "")), "move": str(g.get("forge_move", "")), "acertou": golpe_acertou, "t": relogio})
		if _hist_golpes.size() > 6:
			_hist_golpes.pop_front()
	golpe_atual = {}
	tempo = 0
	_mov_frames = 0
	_limpar_deslocamento()
	estado = Estado.PULANDO if no_chao else Estado.PARADO
	_retomar_anim_do_pulo()
	_retomar_anim_do_estado()
	var b: Dictionary = _bloco_do_tipo(g, "ao_fim")
	if b.is_empty():
		return
	if str(b["acao"]) == "subir":
		vel.y = -absf(float(b["vy"]))
		no_chao = true
		estado = Estado.PULANDO
		eventos.append({"tipo": "pulo", "golpe": {}})
	elif _cadeia < 6:
		var alvo: Dictionary = _golpe_por_nome(str(b["golpe"]))
		if not alvo.is_empty():
			_cadeia += 1
			_executar(alvo, true)


# Decolagem: começa no chão, sem movimento. Ao fim, decide alto ou baixo pelo cima
# (ainda segurado = alto; já solto = baixo) e sai com a direção escolhida no início.
func _iniciar_decolagem(dir: Vector2, pulo: String = "") -> void:
	_pulo_atual = pulo
	_ar_anim = {}
	_anim_nome = ""      # a animação do pulo sempre recomeça do primeiro quadro
	_manter = ""
	_pouso_t = 0
	pulo_sombra = pulo.begins_with("sombra") if pulo != "" else frames_desde_baixo <= JANELA_PULO_SOMBRA
	pulo_direcao_x = dir.x if absf(dir.x) > DIRECAO_SALTO_MIN else 0.0
	estado = Estado.DECOLANDO
	tempo = 0
	duracao = DECOLAGEM_SOMBRA if pulo_sombra else DECOLAGEM_NORMAL
	var dp: Dictionary = (forge.get("pulos", {}) as Dictionary).get(pulo, {})
	if pulo != "" and dp.has("saida"):
		duracao = maxi(int(dp["saida"]), 1)   # ticks na agachada do pulo, ainda no chão
	vel = Vector2.ZERO


func _processar_decolagem(dir: Vector2) -> void:
	tempo += 1
	vel.x = 0.0
	if tempo < duracao:
		return
	var alto: bool = dir.y < -0.5
	if _pulo_atual != "":
		# Pulo do arquivo: ainda segurando cima = alto; direção 7/8/9 final se o analógico já girou.
		_pulo_atual = _pulo_final(_pulo_atual, alto)
		pulo_sombra = _pulo_atual.begins_with("sombra")
		if absf(dir.x) > DIRECAO_SALTO_MIN and alto:
			pulo_direcao_x = dir.x
	var dados_pulo: Dictionary = (forge.get("pulos", {}) as Dictionary).get(_pulo_atual, {})
	if _pulo_atual != "" and not dados_pulo.is_empty():
		# Pulo do arquivo: altura (px), ticks no ar e avanço (px) vêm da Forge. Parábola simétrica.
		var t_ar: float = float(int(dados_pulo["ticks"])) * DT
		var altura: float = float(dados_pulo["altura"]) * escala_fisica
		_pulo_ticks = int(dados_pulo["ticks"])
		_grav = 8.0 * altura / (t_ar * t_ar)
		vel.y = -4.0 * altura / t_ar
		_pulo_curva = dados_pulo.get("curva", []) as Array
		_pulo_pins = dados_pulo.get("pins", []) as Array
		_pulo_alt = altura
		var lado: float = 0.0 if absf(pulo_direcao_x) < 0.1 else signf(pulo_direcao_x)
		vel.x = lado * float(dados_pulo["avanco"]) * escala_fisica / t_ar * _mult_vel()
	else:
		_pulo_ticks = 0
		_pulo_curva = []
		_pulo_pins = []
		_grav = GRAVIDADE
		if pulo_sombra:
			vel.y = VEL_SOMBRA_ALTO if alto else VEL_SOMBRA_BAIXO
		else:
			vel.y = VEL_NORMAL_ALTO if alto else VEL_NORMAL_BAIXO
		vel.x = pulo_direcao_x * VEL_ANDAR * _mult_vel()
	no_chao = true
	eventos.append({"tipo": "pulo", "golpe": {}})
	estado = Estado.PULANDO
	tempo = 0
	duracao = 0


func _iniciar_esquiva(dir: Vector2, backdash: bool = false) -> void:
	var frente: float = 1.0 if direita else -1.0
	esquiva_dir = -frente if dir.x * frente < -0.5 else frente
	_esq_backdash = backdash
	# Backdash usa sua configuração; esquiva via ESQ usa roll, para frente e para trás.
	var cfg: Dictionary = _cfg("backdash" if backdash else "roll")
	var ticks: int = int(cfg["ticks"]) if not cfg.is_empty() else ESQUIVA_FRAMES
	_esq_vel = ESQUIVA_VEL if cfg.is_empty() else float(cfg["dist"]) * escala_fisica / (float(ticks) * DT)
	# Backdash: velocidade em px/s escolhida nos Padrões (0 = vem da distância e da duração) e um arco curto de subida.
	_esq_alt = 0.0
	if backdash and not cfg.is_empty():
		if float(cfg.get("vel", 0.0)) > 0.0:
			_esq_vel = float(cfg["vel"]) * escala_fisica
		_esq_alt = float(cfg.get("altura", 0.0)) * escala_fisica
	esquiva_trava = ticks + ESQUIVA_RECARGA
	eventos.append({"tipo": "esquiva", "golpe": {}})
	estado = Estado.ESQUIVANDO
	tempo = 0
	duracao = ticks
	golpe_atual = {}
	bloqueado = false
	vel.x = esquiva_dir * _esq_vel


func _processar_temporizado() -> void:
	tempo += 1
	if estado == Estado.ESQUIVANDO:
		vel.x = esquiva_dir * _esq_vel
		if _esq_alt > 0.0 and _esq_backdash:
			var u: float = clampf(float(tempo) / float(maxi(1, duracao)), 0.0, 1.0)
			var sobe: float = 4.0 * _esq_alt * u * (1.0 - u)   # arco: sobe e desce no tempo do backdash
			pos.y = CHAO_Y - sobe
			_dy_acum = sobe
			_dy_tick = true
	elif estado == Estado.GUARDA_QUEBRADA:
		vel.x *= 0.85
		guarda = GUARDA_MAX * float(tempo) / float(maxi(1, duracao))
	elif estado == Estado.LEVANTANDO and _roll_back:
		vel.x = _empurrao_base() * ESQUIVA_VEL * 0.5
	else:
		vel.x = 0.0
	if tempo >= duracao:
		_voltar_neutro()


func _processar_caido(apertados: Dictionary) -> void:
	tempo += 1
	var costas_agora: bool = _queda_tras
	if not arremessado:
		vel.x *= 0.85
	var esq_agora: bool = bool((_hist_bt[_hist_bt.size() - 1] as Dictionary).get("ESQ", false))
	if _modo_arquivo and caido_recuperavel and esq_agora and CHAO_Y - pos.y <= Combate.ALTURA_CANELA:
		# Quick recovery: ESQ quando o corpo está na altura da canela do chão ou abaixo: roll_back, sem custo.
		_limpar_reacoes()
		_roll_back = true
		estado = Estado.LEVANTANDO
		tempo = 0
		duracao = Combate.ROLL_BACK_FRAMES
		vel.x = _empurrao_base() * ESQUIVA_VEL * 0.5
		return
	if not _modo_arquivo and caido_recuperavel and apertados.get("ESQ", false) and barra.valor >= CUSTO_LEVANTAR:
		barra.gastar(CUSTO_LEVANTAR)
		_limpar_reacoes()
		_levanta_costas = costas_agora if _lev_forca == "" else (_lev_forca == "costas")
		_anim_hit = ""
		_anim_sit = ""
		estado = Estado.LEVANTANDO
		tempo = 0
		duracao = ESQUIVA_FRAMES
		vel.x = 0.0
		return
	if tempo >= duracao and not arremessado:
		if _wall and _wall_fase == 3:
			_lev_forca = "frente"   # depois do caindo_indefeso o levantar é sempre o levantando_frente
			_iniciar_levantar(false)
			_lev_da_parede = true
		else:
			_iniciar_levantar(costas_agora)


# Começa a animação de levantar. O levantar escolhido na Forge (frente/costas) vale; sem escolha, o da queda.
# Como a animação de queda que está tocando termina: "frente", "costas" ou "" (não definido na Forge).
func _termina_da_queda() -> String:
	if estado != Estado.CAIDO and estado != Estado.KO:
		return ""
	var m: Dictionary = (forge.get("moves", {}) as Dictionary).get(nome_move(), {})
	return str(m.get("termina", ""))


# Postura de quem apanha: "ar" (fora do chão), "agachado" ou "pe".
func _postura_hit() -> String:
	if no_chao:
		return "ar"
	return "agachado" if agachado else "pe"


# Reação do golpe para a postura atual: {anim, sobe} ou {} se o golpe não define.
func _reacao_do_golpe(g: Dictionary) -> Dictionary:
	var r: Dictionary = g.get("reacoes", {})
	return r.get(_postura_hit(), {})


func _iniciar_levantar(costas_agora: bool = false) -> void:
	_limpar_reacoes()
	_lev_da_parede = false
	var term: String = _termina_da_queda()
	if _lev_forca == "" and term != "":
		_lev_forca = term
	_levanta_costas = costas_agora if _lev_forca == "" else (_lev_forca == "costas")
	_anim_hit = ""
	_anim_sit = ""
	estado = Estado.LEVANTANDO
	tempo = 0
	duracao = _t_levantando()
	vel.x = 0.0


func _processar_golpeado() -> void:
	tempo += 1
	vel.x *= 0.85
	if tempo >= duracao:
		_voltar_neutro()


func _voltar_neutro() -> void:
	estado = Estado.PULANDO if no_chao else Estado.PARADO
	tempo = 0
	duracao = 0
	bloqueado = false
	golpe_atual = {}
	_stun = false
	_imposing = false
	_roll_back = false


# Janela de just defense: abre quando o "trás" é apertado de novo (soltou e apertou).
func _atualizar_parry(tras_novo: bool, atras: bool) -> void:
	_tras_antes = atras
	if parry_trava > 0:
		parry_trava -= 1
	if parry_janela > 0:
		parry_janela -= 1
		if parry_janela == 0:
			parry_trava = PARRY_RECARGA
	elif tras_novo and parry_trava == 0 and estado in [Estado.PARADO, Estado.ANDANDO, Estado.PULANDO, Estado.DEFENDENDO]:
		parry_janela = JANELA_PARRY


func _guard_cancel() -> void:
	barra.gastar(CUSTO_GUARD_CANCEL)
	var sentido: float = 1.0 if oponente.pos.x > pos.x else -1.0
	oponente.receber_blowback(sentido * 300.0)
	_voltar_neutro()

# ---------- Hitbox e colisão (quem decide o acerto é a Luta) ----------

# Corpo físico (pushbox) que o quadro atual pede, no mundo. Vazio = sem dados do Forge.
func _corpo_alvo() -> Rect2:
	if tem_forge():
		var f: Dictionary = quadro_forge()
		var rs: Array = _rects_forge(f, "pushbox")
		if rs.is_empty():
			rs = _rects_forge(f, "hurtbox")
		if not rs.is_empty():
			var u: Rect2 = rs[0]
			for r in rs:
				u = u.merge(r)
			return u
	return Rect2()


# As bordas laterais do corpo andam no máximo PUSH_VEL px por tick até a caixa do quadro (em coordenadas
# "para a frente", que não mudam quando o personagem vira). A altura e a base seguem o quadro direto.
func _atualizar_corpo() -> void:
	var t: Rect2 = _corpo_alvo()
	if t.size == Vector2.ZERO:
		_corpo_ok = false
		return
	var s: float = 1.0 if direita else -1.0
	var a: float = (t.position.x - pos.x) * s
	var b: float = (t.end.x - pos.x) * s
	var alvo := Vector2(minf(a, b), maxf(a, b))
	if not _corpo_ok:
		_corpo_l = alvo
		_corpo_ok = true
	else:
		_corpo_l.x = move_toward(_corpo_l.x, alvo.x, Combate.PUSH_VEL)
		_corpo_l.y = move_toward(_corpo_l.y, alvo.y, Combate.PUSH_VEL)


func corpo_rect() -> Rect2:
	var t: Rect2 = _corpo_alvo()
	if t.size != Vector2.ZERO:
		if not _corpo_ok:
			return t
		var x0: float = pos.x + _corpo_l.x if direita else pos.x - _corpo_l.y
		return Rect2(x0, t.position.y, _corpo_l.y - _corpo_l.x, t.size.y)
	var w: float = CORPO_LARGURA * escala
	var h: float = altura_corpo()
	return Rect2(pos.x - w * 0.5, pos.y - h, w, h)


# Bloco active (hit) em que o golpe está agora: 0, 1, 2… (-1 = fora de um active ou sem Forge).
func run_atual() -> int:
	var f: Dictionary = quadro_forge()
	return int(f.get("run", -1)) if not f.is_empty() else -1


# O golpe ainda pode acertar? Sim se nunca acertou, ou se está num bloco active NOVO (golpe com vários hits).
func pode_acertar() -> bool:
	if not golpe_acertou:
		return true
	return run_atual() > _run_acertado


# Dados do golpe para o hit que está valendo: do 2º hit em diante trocam dano, nível, hit, propriedades e reações pelos da aba daquele hit.
func golpe_do_hit() -> Dictionary:
	var g: Dictionary = golpe_atual
	var r: int = run_atual()
	var ex: Array = g.get("hits_extra", [])
	if r < 1 or r - 1 >= ex.size():
		return g
	var e: Dictionary = ex[r - 1]
	var d: Dictionary = g.duplicate(false)
	d["dano_pct"] = float(e["dano_pct"])
	d["nivel"] = str(e["nivel"])
	if not (e["hit"] as Dictionary).is_empty():
		d["hit"] = e["hit"]
	d["props"] = e["props"]
	d["reacoes"] = e["reacoes"]
	return d


func hitbox_ativa() -> bool:
	if estado != Estado.ATACANDO or golpe_atual.is_empty():
		return false
	if tem_forge():
		return not hit_rects().is_empty() or not throw_rects().is_empty()
	var inicio: int = int(golpe_atual["startup"])
	var fim: int = inicio + int(golpe_atual["active"])
	return tempo > inicio and tempo <= fim


# Hitbox na escala do personagem. Virado para a esquerda, espelha em relação ao corpo.
func hitbox_rect() -> Rect2:
	if not hitbox_ativa():
		return Rect2()
	var hb: Dictionary = golpe_atual["hitbox"]
	var x_rel: float = float(hb["x"]) * escala
	var w: float = float(hb["w"]) * escala
	var x: float = pos.x + x_rel if direita else pos.x - x_rel - w
	return Rect2(x, pos.y + float(hb["y"]) * escala, w, float(hb["h"]) * escala)


func resultado_para(g: Dictionary) -> String:
	if imune_agora() or esquivando_invulneravel() or estado == Estado.LEVANTANDO or estado == Estado.KO or estado == Estado.PARRY:
		return "nada"
	var antichao: bool = g["antichao"]
	if estado == Estado.CAIDO:
		var qd: Dictionary = _cfg("queda")
		if _ticks_fase(nome_move(), "acertavel") >= 0:
			# Sprites marcados como Acertável na Forge: só pode ser acertado caído enquanto um deles está na tela.
			if not _acertavel_agora():
				return "nada"
		else:
			var lim: int = -1 if qd.is_empty() else int(qd["acertavel"])
			var lg: int = _tempo_anim(nome_move(), "acertavel")   # legado: tempo numérico de arquivo antigo
			if lg >= 0:
				lim = lg
			if lim >= 0 and tempo > lim:
				return "nada"
		return "acerto" if antichao else "nada"
	if antichao:
		return "nada"
	if bloqueando and parry_janela > 0:
		return "parry"
	if bloqueando:
		var nivel: String = str(g.get("nivel", "mid"))
		if nivel == "low" and not agachado and not no_chao:
			return "acerto"
		if nivel == "overhead" and agachado:
			return "acerto"
		return "bloqueio"
	return "acerto"


# Just defense: sem dano, sem gastar a barra de defesa.
func receber_parry(_g: Dictionary) -> void:
	estado = Estado.PARRY
	tempo = 0
	duracao = PARRY_FRAMES
	bloqueado = false
	golpe_atual = {}
	vel.x = 0.0
	parry_janela = 0
	parry_trava = 0
	parry_aviso = PARRY_AVISO
	eventos.append({"tipo": "parry", "golpe": {}})


func _quebrar_guarda() -> void:
	estado = Estado.GUARDA_QUEBRADA
	tempo = 0
	duracao = GUARDA_QUEBRADA_FRAMES
	guarda = 0.0
	bloqueado = false
	golpe_atual = {}
	vel.x = _empurrao_base() * 60.0
	guarda_aviso = PARRY_AVISO
	eventos.append({"tipo": "guarda_quebrada", "golpe": {}})


func receber_bloqueio(g: Dictionary) -> void:
	reacao_nivel = str(g.get("nivel", "mid"))
	frames_sem_guarda = 0
	var custo_guarda: float = float(GUARDA_CUSTO.get(int(g["forca"]), 14.0))
	if flatline:
		custo_guarda *= FLATLINE_GUARDA
	guarda -= custo_guarda
	if guarda <= 0.0:
		_quebrar_guarda()
		return
	eventos.append({"tipo": "bloqueio", "golpe": g})
	estado = Estado.GOLPEADO
	tempo = 0
	duracao = BLOQUEIO
	bloqueado = true
	golpe_atual = {}
	vel.x = _empurrao_base() * 60.0


func _tem_prop(g: Dictionary, k: String) -> bool:
	for p in g.get("props", []):
		if str(p["k"]) == k:
			return true
	return false


func receber_acerto(g: Dictionary, dano: float) -> void:
	reacao_nivel = str(g.get("nivel", "mid"))
	var era_caido: bool = estado == Estado.CAIDO
	_limpar_reacoes()
	_lev_forca = ""
	_anim_hit = ""
	_anim_sit = ""
	_pendente = {}
	_manter = ""
	vida = maxf(0.0, vida - dano)
	dano_sem_revide += dano
	golpe_atual = {}
	bloqueado = false
	tempo = 0
	if vida <= 0.0:
		estado = Estado.KO
		vel.x = 0.0
		return
	var arquivo: bool = not (g.get("input", {}) as Dictionary).is_empty()
	# Propriedades do golpe (Formato 2). wall, ricochete e imposing ignoram o bloco hit.
	if _tem_prop(g, "imposing"):
		eventos.append({"tipo": "acerto", "golpe": g})
		estado = Estado.GOLPEADO
		duracao = IMPOSING_FRAMES
		_imposing = true
		vel = Vector2.ZERO
		return
	var parede: bool = _tem_prop(g, "wall") or _tem_prop(g, "ricochete")
	var blowoff: bool = g["blowoff"]
	var queda: bool = _tem_prop(g, "queda") or _tem_prop(g, "no_recovery")
	# Reação do golpe para a situação de quem apanha (de pé / agachado / no ar). Quem já está caído não muda.
	var rs: Dictionary = {} if era_caido else _reacao_do_golpe(g)
	var anim_sit: String = str(rs.get("anim", ""))
	var sobe_sit: float = float(rs.get("sobe", 0.0))
	var knock_sit: bool = anim_sit.begins_with("caindo") or anim_sit == "rebatido" or anim_sit == "arremessado_parede"
	_anim_sit = anim_sit
	var knock: bool = era_caido or bool(g["antichao"]) or blowoff or parede or queda or knock_sit or (not arquivo and int(g["forca"]) >= 3)
	reacao = _classificar_reacao(g, knock)
	eventos.append({"tipo": "acerto", "golpe": g})
	var hit: Dictionary = g.get("hit", {})
	if knock:
		estado = Estado.CAIDO
		duracao = _t_caido(blowoff)
		caido_recuperavel = not (blowoff or parede or _tem_prop(g, "no_recovery"))
		for p in g.get("props", []):
			if str(p["k"]) == "queda" and str(p["estagio"]) == "tras":
				_queda_tras = true
			if ["wall", "ricochete", "queda", "no_recovery"].has(str(p["k"])):
				# Escolhas da Forge: animação de hit de quem cai e qual levantar toca no fim.
				if _lev_forca == "" and str(p.get("levantar", "")) != "":
					_lev_forca = str(p["levantar"])
				if _anim_hit == "" and str(p.get("anim_hit", "")) != "":
					_anim_hit = str(p["anim_hit"])
		duracao = _t_caido(blowoff)   # com a animação já definida: o tempo caído escolhido na Forge para ela
		vel.x = 0.0 if era_caido else _empurrao_base() * 120.0
		if parede:
			var dir: float = _direcao_para_longe()
			# A parede está a distância máxima do zoom out de quem bateu, limitada à sala. Fica fixa:
			# a câmera pode mexer depois, mas esta parede não se move até ele levantar.
			# A parede é o ponto mais longe que o zoom out máximo permite entre os dois lutadores: a distância máxima de
			# quem bateu (a mesma da câmera aberta no máximo, com a margem da tela), limitada à sala.
			var dist_max: float = Combate.LARGURA_VISAO / Combate.ZOOM_MIN - 2.0 * Combate.MARGEM_TELA
			var ox: float = oponente.pos.x if oponente != null else pos.x
			var pe2: float = minf(maxf(ox - dist_max, LIMITE_ESQ), pos.x)
			var pd2: float = maxf(minf(ox + dist_max, LIMITE_DIR), pos.x)
			_wall = true
			duracao = _t_parede()
			_ricochete = _tem_prop(g, "ricochete")
			_wall_prox = 1.0 - clampf(absf((pd2 if dir > 0.0 else pe2) - pos.x) / Combate.ZONA_PAREDE, 0.0, 1.0)
			# Velocidade do voo e ponto da parede onde ele bate (Padrões da Forge); 0 = automático.
			var qw: Dictionary = _cfg("queda")
			var vel_w: float = float(qw.get("parede_vel", 0)) if not qw.is_empty() else 0.0
			var ponto_w: float = float(qw.get("parede_ponto", 0)) if not qw.is_empty() else 0.0
			var dist_w: float = absf((pd2 if dir > 0.0 else pe2) - pos.x)
			var tc: int
			if vel_w > 0.0:
				tc = maxi(roundi(dist_w / (vel_w * DT)), 2)   # velocidade dos Padrões manda: quanto maior, mais rápido (o último sprite fica ao bater)
			else:
				tc = maxi(ARREMESSO_FRAMES, 8)   # automático; não depende dos sprites
			# Cada tempo do wall é independente e vem dos Padrões da Forge (card Parede).
			_wall_grudado = _t_parede()
			_wall_desc = int(qw.get("parede_desc", 0)) if not qw.is_empty() else 0
			_wall_fase = 0
			_wall_dir = dir
			_wall_x = pd2 if dir > 0.0 else pe2
			_wall_t0 = tempo
			_wall_tc = tc
			_lancar_voo_parede(pd2 if dir > 0.0 else pe2, tc, ponto_w if ponto_w > 0.0 else 90.0)
		elif blowoff:
			_arremessar()
		elif not hit.is_empty():
			_aplicar_hit(hit)
	else:
		estado = Estado.GOLPEADO
		duracao = HITSTUN
		vel.x = _empurrao_base() * 60.0
		if _tem_prop(g, "stun") or dano_sem_revide >= Combate.STUN_DANO_PCT:
			# Stun: pela prop do golpe, ou por ter perdido 25% de vida sem causar nenhum dano.
			dano_sem_revide = 0.0
			_stun = true
			duracao = STUN_FRAMES
		elif not hit.is_empty():
			duracao = int(hit["tempo"])
			_aplicar_hit(hit)
	# "Sobe": quem apanha é jogado para cima antes de cair (px de altura; no ar vira um novo impulso).
	if sobe_sit > 0.0 and not parede and not blowoff:
		no_chao = true
		_pulo_curva = []
		_pulo_pins = []
		_pouso_t = 0
		_grav = GRAVIDADE
		vel.y = -sqrt(2.0 * GRAVIDADE * sobe_sit * escala_fisica)


# Bloco hit: dx (px para trás, negativo puxa), dy (px para cima). O deslize termina em dx porque a
# velocidade horizontal cai 15% por tick.
func _aplicar_hit(hit: Dictionary) -> void:
	vel.x = _empurrao_base() * float(hit["dx"]) * escala_fisica * 0.15 / DT
	var dy: float = float(hit["dy"]) * escala_fisica
	if dy > 0.0:
		no_chao = true
		_pulo_curva = []
		_pulo_pins = []
		_pouso_t = 0
		_grav = GRAVIDADE
		vel.y = -sqrt(2.0 * GRAVIDADE * dy)


# Arremesso do Blow Off. A direção é para longe de quem bateu. Na metade da tela para onde ele está sendo
# jogado (perto da parede), ele vai até a parede; na outra metade, só é jogado ARREMESSO_DISTANCIA.
func _arremessar() -> void:
	var dir: float = _direcao_para_longe()
	# Perto da parede = a menos de ZONA_PAREDE dela, no lado para onde é jogado.
	var pe: float = maxf(parede_esq, LIMITE_ESQ)
	var pd: float = minf(parede_dir, LIMITE_DIR)
	var perto_da_parede: bool = (dir > 0.0 and pd - pos.x <= Combate.ZONA_PAREDE) or (dir < 0.0 and pos.x - pe <= Combate.ZONA_PAREDE)
	var alvo: float
	if perto_da_parede:
		# um pouco além da parede da câmera: a câmera anda e o clamp garante o contato
		alvo = pd + 40.0 if dir > 0.0 else pe - 40.0
	else:
		alvo = clampf(pos.x + dir * ARREMESSO_DISTANCIA, pe, pd)
	_lancar_arco(alvo, ARREMESSO_FRAMES)


# Direção (+1 ou -1) para longe de quem bateu.
func _direcao_para_longe() -> float:
	if oponente != null and not is_equal_approx(pos.x, oponente.pos.x):
		return 1.0 if pos.x > oponente.pos.x else -1.0
	return _empurrao_base()


# Voa em arco até alvo_x em "frames" ticks. altura < 0 usa a gravidade normal (arco baixo do Blow Off).
func _lancar_arco(alvo_x: float, frames: int, altura: float = -1.0) -> void:
	var t_ar: float = float(frames) * DT
	_grav = GRAVIDADE if altura < 0.0 else 8.0 * altura / (t_ar * t_ar)
	arremessado = true
	_pulo_curva = []
	_pulo_pins = []
	_pouso_t = 0
	no_chao = true
	vel.x = (alvo_x - pos.x) / t_ar
	vel.y = -_grav * DT * float(frames + 1) * 0.5


# Ticks da animação `nome` do personagem (0 se não existe ou é dinâmica).
func _ticks_anim(nome: String) -> int:
	if forge.is_empty():
		return 0
	var m: Dictionary = move_resolvido(nome)
	if m.is_empty() or bool(m.get("dinamico", false)):
		return 0
	return (m["cron"] as Array).size()


# Voo do wall: sobe em direção à parede e chega no ponto mais alto EXATAMENTE ao bater nela (em `frames` ticks).
# Só depois de bater é que começa a descer (_bater_na_parede).
# Voo em linha reta até o ponto da parede (altura em px acima do chão), em `frames` ticks: a velocidade
# horizontal é a dos Padrões e a altura do ponto não muda o tempo do voo.
func _lancar_voo_parede(parede_x: float, frames: int, ponto: float) -> void:
	var t_ar: float = float(frames) * DT
	_grav = 0.0
	arremessado = true
	_pulo_curva = []
	_pulo_pins = []
	_pouso_t = 0
	no_chao = true
	ar_tempo = 0
	vel.x = (parede_x - pos.x) / t_ar
	vel.y = ((CHAO_Y - ponto) - pos.y) / t_ar


# Bateu na parede: encosta nela e fica grudado no último sprite do arremesso pelos ticks escolhidos na Forge.
# Só depois é que começa a descer (_comecar_descida). No ricochete não gruda: volta na hora.
func _bater_na_parede() -> void:
	_wall_fase = 1
	_wall_t0 = tempo
	pos.x = _wall_x
	vel = Vector2.ZERO
	_grav = 0.0
	if _ricochete:
		_grav = GRAVIDADE
		_ricochete_para_oponente()


# Acabou o tempo grudado: toca caindo_indefeso e desce até o chão. Com velocidade escolhida nos Padrões (px/s)
# ele desce a essa velocidade; sem escolha, o tempo é o da animação caindo_indefeso (chega ao chão no último sprite dela).
func _comecar_descida() -> void:
	_wall_fase = 2
	_wall_t0 = tempo
	_grav = GRAVIDADE
	var n_d: int = _ticks_anim("caindo_indefeso")
	var h: float = CHAO_Y - pos.y
	# Sprite de chão: se o caindo_indefeso tem um sprite marcado Caído, ele É o chão. A queda dura exatamente até ele
	# (independe de quantos sprites de queda o personagem tem e da velocidade dos Padrões, que só vale sem essa marca).
	var mc: Dictionary = move_resolvido("caindo_indefeso")
	var tem_chao: bool = false
	if not mc.is_empty() and not bool(mc.get("dinamico", false)):
		for fr in (mc["frames"] as Array):
			if str(fr.get("fase", "")) == "caido":
				tem_chao = true
				break
		if tem_chao:
			n_d = maxi(_n_caindo(mc), 1)
	if _wall_desc > 0 and not tem_chao:
		_grav = 0.0
		vel.y = float(_wall_desc)
	elif n_d > 0 and h > 1.0:
		# queda por passos de 1 tick (vel += g*DT; pos += vel*DT): n ticks percorrem g*DT²*n*(n+1)/2
		_grav = 2.0 * h / (DT * DT * float(n_d) * float(n_d + 1))


# Ricochete: bateu na parede e volta rebatido para o oponente. Quanto mais perto da parede estava, mais alto
# sobe, nunca acima do topo da tela.
func _ricochete_para_oponente() -> void:
	_ricochete = false
	_ricochete_volta = true
	_wall = false
	var alvo: float = oponente.pos.x if oponente != null else (parede_esq + parede_dir) * 0.5
	var altura: float = minf(110.0 + 260.0 * _wall_prox, CHAO_Y - 40.0)
	_lancar_arco(clampf(alvo, maxf(parede_esq, LIMITE_ESQ), minf(parede_dir, LIMITE_DIR)), 44, altura)


# Onde o golpe pegou, pela altura do centro da hitbox: baixo, medio ou alto.
# Golpe baixo que derruba vira "rasteira".
func _classificar_reacao(g: Dictionary, derrubou: bool) -> String:
	var hb: Dictionary = g["hitbox"]
	var centro: float = -(float(hb["y"]) + float(hb["h"]) * 0.5)
	var rel: float = centro / CORPO_ALTURA
	if rel < 0.35:
		return "rasteira" if derrubou else "baixo"
	if rel < 0.7:
		return "medio"
	return "alto"


# Nome da animação (SLOTS do Formato) para o estado atual. "" = animação do golpe.
func slot_animacao() -> String:
	match estado:
		Estado.PARADO:
			return "parado"
		Estado.ANDANDO:
			return "andando"
		Estado.PULANDO, Estado.DECOLANDO:
			return "pulando"
		Estado.DEFENDENDO:
			return "defendendo"
		Estado.GOLPEADO:
			return "bloqueio" if bloqueado else "golpeado_" + reacao
		Estado.CAIDO:
			return "rasteira" if reacao == "rasteira" else "caido"
		Estado.LEVANTANDO:
			return "levantando"
		Estado.ESQUIVANDO:
			return "esquiva"
		Estado.KO:
			return "ko"
		Estado.PARRY:
			return "parry"
		Estado.GUARDA_QUEBRADA:
			return "guarda_quebrada"
	return ""


func receber_blowback(vx: float) -> void:
	reacao = "medio"
	estado = Estado.GOLPEADO
	tempo = 0
	duracao = HITSTUN_BLOWBACK
	bloqueado = false
	golpe_atual = {}
	vel.x = vx


func _empurrao_base() -> float:
	# Empurra para trás, já que o personagem está virado para o oponente
	return -1.0 if direita else 1.0

# ---------- Física e utilidades ----------

func _aplicar_fisica() -> void:
	if no_chao and not _pulo_curva.is_empty() and _pulo_ticks > 0:
		# Pulo com curva da Forge: a altura segue a "montanha" (0 a 1 da altura máxima) ao longo dos ticks no ar.
		ar_tempo += 1
		var u: float = clampf(float(ar_tempo) / float(_pulo_ticks), 0.0, 1.0)
		pos.x += vel.x * DT
		pos.y = CHAO_Y - _pulo_alt * maxf(Nucleo.curva_valor(_pulo_curva, u), 0.0)
		if u >= 1.0:
			pos.y = CHAO_Y
	elif no_chao:
		ar_tempo += 1
		vel.y += _grav * DT
		pos += vel * DT
	else:
		ar_tempo = 0
		pos += vel * DT
		if _dy_acum != 0.0 and not _dy_tick:
			pos.y = CHAO_Y   # acabou o deslocamento Y: volta ao chão
			_dy_acum = 0.0
	_dy_tick = false
	if _wall and _wall_fase == 0 and estado == Estado.CAIDO and ar_tempo >= _wall_tc:
		_bater_na_parede()
	elif _wall and _wall_fase == 1 and estado == Estado.CAIDO and tempo - _wall_t0 >= _wall_grudado:
		_comecar_descida()
	if pos.y >= CHAO_Y:
		pos.y = CHAO_Y
		if no_chao:
			no_chao = false
			vel.y = 0.0
			_grav = GRAVIDADE
			_pulo_ticks = 0
			_pulo_curva = []
			_pulo_pins = []
			if arremessado:
				arremessado = false
				vel.x = 0.0
				if _wall and _wall_fase == 2:
					# Chegou ao chão: termina de tocar os sprites de queda e fica no Caído pelo tempo caído; só então levanta.
					_wall_fase = 3
					var mi: Dictionary = move_resolvido("caindo_indefeso")
					var nc2: int = 0 if mi.is_empty() or bool(mi.get("dinamico", false)) else _n_caindo(mi)
					_wall_t_caido = maxi(tempo, _wall_t0 + nc2)
					duracao = _wall_t_caido + _t_caido(false)
				elif _wall and _wall_fase >= 1:
					_iniciar_levantar()
					_lev_da_parede = true
				elif _ricochete:
					_ricochete_para_oponente()
			# Pouso: deslize horizontal do pulo ou do ataque aéreo para no chão.
			if estado == Estado.PULANDO or estado == Estado.ATACANDO:
				vel.x = 0.0
			if estado == Estado.PULANDO:
				_iniciar_pouso()
				estado = Estado.PARADO
			elif estado == Estado.ATACANDO:
				_pulo_espera = _intervalo_do_pulo()   # golpe aéreo também conta: pousou, espera o intervalo
			_pulo_atual = ""   # só depois do pouso: ele precisa saber qual pulo acabou (intervalo e recovery)
	if estado != Estado.LEVANTANDO:
		_lev_da_parede = false
	if (_wall and (estado == Estado.CAIDO or estado == Estado.KO)) or _lev_da_parede:
		# voo de wall/ricochete: segura na parede fixa do momento do golpe (a câmera não mexe nela)
		if _wall_dir > 0.0:
			pos.x = clampf(pos.x, LIMITE_ESQ, _wall_x)
		else:
			pos.x = clampf(pos.x, _wall_x, LIMITE_DIR)
	else:
		pos.x = clampf(pos.x, maxf(parede_esq, LIMITE_ESQ), minf(parede_dir, LIMITE_DIR))


func nome_estado() -> String:
	return NOMES_ESTADO[estado]
