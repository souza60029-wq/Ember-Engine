# Patch da Engine 0.14.26 — hits com todas as opções

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- `hits_extra` (2º hit em diante) agora traz dano, nível, hit, propriedades e reações completos; `golpe_do_hit()` troca todos eles. Removido o "derruba" simples.

# Patch da Engine 0.14.25 — se, vários hits, sprite de chão

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Condição genérica `se` (acertou, errou, no_ar, no_chao, em_pe, agachado, adv_no_ar, adv_agachado) nos sons do quadro e nos deslocamentos por quadros (`_se_ok`, avaliada na hora).
- Golpe com vários hits: cada bloco "active" separado é um hit (`run` nos quadros); `hits_extra` traz dano, hit e derrubar do 2º em diante; `pode_acertar()` libera novo acerto em bloco novo; `golpe_do_hit()` troca os dados.
- Sprite de chão: a descida do wall dura exatamente até o primeiro sprite Caído do caindo_indefeso (ignora a velocidade dos Padrões quando há marca).
- Testes: `_testar_patch62`.

# Patch da Engine 0.14.24 — barras

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Golpe que GASTA barra não enche mais ao acertar: o "ganho fixo por acerto" dos Padrões (Luta.gd) ignorava só os golpes que enchem; agora ignora também os que gastam.
- Barra de força: cada 20% = 1 barra. A faixa mostra só o que falta para a próxima e o número ao lado diz quantas barras cheias (5 = MAX, faixa cheia).

# Patch da Engine 0.14.23 — sem buraco entre faixas de distância

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- A distância era comparada com decimais (ex.: 10,4). "0 a 10" e "11 em diante" deixavam um buraco (10 a 11) onde NENHUM golpe saía. Agora compara o inteiro arredondado, o mesmo que o debug mostra em `dist:N`.
- Teste de regressão em `_testar_patch43`.

# Patch da Engine 0.14.22 — condições descartadas

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- `Formato.normalizar_golpe` filtrava as condições por uma lista branca que NÃO tinha `em_pe` nem `distancia`: elas eram apagadas na hora de carregar o golpe. Resultado: golpes com o mesmo botão ficavam sem condição e saía o primeiro da lista. Agora ambas passam. (Conferido no `.ember` da Vanessa: o arquivo exporta certo.)
- Teste de regressão em `_testar_patch43`.

# Patch da Engine 0.14.21 — distância na escala do sprite

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- A condição `distancia` convertia px da Forge com `escala_fisica` (escala do movimento), mas as pushboxes estão em `escala_sprite`. Agora o vão entre as pushboxes é dividido pela escala do sprite e comparado direto com os px da Forge.
- Debug (Configurações → Debug → hitboxes): cada lutador mostra `dist:N` = o vão atual até o adversário, em px do sprite. É o número para ajustar a condição.

# Patch da Engine 0.14.20 — versão nas Configurações

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Configurações → Geral ganhou a linha "Versão instalada: Patch X.Y.Z" (a do Atualizador, igual à do versao.json), para conferir se o app está atualizado.

# Patch da Engine 0.14.19 — distância pelas caixas de corpo reais

- A distância usa `corpo_rect()` dos dois (a caixa de corpo do Forge não é centrada no pé), não a largura média. Encostados = 0.

# Patch da Engine 0.14.18 — distância entre os corpos

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- A condição `distancia` media entre os CENTROS (pos.x) dos personagens, onde "encostados" já dá dezenas de px. Faixas como 0–20 nunca valiam e "21 ou mais" valia sempre. Agora mede de BORDA a BORDA dos corpos (0 = encostados), × escala física.
- Teste `_testar_patch43` atualizado.

# Patch da Engine 0.14.17 — reações por situação

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Cada golpe pode ter `reacoes` (`pe`, `agachado`, `ar`), cada uma com `anim` (animação de quem apanha) e `sobe` (px que ele sobe antes de cair). A postura é lida na hora do acerto (no ar = `no_chao`). Se `anim` é uma queda, o golpe derruba. Precedência: reação da situação > animação do hit da propriedade > padrão. Quem já está caído não muda.
- Cada animação de queda pode ter `termina` (`frente`/`costas`): na hora de levantar, vale `levantar` da propriedade do golpe > `termina` da queda > o padrão.
- Testes: `_testar_patch53`.

