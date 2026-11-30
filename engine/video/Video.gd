extends Node

# Opções de vídeo (autoload "Video"):
#  - Filtro de resolução dos sprites: "nitido" (sharp bilinear, padrão), "suave" (bilinear) ou "nenhum" (pixel cru).
#  - Anti-serrilhado: FXAA em cima da tela inteira (liga e desliga em Configurações > Vídeo).
# As telas com personagens (Luta, Seleção) chamam Video.aplicar(self) no _ready e ficam ligadas a mudou.

signal mudou

const SHADER_NITIDO := "res://engine/video/nitido.gdshader"
const SHADER_FXAA := "res://engine/video/fxaa.gdshader"

var _mat_nitido: ShaderMaterial = null
var _fxaa: ColorRect = null
var _camada: CanvasLayer = null


func _ready() -> void:
	_camada = CanvasLayer.new()
	_camada.layer = 120
	add_child(_camada)
	var sh: Shader = load(SHADER_FXAA) as Shader
	if sh != null:
		_fxaa = ColorRect.new()
		_fxaa.size = Vector2(960.0, 540.0)
		_fxaa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = sh
		_fxaa.material = m
		_camada.add_child(_fxaa)
	var sn: Shader = load(SHADER_NITIDO) as Shader
	if sn != null:
		_mat_nitido = ShaderMaterial.new()
		_mat_nitido.shader = sn
	get_node("/root/Config").video_mudou.connect(_atualizar)
	_atualizar()


func _atualizar() -> void:
	if _fxaa != null:
		_fxaa.visible = bool(get_node("/root/Config").aa_video)
	mudou.emit()


# Liga o filtro escolhido num nó de desenho (material e filtro de textura).
func aplicar(no: CanvasItem) -> void:
	var f: String = str(get_node("/root/Config").filtro_video)
	if f == "nitido" and _mat_nitido != null:
		no.material = _mat_nitido
		no.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif f == "suave":
		no.material = null
		no.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		no.material = null
		no.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
