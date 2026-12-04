extends RefCounted

# Personagens .ember enviados de fora para o app (Compartilhar da Forge > Ember, ou Arquivos > Abrir com).
# O código nativo (ios/EmberSeletor.m) copia o arquivo para Documents/recebidos_ember/ (= user://recebidos_ember/).
# Aqui importamos tudo que estiver lá e apagamos o arquivo. Retorna uma lista de {nome, ok, erro}.

const Pacote = preload("res://engine/formato/Pacote.gd")
const PASTA := "user://recebidos_ember/"


# Arquivos .ember que chegaram e ainda não foram confirmados (a Navegacao mostra a tela de confirmação).
static func pendentes() -> Array:
	var lista: Array = []
	var dir := DirAccess.open(PASTA)
	if dir == null:
		return lista
	for f in dir.get_files():
		if f.get_extension().to_lower() == "ember":
			lista.append(PASTA + str(f))
	lista.sort()
	return lista


static func processar() -> Array:
	var resultados: Array = []
	var dir := DirAccess.open(PASTA)
	if dir == null:
		return resultados
	var nomes: Array = []
	for f in dir.get_files():
		if f.get_extension().to_lower() == "ember":
			nomes.append(f)
	nomes.sort()
	for f in nomes:
		var caminho: String = PASTA + str(f)
		var r: Dictionary = Pacote.importar_arquivo(caminho)
		var nome: String = str((r.get("personagem", {}) as Dictionary).get("nome", f)) if bool(r.get("ok", false)) else str(f)
		resultados.append({"nome": nome, "ok": bool(r.get("ok", false)), "erro": str(r.get("erro", ""))})
		DirAccess.remove_absolute(caminho)
	return resultados
