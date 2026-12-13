# Adendo 0.11.0 — Android, núcleo em Rust, Wall, tema preto AMOLED

Nada compilado nem rodado no Godot/Swift. O núcleo puro em Rust foi testado aqui (`cargo test`, 6 testes).

## Wall / Ricochete
- Padrões da Forge > "Parede": velocidade até a parede (px/s, 0 = automática), altura do arco (px, 0 = automática), tempo preso (ticks).
- `queda.parede_vel` e `queda.parede_altura` no `.ember`; a engine calcula os ticks do voo = distância / velocidade.

## Rust
- `rust/nucleo` (puro, com testes) e `rust/gdext` (ponte GDExtension, classe `EmberNucleo`).
- `engine/nucleo/Nucleo.gd`: usa o Rust se existir, senão GDScript. Hoje só a curva do pulo passa por ele.
- O workflow do Android compila o Rust (opcional: se falhar, o APK sai igual, sem Rust). O iOS não foi alterado.

## Android
- Seletor de arquivos (explorador do próprio jogo) para importar .ember, imagens e áudios.
- Botão voltar: na luta = MENU; em outras telas volta ao menu; no menu sai.
- Permissões no preset: internet e armazenamento (ler/gravar/todos os arquivos).

## Visual
- Forge: escuro = preto AMOLED com detalhes laranja brasa (sem azul/roxo); engine: fundo preto e botão MENU com borda laranja.
