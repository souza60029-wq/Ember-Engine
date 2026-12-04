# Adendo 0.8.0 (só o que é novo)

> Nada disto foi compilado nem executado (sem Xcode e sem Godot aqui). Conferido à mão e por balanceamento de parênteses; os testes novos estão em `testes/teste_nucleo.gd` (`_testar_update_treino`) mas ainda não rodaram.

## Onde mudar chão e zoom (engine/nucleo/Combate.gd)
- `CHAO_Y` = altura do chão. Maior = personagens mais embaixo (540 = borda). Era 498, agora **528**.
- `ZOOM_MAX` = o mais perto que a câmera chega quando a Forge não mexe no zoom (distância padrão). Menor = mais longe (1.0 = tela inteira). Era 1.3, agora **1.12**.
- `CAM_ALT_K` = quanto o zoom abre quando alguém pula (0 desliga).

## Câmera e pulo
`Luta._zoom_alvo(dist, alt)`: a altura do mais alto dos dois abre o zoom um pouco, sempre enquadrando os dois. O zoom nunca fica abaixo de `ZOOM_MIN` (o cenário tem exatamente 540 de altura).

## Zoom out
Só desfaz zoom in: sem intensidade própria (remove tudo, seguindo a curva).

## Áudio (Forge → engine)
Cada som do quadro tem "Corta": Não corta / Todos / Específico (escolhe um som da biblioteca) / Este mesmo (reinicia o mesmo som). `.ember`: `corta` (`nao|todos|especifico|este`) e `corta_id`. Engine: `Audio.tocar(..., corta, corta_arq)` e `Audio.cortar_efeitos(caminho)`.

## Preso na parede
Padrões > "Queda e levantar" > "Preso na parede (ticks)" (padrão 150). `.ember`: `config.queda.parede_ticks`.

## Curva do pulo
Padrões > cada pulo > "Curva própria": altura (0 a 1 da altura máxima) ao longo do tempo no ar. `.ember`: `pulos.<tipo>.curva: [[t, v], ...]`. Sem curva = parábola da física (como antes). Pancada no ar cancela a curva.

## Barra de Força
Antes "barra de especial". Cada golpe: "Gasta da barra" ou "Enche a barra" + valor (%) + "sempre / só se acertar". `.ember`: `barra_enche` (bool); o valor continua em `custo_barra_pct`. Golpe que enche não exige barra para sair.

## Menu de treino (engine/luta/MenuTreino.gd)
Botão MENU no treino abre/fecha o menu de pausa (L1/R1 ou toque trocam de página; toque numa opção troca o valor, esquerda volta, direita avança). A luta fica parada enquanto aberto.
- Página 1: Reiniciar; Ação do P2 (pular, agachar, esquivar, andar frente/trás — repete sempre); Golpe do P2 (LP, LK, HP, HK, BO, QP, QK, QB) a cada intervalo (1 a 5 s, padrão 2,5 s); Defesa; Contra-ataque (Guard Cancel); Recuperação.
- Página 2: Exibição do HUD; Dados principais; Dados de ataque; Barra de vida J1/J2 (recuperação automática); Barra de força J1/J2 (normal / recuperação / infinita).
- Botões: Restaurar padrão, Lista de comandos (movelist do P1), Sair do treino, Continuar.
- Não feitos: Config. de botões e Seleção de membros. Os ajustes não são salvos em arquivo.
