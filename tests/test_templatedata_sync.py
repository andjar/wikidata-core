"""Tests verifying static TemplateData JSON synchronization and VisualEditor rules."""

from __future__ import annotations

import json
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


def test_demo_bundle_matches_sources(tmp_path):
    from tools.export_nowiki_demo import export_demo

    bundle = ROOT / "export" / "InfoboksV2"
    for generated in export_demo("InfoboksV2", tmp_path):
        tracked = bundle / generated.name
        assert tracked.read_text(encoding="utf-8") == generated.read_text(encoding="utf-8"), (
            f"{tracked.name} is stale. Run python tools/export_nowiki_demo.py"
        )
