#!/usr/bin/env python3
"""Gera/atualiza o versao.json da Ember Engine (versão, notas e sha256 de cada engine/**/*.gd).

Uso (na raiz do projeto, ANTES de publicar uma versão nova):
    python3 ferramentas/gerar_versao.py --versao 0.6.1 --nota "Corrige X" --nota "Adiciona Y"
Sem --versao, só recalcula os hashes (mantém a versão e as notas).
Também atualiza config/version no project.godot.
O GitHub Actions pode rodar isso a cada release. Os forks NÃO devem rodar: o versao.json do fork tem que
continuar descrevendo a versão oficial em que ele se baseia (é com ele que a atualização sabe quais arquivos
você modificou).
"""
import argparse, hashlib, json, os, re

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--versao")
    ap.add_argument("--nota", action="append")
    ap.add_argument("--repositorio")
    ap.add_argument("--branch")
    a = ap.parse_args()
    caminho = os.path.join(RAIZ, "versao.json")
    dados = {"versao": "0.0.0", "repositorio": "", "branch": "main", "notas": [], "arquivos": {}}
    if os.path.exists(caminho):
        with open(caminho, encoding="utf-8") as f:
            dados.update(json.load(f))
    if a.versao:
        dados["versao"] = a.versao
    if a.nota:
        dados["notas"] = a.nota
    if a.repositorio is not None:
        dados["repositorio"] = a.repositorio
    if a.branch:
        dados["branch"] = a.branch
    arquivos = {}
    for pasta, _, nomes in os.walk(os.path.join(RAIZ, "engine")):
        for n in sorted(nomes):
            if n.endswith(".gd"):
                rel = os.path.relpath(os.path.join(pasta, n), RAIZ).replace(os.sep, "/")
                with open(os.path.join(pasta, n), "rb") as f:
                    arquivos[rel] = hashlib.sha256(f.read()).hexdigest()
    dados["arquivos"] = dict(sorted(arquivos.items()))
    with open(caminho, "w", encoding="utf-8") as f:
        json.dump(dados, f, ensure_ascii=False, indent=1)
        f.write("\n")
    pg = os.path.join(RAIZ, "project.godot")
    s = open(pg, encoding="utf-8").read()
    s = re.sub(r'config/version="[^"]*"', 'config/version="%s"' % dados["versao"], s, count=1)
    open(pg, "w", encoding="utf-8").write(s)
    print("versao.json: versão %s, %d arquivos" % (dados["versao"], len(arquivos)))


if __name__ == "__main__":
    main()
