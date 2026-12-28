extends RefCounted

# AJUSTES DE COMBATE. Mude aqui os números do combate; o Personagem lê tudo deste arquivo.
# Tempos em ticks (60 por segundo), distâncias em px (a tela é 960 x 540), velocidades em px/s.
# Todas as barras valem 100: vida, defesa (guarda), Pulse e especial.

# TAMANHO DOS PERSONAGENS na luta. 1.0 = tamanho antigo (240 px de altura); 1.25 = 25% maiores.
# Mude só este número: velocidades, gravidade e distâncias em px escalam junto. O que já vem do .ember
# (altura e avanço dos pulos, boxes, bloco hit, config) é em px do sprite e escala sozinho.
const TAMANHO: float = 1.25
# --- Escala dos personagens do .ember ---
# >>> TAMANHO GLOBAL DOS SPRITES: mude SÓ o número ESCALA_SPRITES logo abaixo. <<<
# Cada px do sprite vindo da Forge vira ESCALA_SPRITES px na tela, para TODOS os personagens importados
# (desenho + boxes). Maior = sprites maiores. Cada personagem já tem seu tamanho em px na Forge; este
# número só multiplica. Não mexe em pulo, andar, corrida, esquiva, deslocamento nem empurrão.
const ESCALA_SPRITES: float = 2.737
const ESCALA_PIXEL: float = ESCALA_SPRITES                  # nome usado pelo resto do código
# Física dos px do arquivo (distâncias, pulos, velocidades, recuos): NÃO é o tamanho do sprite.
const ALTURA_PADRAO_PX: float = 112.0                         # altura de folha padrão da Forge (64x112)
const ALTURA_BASE: float = 240.0
const ESCALA_FISICA: float = ALTURA_BASE * TAMANHO / ALTURA_PADRAO_PX


# Pulos (altura, ticks no ar e avanço vêm do .ember; estes valem para personagens sem "pulos")
const GRAVIDADE: float = 2300.0 * 1.25 * TAMANHO
const VEL_NORMAL_ALTO: float = -1090.0 * TAMANHO
const VEL_NORMAL_BAIXO: float = -800.0 * TAMANHO
const VEL_SOMBRA_ALTO: float = -1360.0 * TAMANHO
const VEL_SOMBRA_BAIXO: float = -1000.0 * TAMANHO
const DECOLAGEM_NORMAL: int = 4
const DECOLAGEM_SOMBRA: int = 2
const JANELA_PULO_SOMBRA: int = 6
const DIRECAO_SALTO_MIN: float = 0.3

# Movimento e palco
const VEL_ANDAR: float = 400.0 * TAMANHO

# Cenário: a sala de treino tem 960x180 por parte, ampliada 3x (2880 x 540). O pé dos lutadores fica em
# CHAO_Y. >>> ALTURA DO CHÃO: mude CHAO_Y abaixo. Número MAIOR = personagens mais embaixo na tela
# (540 = no limite da borda de baixo). Era 528; subido 10% (475) e depois descido ~7% de 528 (+37) = 512.
const LARGURA_CENARIO: float = 2880.0
const CHAO_Y: float = 512.0
const LIMITE_ESQ: float = 200.0
const LIMITE_DIR: float = 2680.0
const ZONA_PAREDE: float = 400.0   # a menos disso da parede o Blow Off arremessa contra ela

