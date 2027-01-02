# Ember (a engine)

**Ember** é uma engine 2D de jogos de luta feita em **Godot 4.2** (GDScript), para Android, iOS e desktop. Ela roda a 60 ticks por segundo e cuida do que acontece *durante a luta*: física, combate, estados do personagem, menus, seleção e som.

A Ember **não é onde você cria personagens**. Ela lê personagens prontos. A ferramenta de criação é a **Ember Forge** (app iOS), que exporta arquivos `.ember`.

## Divisão de trabalho

| Quem | Faz |
|---|---|
| **Ember Forge** | Desenho/organização dos sprites, caixas (hurt, hit, push, throw), tempos, comandos (inputs), dano em %, loops, sons, movelist, padrões de corrida/backdash/pulos. Exporta `.ember`. |
| **Ember (engine)** | Lê o `.ember` e **executa**: movimento, física, colisão, custo/ganho de barras, buffer de comandos, reações. Não decide o que cada golpe é: isso vem do arquivo. |

## O que ela entende do `.ember` (formato 2)

- Moves com quadros, camadas, caixas por quadro, fases (startup/active/recovery), trechos repetidos e ida e volta, `parar_se`, `nao_quebra`, `proximo`.
- Comandos: sequências, botões, janelas, golpes **charge** (segurar e soltar), versão fraca/forte, categorias e movelist.
- **Corrida** e **backdash** por duplo toque (janelas e velocidades vêm de `config`), andar, esquiva (`roll` para frente, `roll_back` para trás).
- **Pulos**: normal, alto, sombra baixo e sombra alto (altura, tempo no ar, deslocamento e tempo de saída vêm do arquivo). O analógico decide: 7/8/9 e soltar = normal; manter = alto; baixo (1/2/3) antes de subir = sombra (soltar = baixo, manter = alto).
- **Deslocamento** por golpe (andar durante quadros; recuo ao acertar/bloquear), **bordas transparentes** por golpe (`sem_bordas`) e **agarrão** (throwbox).
- Dano em % da vida, props, hit, quick, sons por quadro.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `engine/nucleo/` | `Personagem.gd` (máquina de estados), `Combate.gd` (constantes) |
| `engine/luta/` | `Luta.gd`: tela de luta, colisão, acerto, agarrão, desenho |
| `engine/formato/` | `EmberForge.gd` (importa `.ember`), `Formato.gd` |
| `engine/menu`, `selecao`, `sons`... | Menus, seleção de personagens, áudio |
| `testes/` | Testes automáticos |

## Como começar

1. Abra no Godot 4.2+ (cena principal: `engine/inicio/Abertura.tscn`).
2. Exporte seu personagem pela Forge e importe o `.ember` na engine.
3. Todos os personagens usam a mesma escala de pixel (`Combate.ESCALA_PIXEL`): o tamanho de cada um vem da altura em px dos sprites. O tamanho global é UM número: `Combate.ESCALA_SPRITES` em `engine/nucleo/Combate.gd` (multiplica todo px de sprite importado da Forge; só desenho e boxes; pulo, velocidades e distâncias não mudam).

## Testes

```
godot --headless --script testes/teste_nucleo.gd
godot --headless --script testes/teste_pacote.gd
```

Documentação do formato: `EMBER_FORMAT.md` e `MECANICAS_ENGINE.md` (na Forge).
