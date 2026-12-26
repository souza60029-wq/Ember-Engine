extends RefCounted

const EmberForge = preload("res://engine/formato/EmberForge.gd")

# Backup de personagem (BEP1). Um único texto com o personagem inteiro:
# JSON + todos os arquivos de mídia, cada conteúdo guardado uma só vez (SHA-256),
# comprimido com GZIP e convertido para Base64 uma única vez no fim.
# Conteúdo interno: [u32 tam_cabeçalho][cabeçalho JSON][dados dos arquivos]
# Texto final: "BEP1:" + base64([u32 tam_original] + gzip(conteúdo interno))

const Formato = preload("res://engine/formato/Formato.gd")

const PREFIXO := "BEP1:"
const EXTENSOES_MIDIA := ["png", "jpg", "jpeg", "webp", "ogg", "mp3", "wav"]
const AVISO_TAMANHO := 3000000
const RAIZES := ["res://personagens/", "user://personagens/"]
const EXTENSAO_ARQUIVO := "ember"
const PASTA_EXPORTADOS := "user://exportados/"


# personagem: dicionário do personagem como está no editor.
# pasta_midia: pasta onde estão os arquivos (ex.: "user://personagens/boneco_treino_1/").
static func exportar(personagem: Dictionary, pasta_midia: String) -> Dictionary:
	var norm: Dictionary = Formato.normalizar(personagem)
	if not norm["ok"]:
		return {"ok": false, "erro": str(norm["erro"]), "texto": "", "aviso": ""}
	var dados: Dictionary = norm["personagem"]

	var caminhos: Array[String] = []
	_listar(pasta_midia, "", caminhos)

	var blobs: Array = []
	var vistos := {}
	var dados_blobs := PackedByteArray()
	var arquivos := {}
	for rel in caminhos:
		var bytes := FileAccess.get_file_as_bytes(pasta_midia + rel)
		if bytes.is_empty():
			continue
		var h := _sha256(bytes)
		arquivos[rel] = h
		if not vistos.has(h):
			vistos[h] = true
			blobs.append({
				"hash": h,
				"ext": rel.get_extension().to_lower(),
				"tam": bytes.size(),
				"offset": dados_blobs.size(),
			})
			dados_blobs.append_array(bytes)

	var cab := JSON.stringify({
		"formato": Formato.VERSAO,
		"personagem": dados,
		"arquivos": arquivos,
		"blobs": blobs,
	}).to_utf8_buffer()

	var conteudo := PackedByteArray()
	conteudo.resize(4)
	conteudo.encode_u32(0, cab.size())
	conteudo.append_array(cab)
	conteudo.append_array(dados_blobs)

	var payload := PackedByteArray()
	payload.resize(4)
	payload.encode_u32(0, conteudo.size())
	payload.append_array(conteudo.compress(FileAccess.COMPRESSION_GZIP))

	var texto := PREFIXO + Marshalls.raw_to_base64(payload)
	var aviso := ""
	if texto.length() > AVISO_TAMANHO:
		aviso = "Backup grande (%d KB). Se a área de transferência recusar, vamos exportar por arquivo." % (texto.length() / 1024)
	return {"ok": true, "erro": "", "texto": texto, "aviso": aviso}


# Lê o texto do backup sem gravar nada. Usado pelo importar e pelos testes.
# Exporta TUDO do personagem (dados, sprites, sons e artes) para um arquivo .ember, comprimido (zip).
# Fica em user://exportados/ (no iPhone: Arquivos > No meu iPhone > Ember > exportados).
static func exportar_arquivo(personagem: Dictionary, pasta_midia: String) -> Dictionary:
	var norm: Dictionary = Formato.normalizar(personagem)
	if not norm["ok"]:
		return _falha(str(norm["erro"]))
	var p: Dictionary = norm["personagem"]
	DirAccess.make_dir_recursive_absolute(PASTA_EXPORTADOS)
	var destino: String = PASTA_EXPORTADOS + str(p["id"]) + "." + EXTENSAO_ARQUIVO
	var zip := ZIPPacker.new()
	if zip.open(destino) != OK:
		return _falha("Nao consegui criar " + destino)
	var manifesto := {"formato": "ember-personagem", "versao": 1, "id": str(p["id"]), "nome": str(p["nome"])}
	zip.start_file("ember.json")
	zip.write_file(JSON.stringify(manifesto).to_utf8_buffer())
	zip.close_file()
	zip.start_file("personagem.json")
	zip.write_file(JSON.stringify(p, "\t").to_utf8_buffer())
	zip.close_file()
	var n: int = 0
	if pasta_midia != "":
		var arquivos: Array[String] = []
		_listar(pasta_midia, "", arquivos)
		for rel in arquivos:
			var bytes: PackedByteArray = FileAccess.get_file_as_bytes(pasta_midia + rel)
			if bytes.is_empty():
				continue
			zip.start_file(rel)
			zip.write_file(bytes)
			zip.close_file()
			n += 1
	zip.close()
	return {"ok": true, "caminho": destino, "arquivos": n, "erro": ""}


