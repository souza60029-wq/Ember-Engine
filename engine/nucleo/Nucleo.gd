extends RefCounted

const Formato = preload("res://engine/formato/Formato.gd")
# Ponte para o núcleo em Rust (classe EmberNucleo, vinda da GDExtension em rust/gdext).
# Se a extensão não foi carregada (iOS, editor, teste, build sem Rust), tudo cai no GDScript de sempre.

static var _rust: Object = null
static var _tentou: bool = false
static var _ult: Array = []
static var _pack: PackedFloat64Array = PackedFloat64Array()


static func rust() -> Object:
	if not _tentou:
		_tentou = true
		if ClassDB.class_exists("EmberNucleo"):
			_rust = ClassDB.instantiate("EmberNucleo")
	return _rust


static func ativo() -> bool:
	return rust() != null


static func versao() -> String:
	var r: Object = rust()
	return str(r.call("versao")) if r != null else "gdscript"


# Curva do pulo ([[t, v], ...], u de 0 a 1). Empacota a curva uma vez por pulo (a mesma Array vem a cada tick).
static func curva_valor(curva: Array, u: float) -> float:
	var r: Object = rust()
	if r == null or curva.size() < 2:
		return Formato.curva_valor(curva, u)
	if not is_same(curva, _ult):
		_ult = curva
		_pack = PackedFloat64Array()
		for p in curva:
			_pack.append(float(p[0]))
			_pack.append(float(p[1]))
	return float(r.call("curva_valor", _pack, u))
