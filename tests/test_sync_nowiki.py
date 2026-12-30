"""Tests for tools/export_nowiki_demo.py (full mode) and tools/sync_nowiki.py."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest

from tools.export_nowiki_demo import export_wiki
from tools.sync_nowiki import (
    apply_sync,
    filter_manifest,
    is_allowed_title,
    is_placeholder_title,
    load_manifest,
    login_bot,
    plan_sync,
)


def test_full_export_keeps_datoside_unprefixed_and_prefixes_infobox(tmp_path: Path):
    export_wiki(tmp_path, mode="full", prefix="InfoboksV2")
    manifest = load_manifest(tmp_path)
    titles = [e["title"] for e in manifest]

    # Datoside stays unprefixed (explicit user decision)
    assert "Modul:Datoside" in titles
    assert "Modul:Datoside/kalender" in titles
    assert "Mal:Datoside" in titles
    assert not any("DatosideV2" in t for t in titles)

    # Infoboks is prefixed to InfoboksV2
    assert "Modul:InfoboksV2/motor" in titles
    assert "Mal:InfoboksV2 biografi" in titles
    assert "Modul:Infoboks/motor" not in titles
    assert "Mal:Infoboks biografi" not in titles

    # Phase 2 modules are present
    assert "Modul:Etterfølgerboks" in titles
    assert "Mal:Etterfølgerboks" in titles
    assert "Modul:Wikidatalenker" in titles
    assert "Mal:Wikidatalenker" in titles

    # Dependency ordering: WikidataKjerne data before InfoboksV2/motor before Mal:
    assert titles.index("Modul:WikidataKjerne/data/sprak.json") < titles.index("Modul:WikidataKjerne")
    assert titles.index("Modul:WikidataKjerne") < titles.index("Modul:InfoboksV2/motor")
    assert titles.index("Modul:Wikidatatekst") < titles.index("Modul:Befolkning")
    assert titles.index("Modul:InfoboksV2/motor") < titles.index("Mal:InfoboksV2 biografi")

    # Every file in manifest exists and has no leaked Modul:Infoboks/ reference
    for entry in manifest:
        content = (tmp_path / entry["file"]).read_text(encoding="utf-8")
        assert "Modul:Infoboks/" not in content, entry["title"]

    # Every non-placeholder entry in full export must pass sync allowlist, and placeholders are filtered out
    syncable = filter_manifest(manifest, None)
    assert len(syncable) > 0
    for entry in syncable:
        assert not is_placeholder_title(entry["title"])
        assert is_allowed_title(entry["title"], infobox_prefix="InfoboksV2"), entry["title"]
    assert not is_allowed_title("Mal:Wikidataindeks/v1/dato/<YYYY-MM-DD>")


def test_demo_subpages_export_and_allowlist(tmp_path: Path):
    export_wiki(tmp_path, mode="full", prefix="InfoboksV2", demo_base="Bruker:Ajarmund/Wikidata")
    manifest = load_manifest(tmp_path)
    demo_entries = filter_manifest(manifest, ["Bruker:Ajarmund/Wikidata*"])
    titles = {e["title"] for e in demo_entries}
    assert titles == {
        "Bruker:Ajarmund/Wikidata",
        "Bruker:Ajarmund/Wikidata/Infobokser",
        "Bruker:Ajarmund/Wikidata/Brødtekst",
        "Bruker:Ajarmund/Wikidata/Etterfølgerboks",
        "Bruker:Ajarmund/Wikidata/Tabeller",
        "Bruker:Ajarmund/Wikidata/Eksterne lenker",
        "Bruker:Ajarmund/Wikidata/Datoside",
    }
    for e in demo_entries:
        assert is_allowed_title(e["title"])
        text = (tmp_path / e["file"]).read_text(encoding="utf-8")
        assert "Modul:Infoboks/" not in text


def test_allowlist_blocks_live_infobox_and_allows_v2_and_datoside():
    # Blocked live Infoboks titles
    assert not is_allowed_title("Modul:Infoboks/motor")
    assert not is_allowed_title("Modul:Infoboks/biografi")
    assert not is_allowed_title("Mal:Infoboks biografi")
    assert not is_allowed_title("Mal:Infoboks biografi/dok")
    assert not is_allowed_title("MediaWiki:Common.css")
    assert not is_allowed_title("Oslo")

    # Allowed titles
    assert is_allowed_title("Modul:InfoboksV2/motor")
    assert is_allowed_title("Mal:InfoboksV2 biografi")
    assert is_allowed_title("Mal:InfoboksV2 biografi/dok")
    assert is_allowed_title("Modul:Datoside")
    assert is_allowed_title("Modul:Datoside/kalender")
    assert is_allowed_title("Mal:Datoside")
    assert is_allowed_title("Mal:Datoside/dok")
    assert is_allowed_title("Modul:Wikidatatekst")
    assert is_allowed_title("Modul:Etterfølgerboks")
    assert is_allowed_title("Modul:Wikidatalenker")
    assert is_allowed_title("Bruker:Test/sandkasse")


def test_plan_and_apply_sync_with_mock_transport_and_conflict_detection(tmp_path: Path):
    (tmp_path / "a.lua").write_text("return { v = 2 }\n", encoding="utf-8")
    (tmp_path / "b.lua").write_text("return { new = true }\n", encoding="utf-8")
    entries = [
        {"title": "Modul:InfoboksV2/a", "model": "Scribunto", "file": "a.lua"},
        {"title": "Modul:InfoboksV2/b", "model": "Scribunto", "file": "b.lua"},
    ]
    remote = {
        "Modul:InfoboksV2/a": {"revid": 100, "content": "return { v = 1 }\n", "model": "Scribunto"},
    }

    # Matching last_revid -> clean update + create
    plan = plan_sync(entries, tmp_path, remote, state={"Modul:InfoboksV2/a": 100})
    assert [p["action"] for p in plan] == ["update", "create"]
    assert "-return { v = 1 }" in plan[0]["diff"] and "+return { v = 2 }" in plan[0]["diff"]

    # Remote changed since last sync -> conflict unless force=True
    conflict_plan = plan_sync(entries, tmp_path, remote, state={"Modul:InfoboksV2/a": 99})
    assert conflict_plan[0]["action"] == "conflict"
    forced_plan = plan_sync(entries, tmp_path, remote, state={"Modul:InfoboksV2/a": 99}, force=True)
    assert forced_plan[0]["action"] == "update"

    # Mocked MediaWiki login + CSRF + edits
    calls: list[dict[str, str]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.method == "GET":
            tok_type = request.url.params.get("type")
            if tok_type == "login":
                return httpx.Response(200, json={"query": {"tokens": {"logintoken": "LTOK"}}})
            if tok_type == "csrf":
                return httpx.Response(200, json={"query": {"tokens": {"csrftoken": "CTOK"}}})
        body = dict(httpx.QueryParams(request.content.decode("utf-8")))
        calls.append(body)
        if body.get("action") == "login":
            return httpx.Response(200, json={"login": {"result": "Success"}})
        if body.get("action") == "edit":
            rev = 101 if body["title"].endswith("/a") else 201
            return httpx.Response(200, json={"edit": {"result": "Success", "newrevid": rev}})
        return httpx.Response(400, json={"error": {"code": "bad"}})

    with httpx.Client(transport=httpx.MockTransport(handler)) as client:
        csrf = login_bot(client, "https://no.wikipedia.org/w/api.php", "Bot@sync", "secret")
        assert csrf == "CTOK"
        new_state = apply_sync(
            client,
            "https://no.wikipedia.org/w/api.php",
            plan,
            {"Modul:InfoboksV2/a": 100},
            csrf,
            delay=0.0,
            sha="abc1234",
            sleep_fn=lambda _: None,
        )

    assert new_state == {"Modul:InfoboksV2/a": 101, "Modul:InfoboksV2/b": 201}
    edits = [c for c in calls if c.get("action") == "edit"]
    assert len(edits) == 2
    assert edits[0]["baserevid"] == "100"
    assert "baserevid" not in edits[1]
    assert "CC BY-SA 4.0" in edits[0]["summary"] and "abc1234" in edits[0]["summary"]
    assert "secret" not in json.dumps(new_state)


def test_create_only_listeria_page_not_overwritten(tmp_path):
    (tmp_path / "merkedager.wikitext").write_text("{{Wikidata list}}\n{{Wikidata list end}}\n", encoding="utf-8")
    entries = [{"title": "Mal:Wikidataindeks/v1/merkedager", "file": "merkedager.wikitext", "model": "wikitext"}]

    # Missing remotely -> created
    plan_new = plan_sync(entries, tmp_path, remote_pages={}, state={})
    assert [p["action"] for p in plan_new] == ["create"]

    # Exists remotely with ListeriaBot output -> left alone
    remote = {"Mal:Wikidataindeks/v1/merkedager": {"revid": 500, "content": "{{Wikidata list}}bot rows{{Wikidata list end}}", "model": "wikitext"}}
    plan_keep = plan_sync(entries, tmp_path, remote_pages=remote, state={"Mal:Wikidataindeks/v1/merkedager": 499})
    assert [p["action"] for p in plan_keep] == ["unchanged"]

    # Explicit force -> updated
    plan_force = plan_sync(entries, tmp_path, remote_pages=remote, state={}, force=True)
    assert [p["action"] for p in plan_force] == ["update"]

    # MediaWiki strips trailing newlines -> treated as unchanged, not conflict/update
    (tmp_path / "mod.lua").write_text("return p\n", encoding="utf-8")
    mod_entries = [{"title": "Modul:Datoside/annet", "file": "mod.lua", "model": "Scribunto"}]
    mod_remote = {"Modul:Datoside/annet": {"revid": 99, "content": "return p", "model": "Scribunto"}}
    assert [p["action"] for p in plan_sync(mod_entries, tmp_path, remote_pages=mod_remote, state={"Modul:Datoside/annet": 98})] == ["unchanged"]