# Patch da Engine 0.14.16 — condição de distância do adversário

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Nova condição `distancia` nos golpes (`de` = mínimo, `ate` = máximo, -1 = sem limite, em px do sprite da Forge × escala física). O golpe só sai se a distância horizontal entre os dois personagens estiver na faixa; sem adversário, não sai. Entra como desempate (+2) como as outras condições de situação.
- Testes: `_testar_patch43`.

# Patch da Engine 0.14.15 — parede do wall na distância máxima do zoom out

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- A parede do wall agora fica na **distância máxima entre os dois lutadores** que o zoom out máximo permite (`LARGURA_VISAO / ZOOM_MIN − 2 × MARGEM_TELA` = 740 px), contada a partir de quem bateu, limitada à sala e fixada no momento do golpe. A versão 0.14.14 usava a borda do zoom out centrada na câmera, o que ainda deixava o personagem perto de quem bateu.
- Removido o `cam_x` que a 0.14.14 passava da Luta ao personagem (não é mais usado).

# Patch da Engine 0.14.14 — parede do wall no zoom out máximo

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- A parede do wall agora é a borda do **zoom out máximo** (tela inteira, `Combate.LARGURA_VISAO` com `ZOOM_MIN`, mesma margem dos lutadores), centrada na câmera no momento do golpe e limitada à sala. Antes era a borda do zoom de agora, que ficava perto quando o zoom estava fechado. Ela continua fixa até ele levantar.
- `Combate.LARGURA_VISAO` (960) novo; a Luta passa o centro da câmera (`cam_x`) aos personagens a cada tick.

# Patch da Engine 0.14.13 — fluxo do wall completo (caindo_indefeso inteiro → Caído → levantando_frente) e Acertável por ticks

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Ao pousar da descida do wall, não levanta mais na hora: termina de tocar TODOS os sprites de queda do `caindo_indefeso` (sem pular nenhum; no ar segura no último sprite de queda), fica no sprite Caído pelo tempo caído (soma dos sprites Caído ou Padrões) e só então levanta.
- Depois do `caindo_indefeso` o levantar é sempre `levantando_frente` (a escolha frente/costas do golpe é ignorada no wall). O tempo do levantar vem dos Padrões ou dos próprios do personagem.
- Acertável por sprite com limite opcional `acertavel_ticks` (0 = sprite todo; N = só os N primeiros ticks dele).

# Patch da Engine 0.14.12 — acertável separado, imunidade, tremida da câmera, parede fixa no limite da câmera

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- **Acertável** deixou de ser fase: é uma marca por sprite (`acertavel: true`), independente de Caindo/Caído. Arquivos antigos com `fase: "acertavel"` viram caído + acertável.
- **Imunidade:** marca por sprite (`imune: true`) em qualquer estado ou golpe. Nos sprites marcados não leva golpe, projétil nem agarrão (`Personagem.imune_agora`).
- **Tremida da câmera:** campo `tremida` {forca px, ticks, de} em qualquer move; começa ao chegar no sprite `de` e dura `ticks`. Desloca só o desenho da câmera.
- **Wall:** a parede é a borda visível da câmera (zoom aberto, margem incluída, limitada à sala) no momento do golpe e não anda mais até o personagem levantar (`_wall_x`).
- Testes: `_testar_patch38`.

# Patch da Engine 0.14.11 — chão 7% mais baixo

`CHAO_Y` 475 → 512 (desceu ~7% de 528). Teste do chão atualizado (pés a 28 px da borda). Não foi compilado nem rodado.

# Patch da Engine 0.14.10 — ponto da parede, fases por sprite nas quedas, sem adendos

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

- Wall: voo em linha reta até a parede (`parede_vel`), altura do impacto em `parede_ponto` (0 = automático), tempo grudado (`parede_ticks`) e descida (`parede_desc`), tudo nos Padrões e independente do resto. No impacto aparece o sprite marcado como impacto (senão o último), sem atraso.
- Quedas (`caindo_frente`, `caindo_tras`, `caindo_rolando`, `rebatido`): cada sprite tem fase Caindo / Caído / Acertável. Tempo caído = soma dos sprites Caído; só é acertável caído enquanto um sprite Acertável está na tela. Sem marcas valem os Padrões.
- Compatibilidade: arquivos antigos com `tempos` numéricos continuam lidos (valem depois das fases marcadas e antes dos Padrões).
- Abertura de .ember enviado de fora: a checagem de recebidos se repete aos 0,5/1,5/3/5/8 s após abrir, para não perder o arquivo entregue com atraso na abertura a frio. A tela de confirmação (Substituir / Adicionar como novo) já existia.
- Removidos os arquivos `ADENDO_*.md` (as referências nas notas antigas também).
- Testes novos em `testes/teste_nucleo.gd` (`_testar_patch37`).