# Importa um arquivo .ember: cria o personagem em user://personagens/<id>/ (id repetido vira _2, _3...).
# Arquivo .ember do Ember Forge: é um JSON (começa com "{"), não um zip.
static func _parece_json(caminho: String) -> bool:
	var f := FileAccess.open(caminho, FileAccess.READ)
	if f == null:
		return false
	var cab: PackedByteArray = f.get_buffer(64)
	f.close()
	for b in cab:
		if b == 0x20 or b == 0x0A or b == 0x0D or b == 0x09 or b == 0xEF or b == 0xBB or b == 0xBF:
			continue
		return b == 0x7B
	return false


# Prévia de um .ember sem importar: {ok, nome, textura (Texture2D do sprite parado ou null), erro}.
static func previa(caminho: String) -> Dictionary:
	if not _parece_json(caminho):
		var zip := ZIPReader.new()
		if zip.open(caminho) != OK or not zip.get_files().has("personagem.json"):
			return {"ok": false, "nome": "", "textura": null, "erro": "Arquivo inválido."}
		var d: Variant = JSON.parse_string(zip.read_file("personagem.json").get_string_from_utf8())
		zip.close()
		var n: String = str((d as Dictionary).get("nome", "Personagem")) if typeof(d) == TYPE_DICTIONARY else "Personagem"
		return {"ok": true, "nome": n, "textura": null, "erro": ""}
	var texto: String = FileAccess.get_file_as_string(caminho)
	if not EmberForge.eh_forge(texto):
		return {"ok": false, "nome": "", "textura": null, "erro": "Esse arquivo .ember não é do Ember Forge."}
	var bruto: Variant = JSON.parse_string(Formato.migrar_texto(texto))
	if typeof(bruto) != TYPE_DICTIONARY:
		return {"ok": false, "nome": "", "textura": null, "erro": "O arquivo .ember não é um JSON válido."}
	var raiz: Dictionary = bruto
	var nome: String = str(raiz.get("nome", "Sem nome")).strip_edges().left(40)
	var tex: Texture2D = null
	var moves: Variant = raiz.get("moves", {})
	var sprites: Variant = raiz.get("sprites", {})
	if typeof(moves) == TYPE_DICTIONARY and typeof(sprites) == TYPE_DICTIONARY:
		var mv: Variant = (moves as Dictionary).get("parado", null)
		var frs: Variant = (mv as Dictionary).get("frames", []) if typeof(mv) == TYPE_DICTIONARY else []
		if typeof(frs) == TYPE_ARRAY and not (frs as Array).is_empty() and typeof(frs[0]) == TYPE_DICTIONARY:
			var cam: Variant = (frs[0] as Dictionary).get("camadas", {})
			var pers: Variant = (cam as Dictionary).get("personagem", {}) if typeof(cam) == TYPE_DICTIONARY else {}
			var sid: String = str((pers as Dictionary).get("sprite", "")) if typeof(pers) == TYPE_DICTIONARY else ""
			var info: Variant = (sprites as Dictionary).get(sid, null)
			if typeof(info) == TYPE_DICTIONARY:
				var png: String = str((info as Dictionary).get("png", ""))
				var v: int = png.find(",")
				if v >= 0:
					png = png.substr(v + 1)
				var img := Image.new()
				var bytes: PackedByteArray = Marshalls.base64_to_raw(png)
				if not bytes.is_empty() and img.load_png_from_buffer(bytes) == OK:
					tex = ImageTexture.create_from_image(img)
	return {"ok": true, "nome": nome, "textura": tex, "erro": ""}