# Câmera de luta: acompanha o meio dos dois e dá zoom conforme a distância entre eles.
const LARGURA_VISAO: float = 960.0   # largura da tela no mundo com zoom 1 (o mesmo VIEW_W da Luta)
const ZOOM_MIN: float = 1.0        # longe: a tela inteira (960 de largura)
# >>> ZOOM PADRÃO DA CÂMERA: ZOOM_MAX é o mais perto que a câmera chega quando a Forge não mexe no zoom.
# Número menor = câmera mais afastada (1.0 = tela inteira, o mais longe possível). Era 1.3, agora 1.12.
const ZOOM_MAX: float = 1.12       # perto: aproxima
const CAM_ALT_K: float = 0.9       # quanto o zoom abre quando alguém pula (maior = abre mais; 0 = não acompanha pulo)
const CAM_MARGEM: float = 190.0    # folga de cada lado ao enquadrar os dois
const CAM_POS_K: float = 7.0       # quão rápido a câmera segue (maior = mais rápido)
# Velocidade do zoom in/out: valores 50% maiores que antes.
const CAM_ZOOM_K: float = 3.75     # suavização do zoom parado
const CAM_ZOOM_VEL: float = 0.018  # soma ao zoom: mais rápido quando se aproximam/afastam depressa
const CAM_ZOOM_K_MAX: float = 13.5
const MARGEM_TELA: float = 110.0   # os lutadores não saem da tela: margem de cada lado

# Blow Off e arremessos
const ARREMESSO_FRAMES: int = 36
const ARREMESSO_DISTANCIA: float = 280.0 * TAMANHO

# Reações ao acerto
const HITSTUN: int = 18
const HITSTUN_BLOWBACK: int = 20
const BLOQUEIO: int = 10
const CAIDO_FRAMES: int = 36
const CAIDO_BLOWOFF: int = 90
const LEVANTAR_FRAMES: int = 18
const IMPOSING_FRAMES: int = 90
const STUN_FRAMES: int = 90

# Esquiva
const ESQUIVA_FRAMES: int = 22
const ESQUIVA_VEL: float = 520.0 * TAMANHO
const ESQUIVA_RECARGA: int = 20
const CUSTO_LEVANTAR: float = 5.0

# Defesa e parry
const JANELA_PARRY: int = 5
const PARRY_FRAMES: int = 14
const PARRY_AVISO: int = 40
const GUARDA_MAX: float = 100.0
const GUARDA_CUSTO := {1: 14.0, 2: 20.0, 3: 28.0}   # gasto da defesa por força do golpe (1, 2, 3)
const GUARDA_QUEBRADA_FRAMES: int = 75
const GUARDA_REGEN_ESPERA: int = 60
const GUARDA_REGEN_POR_FRAME: float = 0.4

# Dano e combo
const FORCA_FORTE: int = 2
const REDUCAO_DANO_FORTE: float = 0.30
const JANELA_COMBO: int = 50

# Quick, Pulse e Flatline
const PULSE_POR_USO: float = 30.0
const PULSE_ESPERA: int = 120
const PULSE_DECAI_FRAME: float = 99.0 / 300.0
const FLATLINE_VEL: float = 0.7
const FLATLINE_GUARDA: float = 1.15
const QUICK_JANELA_COMBO: int = 4

# Especial (barra de 100 = 5 estoques de 20)
const CUSTO_GUARD_CANCEL: float = 10.0

# Movimentos com input do arquivo
const VEL_ANDAR_COSTAS: float = 0.5      # fração da VEL_ANDAR ao andar para trás
const VEL_CORRER: float = 640.0 * TAMANHO          # correndo (comando [6,6] do arquivo)

# Stun por dano: quem sofre este % de vida sem causar nenhum dano ao adversário fica atordoado
const STUN_DANO_PCT: float = 25.0

# Quick recovery: ESQ ao cair, com o corpo até esta altura (px acima do chão, altura da canela), faz roll_back
const ALTURA_CANELA: float = 60.0 * TAMANHO
const ROLL_BACK_FRAMES: int = 22

# "Próximo sprite se...": tempo máximo (ticks) que um frame espera o evento antes de seguir sozinho
const PROXIMO_TIMEOUT: int = 180

# Pushbox: velocidade máxima (px por tick) com que as bordas laterais do corpo físico se movem quando o
# quadro troca de caixa. Evita o corpo "teleportar" e empurrar/atravessar o oponente.
const PUSH_VEL: float = 3.0
