# Adendo 0.8.1 (só o que é novo)

> Nada foi compilado nem executado (sem Xcode e sem Godot aqui). Conferido à mão; testes novos em `_testar_recovery_curva_desloc`, ainda sem rodar.

**Correção importante:** na 0.8.0 a linha `_pulo_curva = []` entrou com indentação errada em 2 lugares de `Personagem.gd` (decolagem e pouso), o que quebraria o carregamento do script. Está corrigido neste patch. Suba o `Personagem.gd` novo.

## Recovery e trava
- **Pouso com recovery:** os quadros marcados `recovery` no fim do move do pulo agora tocam no chão, depois de aterrissar, e durante eles nada pode ser feito (pular, golpear, esquivar, andar). O tempo no ar passa a usar só os quadros antes do recovery. Segurar o analógico para cima não faz pular de novo até acabar.
- **Recovery de movimento com fases** (ex.: soltar o analógico no meio de um andar/correr): enquanto toca, não entra pulo, esquiva, corrida nem andar. Um golpe apertado nessa hora fica na fila e sai quando o recovery acaba.
- **Trava de movimento:** agora trava de verdade: sem andar, correr, pular, esquivar ou golpear (só Quick e os golpes de "quebra" passam), e a animação do move fica até a regra acabar. Só o bloco Deslocamento mexe no personagem.

## Deslocamento Y
Bloco Deslocamento (nos quadros) ganhou "Distância Y total (px)": + sobe, − desce, repartida pelos ticks dos quadros. Fora dos quadros o personagem volta ao chão; para subir e descer use dois deslocamentos. `.ember`: `dist_y_px`.

## Curva
A interpolação não faz mais "barriga" em cada ponto: a curva passa pelos pontos e só fica plana no topo/fundo de uma montanha (cúbica monótona, igual na Forge e na engine). Vale para o pulo e para o zoom.

## Corrida
Soltar e apertar de novo durante/depois de correr não deixa mais a animação travada no último quadro (a animação recomeça).

## Importar
- O botão Importar do menu abre direto o seletor de arquivos (sem tela intermediária).
- Ao escolher um .ember, ou ao receber um pelo Compartilhar da Forge, aparece a tela "Adicionar novo personagem?" com nome e sprite parado. Se o nome já existe: "Substituir o atual pelo novo" ou "Adicionar como novo personagem" (pede outro nome; não aceita nome repetido). Os dois bonecos de treino não podem ser substituídos.