# Patch da Engine 0.14.9 — velocidades wall nos Padrões, escala +15%, chão e zoom

O wall agora usa parâmetros globais dos Padrões: velocidade de ida até 30.000 px/s, tempo grudado e velocidade de descida até 30.000 px/s (0 = automático/tempo da animação). Os tempos por golpe `voo`, `grudado` e `descida` deixam de ser editáveis e usados.

Apresentação global: sprites +15% (`ESCALA_SPRITES=2.737`), chão em Y=475 e resposta de zoom +50%.

# Patch da Engine 0.14.8 — wall em 3 tempos, tempos de queda por animação, Light/Strong, sem Quick Blow Off

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

## Wall (tempos vêm da Forge, no card Wall do golpe)
1. **Voo:** toca `arremessado_parede` (antes `rebatido_parede`) até a parede. `voo` = ticks até a parede (0 = automático).
2. **Grudado:** ao bater, o último sprite do arremesso fica na tela, sem mudar. `grudado` = ticks assim (0 = `config.queda.parede`).
3. **Descida:** depois do grudado, toca `caindo_indefeso` (antes `caindo_imposing`) até o chão. `descida` = ticks da descida (0 = ticks da animação caindo_indefeso).
4. No chão, toca o levantar escolhido na Forge.

## Tempos de queda e levantar por animação
Campo `tempos` no move: `caido`, `acertavel` (caindo_frente, caindo_tras, caindo_rolando, rebatido) e `levantando` (levantando_frente, levantando_costas). Sem o campo, valem os Padrões como antes.

## Nomes
- Golpes: `light_punch`, `light_kick`, `strong_punch`, `strong_kick`. Botões: LP, LK, SP, SK (antes HP, HK). Textos e menus atualizados.
- Quick Blow Off (QB) removido: botão da tela, mapeamento, menu de treino e CPU.
- Arquivos antigos (.ember, personagem.json, configurações) são lidos com os nomes novos (`Formato.migrar_texto`).

## Arquivos mexidos
`engine/nucleo/Personagem.gd`, `engine/formato/Formato.gd`, `EmberForge.gd`, `Pacote.gd`, `engine/config/Config.gd`, `Textos.gd`, `engine/luta/Luta.gd`, `Cpu.gd`, `MenuTreino.gd`, comentários dos editores, testes e fixtures.

# Patch da Engine 0.14.7 — wall termina em levantar; levantar e animação de hit escolhíveis na Forge

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

## Arquivos mexidos
- `engine/nucleo/Personagem.gd`, `engine/formato/Formato.gd`

## Wall
1. Voo até a parede com `rebatido_parede` (ou a animação de hit escolhida na Forge).
2. Ao bater, toca `caindo_imposing` e desce até o chão. A gravidade da descida é calculada para que ele chegue ao chão exatamente no último tick da animação `caindo_imposing`.
3. No chão, sem ficar preso: toca o levantar escolhido na Forge. Sem escolha, o da queda (`levantando_frente`; `levantando_costas` se caiu de costas). `config.queda.parede` não é mais usado pelo wall.

## Campos novos nas propriedades wall, ricochete, queda e no_recovery
- `levantar`: `"frente"` ou `"costas"`. Vale para qualquer golpe de queda, não só o wall.
- `anim_hit`: animação que quem cai faz no lugar da do próprio hit (no wall, é a do voo até a parede; ao bater continua `caindo_imposing`). Vazio = como antes.

# Patch da Engine 0.14.6 — wall em fases: voo, bate, desce, imposing

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

## Arquivos mexidos
- `engine/nucleo/Personagem.gd`

## Como o wall funciona agora
1. **Voo** (`_wall_fase` 0): toca `rebatido_parede` desde o primeiro sprite, nos ticks de cada um. Sobe em direção ao último limite da sala e chega ao ponto mais alto exatamente ao bater. A duração é a da velocidade (`config.queda.parede_vel`) mas nunca menor que os ticks da animação `rebatido_parede` (nem 8). Perto da parede o voo não encurta mais.
2. **Bateu** (`_bater_na_parede`): encosta na parede, para no ar e só então começa a cair, reto, com a gravidade normal. `parar_se colisao parede` vale só a partir daqui. Ricochete volta rebatido ao bater, como antes.
3. **No chão** (fase 2): toca `caindo_imposing` (de joelhos) do primeiro sprite, e fica preso `config.queda.parede` ticks (padrão 150) contados do pouso, depois levanta.
- A altura do voo é `config.queda.parede_alt` (0 = 90 px).
- Sem `caindo_imposing` no personagem, cai no fallback de `caindo_frente`.