# opcoes: {id: força este id (substituir um personagem), nome: troca o nome (adicionar como novo)}.
static func _importar_forge(caminho: String, opcoes: Dictionary = {}) -> Dictionary:
	var texto: String = FileAccess.get_file_as_string(caminho)
	if not EmberForge.eh_forge(texto):
		return _falha("Esse arquivo .ember não é do Ember Forge.")
	var bruto: Variant = JSON.parse_string(Formato.migrar_texto(texto))
	if typeof(bruto) == TYPE_DICTIONARY and str(opcoes.get("nome", "")) != "":
		(bruto as Dictionary)["nome"] = str(opcoes["nome"])
		texto = JSON.stringify(bruto)
	var nome: String = str((bruto as Dictionary).get("nome", "personagem")) if typeof(bruto) == TYPE_DICTIONARY else "personagem"
	var id: String = str(opcoes["id"]) if str(opcoes.get("id", "")) != "" else id_livre(Formato.sanitizar_id(nome))
	var pasta: String = "user://personagens/" + id + "/"
	DirAccess.make_dir_recursive_absolute(pasta)
	var r: Dictionary = EmberForge.importar_texto(texto, pasta)
	if not bool(r["ok"]):
		return _falha(str(r["erro"]))
	var dados: Dictionary = r["personagem"]
	dados["id"] = id
	var norm: Dictionary = Formato.normalizar(dados)
	if not bool(norm["ok"]):
		return _falha(str(norm["erro"]))
	var p: Dictionary = norm["personagem"]
	var j := FileAccess.open(pasta + "personagem.json", FileAccess.WRITE)
	if j == null:
		return _falha("Nao consegui gravar o personagem neste aparelho.")
	j.store_string(JSON.stringify(p, "\t"))
	j.close()
	return {"ok": true, "id": id, "personagem": p, "pasta": pasta, "erro": ""}


static func importar_arquivo(caminho: String, opcoes: Dictionary = {}) -> Dictionary:
	if _parece_json(caminho):
		return _importar_forge(caminho, opcoes)
	var zip := ZIPReader.new()
	if zip.open(caminho) != OK:
		return _falha("Arquivo invalido.")
	var arquivos: PackedStringArray = zip.get_files()
	if not arquivos.has("personagem.json"):
		zip.close()
		return _falha("Esse arquivo nao tem um personagem.")
	var bruto: Variant = JSON.parse_string(Formato.migrar_texto(zip.read_file("personagem.json").get_string_from_utf8()))
	if typeof(bruto) != TYPE_DICTIONARY:
		zip.close()
		return _falha("Dados do personagem invalidos.")
	var norm: Dictionary = Formato.normalizar(bruto)
	if not norm["ok"]:
		zip.close()
		return _falha(str(norm["erro"]))
	var p: Dictionary = norm["personagem"]
	if str(opcoes.get("nome", "")) != "":
		p["nome"] = str(opcoes["nome"])
	var id: String = str(opcoes["id"]) if str(opcoes.get("id", "")) != "" else id_livre(str(p["id"]))
	p["id"] = id
	var pasta: String = "user://personagens/" + id + "/"
	DirAccess.make_dir_recursive_absolute(pasta)
	for nome in arquivos:
		var n: String = str(nome)
		if n.ends_with("/") or n.contains("..") or n.begins_with("/") or not (n.get_extension().to_lower() in EXTENSOES_MIDIA):
			continue
		DirAccess.make_dir_recursive_absolute((pasta + n).get_base_dir())
		var f := FileAccess.open(pasta + n, FileAccess.WRITE)
		if f != null:
			f.store_buffer(zip.read_file(n))
			f.close()
	zip.close()
	var j := FileAccess.open(pasta + "personagem.json", FileAccess.WRITE)
	if j == null:
		return _falha("Nao consegui gravar o personagem neste aparelho.")
	j.store_string(JSON.stringify(p, "\t"))
	j.close()
	return {"ok": true, "id": id, "personagem": p, "pasta": pasta, "erro": ""}


