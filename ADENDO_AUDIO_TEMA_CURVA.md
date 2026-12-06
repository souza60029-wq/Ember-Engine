# Adendo 0.9.0 — trecho/fade de áudio, sprites na curva do pulo, tema claro, abas reorganizadas

Só o que é novo (nada compilado nem rodado: sem Swift e sem Godot neste ambiente).

## Áudio
- Cada som de um quadro tem: `ini_ms` (começa em), `fim_ms` (termina em, 0 = até o fim), `fade_in_ms`, `fade_out_ms`.
- O fade out é sempre no FIM do trecho tocado. Só vale se o valor for maior que 0.
- Engine: `Audio.tocar(..., ajuste)` aplica `play(ini)`, tween de volume e `stop` no `fim`.

## Curva do pulo com sprites
- Cada ponto da curva pode ter um quadro (3º valor em `curva`: `[t, v, quadro]`, 0 = nenhum).
- Exporta `pulos.*.pins = [{t, i}]`. Durante o pulo no ar, o sprite mostrado é o do último ponto passado.
- Enquanto sai do chão (`saida` ticks) aparece o agachado (ou parado); a animação do pulo só começa depois de sair do chão.
- Velocidade não é campo próprio: sai de distância ÷ tempo no ar.

## Forge
- Tema claro/escuro em Padrões > Aparência.
- Aba Tempo: Deslocamento, Trava de movimento, Zoom da câmera (um "+ Adicionar").
- Aba Regras: Nível, Dano, Barra de Força.
- Aba Input: um único "+ Adicionar" (Propriedade…, Quick, Encadeado).
- Corrigido lixo de código antigo em `curvaValor` (Padroes.swift) que impediria compilar.
