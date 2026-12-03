# Adendo — queda, paredes da câmera, deslocamentos, atualização OTA (só o que é novo)

## Combate
- **Paredes = bordas visíveis da câmera** (`Personagem.parede_esq/parede_dir`, atualizadas pela `Luta._definir_paredes()` todo tick, limitadas ao cenário). `na_parede()` vale para `parar_se colisao parede`, wall/ricochete, blow off. O personagem é preso nelas em `_aplicar_fisica`. Blow off/wall miram 40 px além da parede para garantir o contato mesmo com a câmera andando.
- **Deslocamento** (`desloc.quadros`) agora vale em QUALQUER animação (andar, pular, cair, levantar, esquiva, reações), via `_deslocar_animacao()` (move `pos.x`); em golpes continua como antes (+ recuo ao acertar/bloquear).
- **Hit** (`dx/dy/tempo_ticks`): `Formato._hit({})` agora devolve `{}` (antes vinha com valores padrão que mascaravam o knockback padrão).
- **Levantar**: `levantando_costas` quando caiu de costas (`queda: tras`), `levantando_frente` caso contrário, com fallback entre os dois. Fallbacks novos: `caindo_tras/rolando/imposing/rebatido*` → `caindo_frente`; `hit_overhead/low` → `hit_mid`.
- **Config padrão `config.queda`** `{caido_ticks, levantando_ticks, acertavel_ticks}`: tempo caído, tempo levantando (imune) e janela, desde o início da queda, em que ainda pode ser acertado no chão. Sem o bloco, valem as constantes antigas.

## Forge
- Engrenagem → card "Queda e levantar" (3 valores). UTI exportado `forge.for.ember.character` para o compartilhar do iOS.

## Engine / distribuição
- Autoload `Atualizador` (OTA por GitHub, `versao.json`), sem sobrescrever arquivos que o fork modificou; aviso de risco no pop-up. Preencher `repositorio` em `versao.json`.
- Recebimento de `.ember` pelo "Abrir com" do iOS (`ios/EmberSeletor.m` → `Documents/recebidos_ember`).
- Logo da Godot removido; abertura com `fundo.png` + `logo.png`; aviso legal redesenhado.