static func ler_indice(texto: String) -> Dictionary:
	var t := texto.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "").replace("\t", "")
	if not t.begins_with(PREFIXO):
		return _falha("Esse texto não é um backup de personagem.")
	var payload := Marshalls.base64_to_raw(t.substr(PREFIXO.length()))
	if payload.size() < 5:
		return _falha("Backup incompleto.")
	var tam := payload.decode_u32(0)
	var conteudo := payload.slice(4, payload.size()).decompress(tam, FileAccess.COMPRESSION_GZIP)
	if conteudo.size() != tam or conteudo.size() < 4:
		return _falha("Não consegui descomprimir o backup.")
	var tam_cab := conteudo.decode_u32(0)
	if 4 + tam_cab > conteudo.size():
		return _falha("Backup corrompido.")
	var cab := conteudo.slice(4, 4 + tam_cab).get_string_from_utf8()
	var indice = JSON.parse_string(cab)
	if typeof(indice) != TYPE_DICTIONARY:
		return _falha("Backup corrompido (índice).")
	return {"ok": true, "erro": "", "indice": indice, "conteudo": conteudo, "inicio": 4 + tam_cab}


# Grava o personagem do backup em user://personagens/<id>/.
# Se o ID já existir (em res:// ou user://), usa id_2, id_3...
static func importar(texto: String) -> Dictionary:
	var lido: Dictionary = ler_indice(texto)
	if not lido["ok"]:
		return lido
	var indice: Dictionary = lido["indice"]
	var conteudo: PackedByteArray = lido["conteudo"]
	var inicio: int = lido["inicio"]

	if typeof(indice.get("personagem")) != TYPE_DICTIONARY \
			or typeof(indice.get("blobs")) != TYPE_ARRAY \
			or typeof(indice.get("arquivos")) != TYPE_DICTIONARY:
		return _falha("Backup incompleto.")

	var norm: Dictionary = Formato.normalizar(indice["personagem"])
	if not norm["ok"]:
		return _falha(str(norm["erro"]))
	var p: Dictionary = norm["personagem"]
	var id := id_livre(str(p["id"]))
	p["id"] = id
	var pasta := "user://personagens/" + id + "/"
	DirAccess.make_dir_recursive_absolute(pasta)

	var arquivos: Dictionary = indice["arquivos"]
	var blobs: Array = indice["blobs"]
	for rel in arquivos.keys():
		var nome := str(rel)
		if nome.begins_with("/") or nome.contains(".."):
			continue
		var h := str(arquivos[rel])
		var blob := _achar_blob(blobs, h)
		if blob.is_empty():
			continue
		var ini := inicio + int(blob["offset"])
		var bytes := conteudo.slice(ini, ini + int(blob["tam"]))
		if _sha256(bytes) != h:
			return _falha("Arquivo corrompido no backup: " + nome)
		DirAccess.make_dir_recursive_absolute(pasta + nome.get_base_dir())
		var f := FileAccess.open(pasta + nome, FileAccess.WRITE)
		if f == null:
			return _falha("Não consegui gravar " + nome)
		f.store_buffer(bytes)
		f.close()

	var fj := FileAccess.open(pasta + "personagem.json", FileAccess.WRITE)
	if fj == null:
		return _falha("Não consegui gravar o personagem neste aparelho.")
	fj.store_string(JSON.stringify(p, "\t"))
	fj.close()

	return {"ok": true, "erro": "", "id": id, "pasta": pasta, "personagem": p}


# Primeiro ID livre: base, base_2, base_3...
static func id_livre(base: String) -> String:
	var id := base
	var n := 2
	while _id_ocupado(id):
		id = base + "_" + str(n)
		n += 1
	return id


static func _id_ocupado(id: String) -> bool:
	for raiz in RAIZES:
		if FileAccess.file_exists(raiz + id + "/personagem.json"):
			return true
	return false


static func _listar(base: String, rel: String, saida: Array[String]) -> void:
	var dir := DirAccess.open(base + rel)
	if dir == null:
		return
	for nome in dir.get_files():
		if nome.get_extension().to_lower() in EXTENSOES_MIDIA:
			saida.append(rel + nome)
	for pasta in dir.get_directories():
		_listar(base, rel + pasta + "/", saida)


static func _achar_blob(blobs: Array, h: String) -> Dictionary:
	for b in blobs:
		if typeof(b) == TYPE_DICTIONARY and b.get("hash", "") == h:
			return b
	return {}


static func _sha256(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


static func _falha(msg: String) -> Dictionary:
	return {"ok": false, "erro": msg}