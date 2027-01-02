//! Contas puras do motor Ember (sem Godot). A ponte fica em `rust/gdext`.

/// Curva do pulo: pontos (t, v) com t crescente, empacotados como [t0, v0, t1, v1, ...].
/// Interpolação de Hermite com inclinações monótonas (média harmônica), igual a `Formato.curva_valor`
/// do GDScript: sem passar do valor dos pontos e sem "barriga" entre eles.
pub fn curva_valor(pts: &[f64], u: f64) -> f64 {
    let n = pts.len() / 2;
    if n == 0 {
        return 0.0;
    }
    let t = |i: usize| pts[i * 2];
    let v = |i: usize| pts[i * 2 + 1];
    if u <= t(0) {
        return v(0);
    }
    for i in 1..n {
        let t1 = t(i);
        if u <= t1 {
            let t0 = t(i - 1);
            let h = t1 - t0;
            if h <= 0.00001 {
                return v(i);
            }
            let k = ((u - t0) / h).clamp(0.0, 1.0);
            let (y0, y1) = (v(i - 1), v(i));
            let m0 = inclinacao(pts, i - 1) * h;
            let m1 = inclinacao(pts, i) * h;
            let k2 = k * k;
            let k3 = k2 * k;
            return (2.0 * k3 - 3.0 * k2 + 1.0) * y0
                + (k3 - 2.0 * k2 + k) * m0
                + (-2.0 * k3 + 3.0 * k2) * y1
                + (k3 - k2) * m1;
        }
    }
    v(n - 1)
}

fn inclinacao(pts: &[f64], i: usize) -> f64 {
    let n = pts.len() / 2;
    let t = |j: usize| pts[j * 2];
    let v = |j: usize| pts[j * 2 + 1];
    let d_ant = if i > 0 {
        let h = t(i) - t(i - 1);
        Some(if h > 0.00001 { (v(i) - v(i - 1)) / h } else { 0.0 })
    } else {
        None
    };
    let d_prox = if i + 1 < n {
        let h = t(i + 1) - t(i);
        Some(if h > 0.00001 { (v(i + 1) - v(i)) / h } else { 0.0 })
    } else {
        None
    };
    match (d_ant, d_prox) {
        (None, Some(p)) => p,
        (Some(a), None) => a,
        (Some(a), Some(p)) => {
            if a * p <= 0.0 {
                0.0
            } else {
                2.0 * a * p / (a + p)
            }
        }
        (None, None) => 0.0,
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    const ARCO: [f64; 6] = [0.0, 0.0, 0.5, 1.0, 1.0, 0.0];

    #[test]
    fn vazio_e_extremos() {
        assert_eq!(curva_valor(&[], 0.3), 0.0);
        assert_eq!(curva_valor(&ARCO, -1.0), 0.0);
        assert_eq!(curva_valor(&ARCO, 2.0), 0.0);
    }

    #[test]
    fn passa_pelos_pontos() {
        assert!((curva_valor(&ARCO, 0.0)).abs() < 1e-9);
        assert!((curva_valor(&ARCO, 0.5) - 1.0).abs() < 1e-9);
        assert!((curva_valor(&ARCO, 1.0)).abs() < 1e-9);
    }

    #[test]
    fn arco_simetrico() {
        for i in 0..=20 {
            let u = i as f64 / 20.0;
            let a = curva_valor(&ARCO, u);
            let b = curva_valor(&ARCO, 1.0 - u);
            assert!((a - b).abs() < 1e-9, "u={u}: {a} != {b}");
        }
    }

    #[test]
    fn nao_passa_do_topo() {
        for i in 0..=200 {
            let v = curva_valor(&ARCO, i as f64 / 200.0);
            assert!(v >= -1e-9 && v <= 1.0 + 1e-9, "valor fora: {v}");
        }
    }

    #[test]
    fn montanha_estreita_sobe_mais_rapido() {
        let larga = [0.0, 0.0, 0.5, 1.0, 1.0, 0.0];
        let estreita = [0.0, 0.0, 0.2, 1.0, 1.0, 0.0];
        assert!(curva_valor(&estreita, 0.1) > curva_valor(&larga, 0.1));
    }

    #[test]
    fn dois_pontos_e_reta() {
        let reta = [0.0, 0.0, 1.0, 1.0];
        assert!((curva_valor(&reta, 0.25) - 0.25).abs() < 1e-9);
    }
}
