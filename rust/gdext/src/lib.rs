//! Ponte do núcleo em Rust para o Godot 4.2 (GDExtension).
//! No GDScript: `ClassDB.instantiate("EmberNucleo")`; use `engine/nucleo/Nucleo.gd`, que já cai no GDScript se faltar.

use godot::prelude::*;

struct EmberExt;

#[gdextension]
unsafe impl ExtensionLibrary for EmberExt {}

#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub struct EmberNucleo {
    base: Base<RefCounted>,
}

#[godot_api]
impl EmberNucleo {
    /// Versão do núcleo (para conferir que a biblioteca carregou).
    #[func]
    fn versao(&self) -> GString {
        GString::from("0.1.0")
    }

    /// Curva do pulo. `pts` = [t0, v0, t1, v1, ...]. Mesma conta de `Formato.curva_valor`.
    #[func]
    fn curva_valor(&self, pts: PackedFloat64Array, u: f64) -> f64 {
        ember_nucleo::curva_valor(pts.as_slice(), u)
    }
}