# Patch da Engine 0.14.5 — wall e ricochete vão até o limite da sala

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

## Arquivos mexidos
- `engine/nucleo/Personagem.gd`: no acerto com prop `wall`/`ricochete`, o alvo do voo é `LIMITE_ESQ`/`LIMITE_DIR` (±40), não mais a borda visível da câmera; em `_aplicar_fisica`, enquanto `_wall` e caído, o clamp de posição usa só os limites da sala.

## Por quê
Antes o alvo e o clamp usavam `parede_esq/parede_dir`, que são as bordas da câmera (atualizadas todo tick pela Luta). Quem tomava o golpe parava na borda da tela, mesmo com a sala continuando.

# Patch da Engine 0.14.4 — "Repete tudo" e "Solta antes de pousar"

Não foi compilado nem rodado (sem Godot aqui): só revisão manual.

## Arquivos mexidos
- `engine/formato/EmberForge.gd`: campo do move `loop_tudo` (bool) e condição `antes_de_pousar` na lista de condições (`_lista_parar`).
- `engine/nucleo/Personagem.gd`: `_parar_ok` ganhou `antes_de_pousar`; novo `_ticks_para_pousar()`; `_cur_passo` volta ao quadro 1 quando `loop_tudo`.

## Regras
- `loop_tudo: true`: a animação inteira, já com as repetições de dentro (trechos), recomeça do quadro 1 para sempre. Só para quando o estado muda. Antes, um trecho "1 a último, para sempre" por cima de outro trecho não repetia as repetições de dentro.
- Condição `{k: "antes_de_pousar", valor: "N"}`: verdadeira quando faltam N ticks ou menos para tocar o chão (ou já está no chão). Serve em "Ao chegar no fim: Trava" de golpe no ar: o sprite de ataque solta antes de cair "duro" no chão. Pulo com curva usa os ticks que restam da curva; pulo balístico simula a mesma física.

# Patch da Engine — integração com a Forge (deslocamento, sem_bordas, agarrão)

Não foi compilado nem rodado (sem Godot aqui): só revisão manual + conferência de parênteses/colchetes.

## Arquivos mexidos
- `engine/formato/EmberForge.gd`: lê `sem_bordas` e `deslocamentos` (lista de `{k: quadros|ao_acertar|ao_bloquear}`); `_nivelar_pes(..., zero)`.
- `engine/nucleo/Personagem.gd`: `_aplicar_deslocamento()`, `iniciar_recuo(res)`, `throw_rects()`.
- `engine/luta/Luta.gd`: chama `iniciar_recuo` após acerto/bloqueio corpo a corpo; `_resolver_agarrao()`.
- `testes/teste_nucleo.gd`: `_testar_deslocamento_e_bordas()`.

## Regras
- `sem_bordas` presente: `true` = cada quadro desce o próprio espaço transparente (pé no chão); `false` = folha inteira, sem nivelar. Ausente = regra antiga (por nome/tipo).
- `deslocamentos.quadros`: `dist_px` total repartido pelos ticks dos quadros de..ate (positivo = frente), só em golpes, somado à velocidade; paredes valem.
- `ao_acertar` / `ao_bloquear`: quem bateu recua `recuo_px` em `ticks`; só corpo a corpo (não magia, não parry); só enquanto o golpe ainda está rodando.
- Agarrão: throwbox em quadro `active` tocando o corpo (pushbox) do oponente no chão, fora de esquiva/caído/levantando/parry/KO, ignora bloqueio e aplica dano/hit do golpe como acerto normal.

## Esquiva x backdash (corrigido)
- Backdash (duplo toque para trás) usa a animação `backdash` e `config.backdash`. Sem animação `backdash` fica na pose parado (não cai mais em roll/roll_back).
- Esquiva (botão ESQ): frente = `roll`, trás = `roll_back` (fallback `roll`), ambas com `config.roll`.
- Removido o esmaecimento (alfa 0.55) em esquiva/backdash/levantando.
- Backdash NÃO é invulnerável nem atravessa o oponente (`esquivando_invulneravel()`); a esquiva ESQ continua invulnerável. Tempo do backdash = `config.backdash.ticks`; tempo da esquiva (frente e trás) = `config.roll.ticks`.

