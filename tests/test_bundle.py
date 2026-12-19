import hashlib
import json
import re
from zipfile import ZipFile

from tools.bundle import build, pages


def test_bundle_integrity_and_page_contracts(tmp_path):
    target = tmp_path / "pages.zip"
    manifest = build(target)
    with ZipFile(target) as archive:
        assert json.loads(archive.read("manifest.json"))["pages"] == manifest
        for entry in manifest:
            assert hashlib.sha256(archive.read(entry["file"])).hexdigest() == entry["sha256"]
    titles = {title for title, _, _ in pages()}
    for title, model, text in pages():
        if model == "json":
            json.loads(text)
        if model == "wikitext":
            for tag in re.findall("<templatedata>(.*?)</templatedata>", text, re.S):
                td = json.loads(tag)
                assert td["params"]
                if "paramOrder" in td:
                    assert set(td["paramOrder"]) == set(td["params"])
            if title != "Hjelp:Wikidataoppskrift":
                for module in re.findall(r"\{\{#invoke:([^|}]+)", text):
                    assert "Modul:" + module in titles
        if model == "Scribunto":
            for module in re.findall(r"(?:require|mw.loadJsonData)\('(Modul:[^']+)'\)", text):
                assert module in titles, (title, module)
            if title != "Modul:WikidataKjerne/oppslag":
                assert "mw.wikibase." not in re.sub(r"--[^\n]*", "", text), title
    assert {"Modul:Tabell/løp", "Mal:Infoboks biografi/dok", "Mal:Wikidataindeks/v1/spørring"} <= titles
