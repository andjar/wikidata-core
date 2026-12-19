"""Tests verifying static TemplateData JSON synchronization and VisualEditor rules."""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

from tools.generate_templatedata import TEMPLATEDATA_RE, TEMPLATE_SPECS

ROOT = Path(__file__).resolve().parent.parent


def test_templatedata_files_are_in_sync():
    proc = subprocess.run(
        [sys.executable, str(ROOT / "tools" / "generate_templatedata.py"), "--check"],
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, proc.stderr or proc.stdout


def test_templatedata_visualeditor_rules():
    for spec in TEMPLATE_SPECS:
        content = spec["wikitext_file"].read_text(encoding="utf-8")
        m = TEMPLATEDATA_RE.search(content)
        assert m is not None
        td = json.loads(m.group(1))
        assert td["format"] == "block"
        assert "uten" in td["params"]["bilde"]["suggestedvalues"]
        for pname, pdef in td["params"].items():
            # Never mask example hints with default
            assert not ("default" in pdef and "example" in pdef), f"{spec['schema']}.{pname} masks example with default"

    bef = (ROOT / "wiki" / "Mal" / "Befolkning.wikitext").read_text(encoding="utf-8")
    m_bef = TEMPLATEDATA_RE.search(bef)
    assert m_bef is not None
    td_bef = json.loads(m_bef.group(1))
    assert td_bef["format"] == "inline"


def test_demo_dependencies_in_clean_directory(tmp_path):
    from tools.export_nowiki_demo import export_demo

    export_demo("Prøve", tmp_path)
    order = (tmp_path / "OPPRETTINGSREKKEFOLGE.md").read_text()
    rows = re.findall(r"\| \d+ \| `([^`]+)` \| `([^`]+)` \| `([^`]+)` \|", order)
    titles = {title for _, title, _ in rows}
    assert len(titles) == len(rows)
    assert {"Modul:WikidataKjerne/sitat", "Modul:Prøve/motor", "Modul:Prøve/styles.css"} <= titles
    assert (tmp_path / "ATTRIBUTION.md").read_bytes() == (ROOT / "ATTRIBUTION.md").read_bytes()
    for filename, title, model in rows:
        content = (tmp_path / filename).read_text()
        assert "Modul:Infoboks/" not in content
        if model == "Scribunto":
            for module in re.findall(r"(?:require|mw.loadJsonData)\(['\"](Modul:[^'\"]+)['\"]\)", content):
                assert module in titles, (title, module)
    for page in tmp_path.glob("*.wikitext"):
        for module in re.findall(r"\{\{#invoke:([^|}]+)", page.read_text()):
            assert "Modul:" + module in titles