## Tamanho, pulos
- Tamanho: escala de pixel única para todos os personagens (valor único `Combate.ESCALA_SPRITES` = 2.38 em `engine/nucleo/Combate.gd`; `ESCALA_PIXEL` é só alias). Sem normalizar pela altura do "parado". Pulos, andar, corrida, esquiva, deslocamento e empurrão usam `escala_fisica` (inalterada).
- Pulos pelo analógico (o `input` dos pulos no arquivo não é mais usado): 7/8/9 e soltar = normal, manter = alto; baixo (1/2/3) até 15 ticks antes de subir = sombra baixo (soltar) / sombra alto (manter). "Manter" = ainda segurando cima quando acaba `saida_ticks`. Funciona também sem comandos de golpe no arquivo.

## Engine atualizada (zip 60972d2f)
- Altura -11%: ver "Tamanho" acima.
- Câmera: o limite de distância entre os lutadores agora é do próprio jogo (`Luta._limitar_distancia`): quem se afasta além do que cabe na tela com zoom mínimo é barrado e o oponente NÃO é empurrado. A câmera só acompanha (centro dos dois, zoom nunca mais fechado do que o necessário) e nunca move lutador.
- Direção digital: cada eixo do analógico é -1/0/+1 (`Luta._digital`, limiar 0,5). Sem velocidade "meio termo".
- Pulos pelo analógico (veja acima), `magia_camada`.

- Magia: `magia_inicio_quadro` (quando a camada da magia começa) e `magia_dano_quadro` (quando a hitbox do projétil passa a causar dano) são lidos do .ember. As boxes `proj_hitbox`/`proj_hurtbox` vêm da própria camada (`magia_camada[].boxes`); sem boxes na camada, cai no formato antigo (boxes dos quadros do personagem). Hitbox só machuca a partir do tick `magia_dano`; a hurtbox do projétil não é limitada.

## 0.6.0
Paredes da câmera, deslocamentos, levantar costas/frente, tempos de queda, atualização OTA, compartilhar iOS, abertura e aviso legal.

## 0.7.0
Categorias, grupos, barra, vida do FINAL, zoom, trava de movimento.

## 0.8.0
Menu de treino, corte de áudio, chão/zoom, curva de pulo, Barra de Força, tempo na parede.

## 0.8.1
Corrige também um erro de indentação em Personagem.gd da 0.8.0 (curva do pulo) que impedia o script de carregar.

## 0.8.2
Corrige personagem preso no chão depois do pulo (recovery de pouso duplicado em pulo com trechos).

## 0.9.0
Trecho e fade de áudio; sprites presos aos pontos da curva do pulo; tema claro na Forge

## 0.9.1
Volta ao app sem congelar (áudio silenciado ao sair, importação esperando 0,5 s) e proteção contra laços infinitos.

## 0.9.2
Toque duplo para correr/backdash volta a funcionar quando o movimento de andar tem recovery (fases).

## 0.9.3
O recovery de correr também não segura o toque duplo (dá para correr de novo na hora).

## 0.9.4
Corrida: o toque duplo rápido funciona mesmo quando o andar/correr ainda está em startup/recovery. Backdash e demais regras inalteradas.

## 0.10.0
Pulos de sombra com sprites próprios (um conjunto de sprites por pulo)

## 0.10.1
Botão MENU do treino: toque + mouse emulado não abrem e fecham o menu no mesmo toque.

## 0.11.0
Parede (Wall) com velocidade e altura; começo do núcleo em Rust; Android: seletor e botão voltar; preto AMOLED.

## 0.11.2
- Corrige: personagem do Forge sem nenhum golpe (ex.: só os movimentos básicos) não corria nem dava backdash. `_modo_arquivo` só ligava quando algum golpe tinha input; agora liga sempre que o personagem tem dados do Forge (`definir_forge`).
- Backdash também vale durante o recovery de andar (como a corrida).

## 0.12.0
- Novo: `offset` {x,y} por quadro Move sprite, boxes e magia do quadro.

## 0.12.1
- Treino: soltar o dedo com o menu aberto agora é registrado (o botão ficava "preso" e disparava Soco Fraco/Blow ao reiniciar). Reiniciar limpa os toques e mascara botões do controle já apertados.
- `resetar` agora limpa também o histórico de direções (`_hist`), que ficava dessincronizado do de botões.
- Nova condição de golpe `em_pe` (no solo e não agachado). Desempate entre golpes com o mesmo comando: vence o que exige mais da situação (`_peso_condicoes`), em vez do primeiro da lista.

