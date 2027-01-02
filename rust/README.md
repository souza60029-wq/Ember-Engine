# Núcleo em Rust (começo)

Duas peças:

- `nucleo/` — lógica pura, sem dependências. É a versão em Rust das contas do motor. Tem testes: `cd rust/nucleo && cargo test`.
- `gdext/` — a ponte para o Godot (GDExtension, crate `godot`). Expõe a classe `EmberNucleo`.

Hoje o Rust faz uma coisa: a curva do pulo (Hermite monótona, a mesma de `Formato.curva_valor`).
O jogo **continua funcionando sem o Rust**: `engine/nucleo/Nucleo.gd` usa a classe se ela existir e,
senão, cai no GDScript.

O workflow do Android compila o `gdext` e liga o `ember.gdextension.modelo` (copiado para a raiz só no CI).
O do iOS não mexe em nada disso (o GDExtension no iOS ainda não está ligado).