## 0.12.2
- Corrige o "intervalo entre saltos": ao pousar a engine apagava o tipo do pulo antes de ler o intervalo, que ficava sempre 0. Agora o intervalo do pulo que acabou vale (também após golpe aéreo), e o caminho de pulo sem comandos de golpe também respeita a espera.

## 0.12.3
- Golpe aéreo que termina: o pulo retoma a animação de onde parou (antes recomeçava do quadro 0, a pose de saída, que parecia "parado", e só depois seguia a queda).
- "Chance única" (`uma_tentativa` no move): o golpe só pode ser tentado uma vez enquanto a condição dele valer (no ar, agachado, de pé, no solo). Sem condição de postura, renova ao trocar entre chão e ar.
- Padrões da Forge: `config.barra.ganho_fixo_pct` (padrão 5). Todo golpe que acerta enche essa % da barra, exceto os que já têm barra_enche.

## 0.12.4
- Corrige "Chance única" e outros extras da Forge que nunca chegavam ao golpe: `normalizar_golpe` descartava `uma_tentativa`, `custo_so_acerto`, `barra_enche`, `vida_max`, `grupo` e `zoom`. Agora são preservados. Atenção: `custo_so_acerto`, `barra_enche`, `vida_max` e `zoom` passam a valer de fato (antes eram ignorados).

## 0.13.0
- Pushbox sem teleporte: as bordas laterais do corpo andam no máximo `Combate.PUSH_VEL` (3 px/tick) até a caixa do quadro, em vez de pular de uma vez.
- Empurrão entre os corpos decide quem está de cada lado pela posição dos personagens (antes pelo centro das caixas, que muda por quadro e podia inverter o empurrão = atravessar).
- Pushbox e proxguard não acompanham o "Alinhar quadro" (são caixas do corpo, não do desenho).

## 0.14.0
- CPU do jogador 2, níveis 1 a 5 (`engine/luta/Cpu.gd`). Treino: opção "CPU controla o P2" no menu de pausa, começa **desligada**. Arcade, clássico e história: ligada, no nível de Configurações > Jogo > Nível da CPU (padrão 3, salvo em config). Versus e coop continuam com o 2º jogador humano.
- A CPU aperta botões e comandos de direção dos golpes do próprio personagem (sem custo de barra, sem condições, sem charge). Aprende o estilo do jogador 1 (pulos, golpes baixos/altos, esquivas, defesas, distância) em user://cpu_perfil.json; o nível define quanto usa o aprendizado.

## 0.14.1
- Golpe com "Ao chegar no fim: Trava" no ar agora fica no último quadro até pousar (antes voltava ao pulo no meio do ar). Limite de 10 s.
- CPU: usa todos os golpes do personagem (normais, comandos de direção, charge, golpes no ar, com barra, com condição agachado/de pé, cadeias "depois de" quando acerta), escolhendo pelo alcance medido nas hitboxes; projéteis só de longe; pula para a frente para se aproximar (nível 2+). Respeita chance única, barra e condições como o jogador.
- Mantidas as correções da outra IA já no repositório (função `_lista_texto` duplicada e teste do chão).

## 0.14.2 / 0.14.3 (junto, substitui o PATCH27)
- Trava de sprite ("Ao chegar no fim: Trava"): `trava_solta` = lista de condições/estados que soltam a trava (mesmas condições do "Parar o loop se…" + novo tipo `estado`: pousou, no_ar, agachado, parado). Com a lista, o golpe fica no quadro de trava sem contar o tempo do golpe (não depende de startup/active/recovery) e termina na hora ao soltar. Sem lista: vale o tempo do golpe, como antes. Limite de 10 s.
- Trava de movimento: novo modo "golpe inteiro" (não depende de recovery) e lista `solta` (condições/estados) que solta a trava em qualquer modo; depois de solta não volta a travar no mesmo movimento.

## 0.14.27
- Corrige "vários hits tratados como um só" e as reações por situação que nunca valiam: `Formato.normalizar_golpe` descartava `hits_extra` e `reacoes`. Agora são preservados (teste novo em `_testar_patch62`).

## 0.14.28
- Backdash: `velocidade_px_s` (0 = pela distância e duração) e `altura_px` (arco curto de subida, volta ao chão no fim).
- Estado com `retoma_sprite` (agachado): depois de um golpe sem sair do estado, a animação continua no sprite escolhido, sem repetir a descida.

## 0.14.29
- Ordem de desenho: o personagem que está atacando fica por cima do adversário que não está atacando (antes o P2 sempre ficava por cima).
