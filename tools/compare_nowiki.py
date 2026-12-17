"""Live nowiki + Wikidata comparison report generator (with --offline-demo fallback)."""

from __future__ import annotations

import argparse
import hashlib
import html
import json
import re
import sys
import urllib.parse
from pathlib import Path
from typing import Any

import httpx

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore

USER_AGENT = "NowikiInfoboksCompare/0.1 (https://no.wikipedia.org/wiki/Wikipedia:Torget)"
NOWIKI_API = "https://no.wikipedia.org/w/api.php"
WIKIDATA_API = "https://www.wikidata.org/w/api.php"


def _extract_infobox_call(wikitext: str) -> tuple[str, dict[str, str]]:
    """Extract the first {{Infoboks ...}} template name and top-level parameters."""
    m = re.search(r"\{\{\s*(Infoboks[^|}\n]*)", wikitext, re.IGNORECASE)
    if not m:
        return "biografi", {}
    tmpl_name = m.group(1).strip()
    start = m.start()
    depth = 0
    i = start
    end = len(wikitext)
    while i < len(wikitext) - 1:
        two = wikitext[i : i + 2]
        if two == "{{":
            depth += 1
            i += 2
            continue
        if two == "}}":
            depth -= 1
            i += 2
            if depth == 0:
                end = i
                break
            continue
        i += 1
    body = wikitext[m.end() : end - 2] if end > m.end() + 2 else ""

    # Split top-level '|' outside [[...]] and {{...}}
    parts: list[str] = []
    buf: list[str] = []
    sq = 0
    cb = 0
    j = 0
    while j < len(body):
        two = body[j : j + 2]
        if two == "[[":
            sq += 1
            buf.append(two)
            j += 2
        elif two == "]]":
            sq = max(0, sq - 1)
            buf.append(two)
            j += 2
        elif two == "{{":
            cb += 1
            buf.append(two)
            j += 2
        elif two == "}}":
            cb = max(0, cb - 1)
            buf.append(two)
            j += 2
        elif body[j] == "|" and sq == 0 and cb == 0:
            parts.append("".join(buf))
            buf = []
            j += 1
        else:
            buf.append(body[j])
            j += 1
    if buf:
        parts.append("".join(buf))

    params: dict[str, str] = {}
    for part in parts:
        if "=" in part:
            k, v = part.split("=", 1)
            k_clean = k.strip()
            v_clean = v.strip()
            if k_clean and v_clean:
                params[k_clean] = v_clean

    low = tmpl_name.lower()
    if "forfatter" in low:
        schema = "forfatter"
    elif "verv" in low or "politiker" in low or "statsminister" in low:
        schema = "person_med_verv"
    elif "kommune" in low:
        schema = "norsk_kommune"
    else:
        schema = "biografi"
    return schema, params


def _collect_linked_ids(entity: dict[str, Any]) -> tuple[list[str], list[str]]:
    priority_props = {
        "P19", "P20", "P22", "P25", "P26", "P27", "P31", "P39", "P69", "P102",
        "P106", "P119", "P131", "P136", "P166", "P463", "P509", "P512", "P800",
        "P1082", "P14254", "P6886",
    }
    prio_qids: list[str] = []
    other_qids: set[str] = set()
    pids: set[str] = set()
    seen_q: set[str] = set()

    def add_q(qid: str, is_prio: bool) -> None:
        if is_prio and qid not in seen_q:
            seen_q.add(qid)
            prio_qids.append(qid)
        elif qid not in seen_q:
            other_qids.add(qid)

    for pid, stmts in (entity.get("claims") or {}).items():
        is_prio = pid in priority_props
        for s in stmts:
            ms = s.get("mainsnak") or {}
            if ms.get("snaktype") == "value":
                v = (ms.get("datavalue") or {}).get("value")
                if isinstance(v, dict) and isinstance(v.get("id"), str) and v["id"].startswith(("Q", "P")):
                    if v["id"].startswith("P"):
                        pids.add(v["id"])
                    else:
                        add_q(v["id"], is_prio)
            for qlist in (s.get("qualifiers") or {}).values():
                for q in qlist:
                    qv = (q.get("datavalue") or {}).get("value") if q.get("snaktype") == "value" else None
                    if isinstance(qv, dict) and isinstance(qv.get("id"), str) and qv["id"].startswith(("Q", "P")):
                        if qv["id"].startswith("P"):
                            pids.add(qv["id"])
                        else:
                            add_q(qv["id"], is_prio)
            for ref in s.get("references") or []:
                for rpid, rlist in (ref.get("snaks") or {}).items():
                    for r in rlist:
                        if r.get("datatype") == "external-id" and rpid.startswith("P"):
                            pids.add(rpid)
                        rv = (r.get("datavalue") or {}).get("value") if r.get("snaktype") == "value" else None
                        if isinstance(rv, dict) and isinstance(rv.get("id"), str) and rv["id"].startswith(("Q", "P")):
                            if rv["id"].startswith("P"):
                                pids.add(rv["id"])
                            else:
                                add_q(rv["id"], is_prio)
    return prio_qids + sorted(other_qids), sorted(pids)


def _fetch_entities_batch(client: httpx.Client, store: WikibaseStore, ids: list[str]) -> dict[str, Any]:
    fetched: dict[str, Any] = {}
    for i in range(0, len(ids), 50):
        batch = ids[i : i + 50]
        if not batch:
            continue
        r = client.get(
            WIKIDATA_API,
            params={
                "action": "wbgetentities",
                "ids": "|".join(batch),
                "props": "labels|claims|sitelinks",
                "languages": "nb|nn|no|mul|en|sv|da",
                "sitefilter": "nowiki",
                "format": "json",
            },
        )
        r.raise_for_status()
        for eid, edata in (r.json().get("entities") or {}).items():
            store.entities[eid] = edata
            fetched[eid] = edata
    return fetched


def fetch_live_article(client: httpx.Client, title: str) -> dict[str, Any]:
    r = client.get(
        NOWIKI_API,
        params={
            "action": "query",
            "titles": title,
            "prop": "revisions|pageprops|categories",
            "rvprop": "content",
            "rvslots": "main",
            "cllimit": "50",
            "format": "json",
            "formatversion": "2",
        },
    )
    r.raise_for_status()
    page = r.json()["query"]["pages"][0]
    wikitext = page["revisions"][0]["slots"]["main"]["content"]
    qid = (page.get("pageprops") or {}).get("wikibase_item")
    old_cats = [c["title"] for c in page.get("categories") or []]

    # Fetch live parsed infobox summary & parser timing via action=parse
    p_res = client.get(
        NOWIKI_API,
        params={
            "action": "parse",
            "page": title,
            "prop": "text|limitreportdata",
            "format": "json",
            "formatversion": "2",
        },
    )
    p_res.raise_for_status()
    pdata = p_res.json().get("parse") or {}
    limit_report = {item["name"]: item.get("data", item) for item in pdata.get("limitreportdata") or [] if isinstance(item, dict) and "name" in item}

    store = WikibaseStore(current_qid=qid)
    if qid:
        _fetch_entities_batch(client, store, [qid])
        linked_qids, linked_pids = _collect_linked_ids(store.entities.get(qid, {}))
        hop1_ids = linked_qids[:150] + linked_pids[:50]
        hop1_entities = _fetch_entities_batch(client, store, hop1_ids)
        # Hop-2: fetch items referenced by P9073/P1629 on properties and P123/P50/P407 on P248 works
        hop2_ids: set[str] = set()
        for eid, edata in hop1_entities.items():
            target_props = ("P9073", "P1629", "P31") if eid.startswith("P") else ("P123", "P50", "P407")
            for tp in target_props:
                for st in (edata.get("claims") or {}).get(tp, []):
                    ms = st.get("mainsnak") or {}
                    if ms.get("snaktype") == "value":
                        v = (ms.get("datavalue") or {}).get("value")
                        if isinstance(v, dict) and isinstance(v.get("id"), str) and v["id"] not in store.entities:
                            hop2_ids.add(v["id"])
        if hop2_ids:
            _fetch_entities_batch(client, store, sorted(hop2_ids)[:100])

    schema, local_params = _extract_infobox_call(wikitext)
    is_taxon = "{{taksoboks" in wikitext.lower()
    ref_defs: dict[str, str] = {}
    for rm in re.finditer(
        r'<ref\b[^>]*\bname\s*=\s*(?:"([^"]+)"|\'([^\']+)\'|([^\s/>]+))[^>]*>(.*?)</ref>',
        wikitext,
        re.IGNORECASE | re.DOTALL,
    ):
        rname = rm.group(1) or rm.group(2) or rm.group(3)
        rbody = rm.group(4).strip()
        if rname and rbody and rname not in ref_defs:
            ref_defs[rname] = rbody

    return {
        "title": title,
        "qid": qid,
        "schema": "rodliste" if is_taxon else schema,
        "local_params": local_params,
        "ref_defs": ref_defs,
        "old_categories": old_cats,
        "limit_report": limit_report,
        "store": store,
    }


def build_offline_demo_samples() -> list[dict[str, Any]]:
    """Deterministic realistic samples for offline execution."""
    samples: list[dict[str, Any]] = []

    # 1. Edvard Munch (historical Kristiania + NBL ref deduplication + fixed Dødsfall)
    s_munch = WikibaseStore(current_qid="Q41406")
    s_munch.add_entity("Q1563979", labels={"nb": "Norsk biografisk leksikon"})
    s_munch.add_entity("Q585", labels={"nb": "Oslo"}, sitelinks={"nowiki": "Oslo"})
    s_munch.add_entity("Q49542", labels={"nb": "Løten"}, sitelinks={"nowiki": "Løten"})
    s_munch.add_entity("Q1028181", labels={"nb": "kunstmaler"}, sitelinks={"nowiki": "Kunstmaler"})
    s_munch.add_entity("Q221114", labels={"nb": "lungebetennelse"}, sitelinks={"nowiki": "Lungebetennelse"})
    nbl = make_ref(
        {
            "P854": make_snak("P854", "url", "https://nbl.snl.no/Edvard_Munch"),
            "P1476": make_snak("P1476", "monolingualtext", "Edvard Munch", language="nb"),
            "P248": make_snak("P248", "wikibase-item", "Q1563979"),
            "P813": make_snak("P813", "time", "+2025-11-10", precision=11),
        }
    )
    s_munch.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1863-12-12", references=[nbl])],
            "P19": [make_statement("P19", "wikibase-item", "Q49542", references=[nbl])],
            "P570": [make_statement("P570", "time", "+1944-01-23", references=[nbl])],
            "P20": [make_statement("P20", "wikibase-item", "Q585", references=[nbl])],
            "P509": [make_statement("P509", "wikibase-item", "Q221114")],
            "P106": [make_statement("P106", "wikibase-item", "Q1028181", references=[nbl])],
        },
    )
    samples.append(
        {
            "title": "Edvard Munch",
            "qid": "Q41406",
            "schema": "biografi",
            "local_params": {},
            "old_categories": ["Kategori:Dødsfall 23. januar (med qv=-feil)"],
            "limit_report": {"limitreport-walltime": ["2.2 s (infoboks 1.45 s)"]},
            "store": s_munch,
        }
    )

    # 2. Oslo (Infoboks norsk kommune + {{Befolkning}} shared SSB ref)
    s_oslo = WikibaseStore(current_qid="Q585")
    s_oslo.add_entity("Q2367019", labels={"nb": "Statistisk sentralbyrå"})
    s_oslo.add_entity("Q20", labels={"nb": "Norge"}, sitelinks={"nowiki": "Norge"})
    ssb = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q2367019"),
            "P854": make_snak("P854", "url", "https://www.ssb.no/befolkning/folketall"),
            "P1476": make_snak("P1476", "monolingualtext", "Befolkning, 1. januar 2025", language="nb"),
            "P813": make_snak("P813", "time", "+2025-03-01", precision=11),
        }
    )
    s_oslo.add_entity(
        "Q585",
        labels={"nb": "Oslo"},
        claims={
            "P1082": [
                make_statement(
                    "P1082",
                    "quantity",
                    724290,
                    qualifiers={"P585": make_snak("P585", "time", "+2025-01-01", precision=11)},
                    references=[ssb],
                )
            ],
            "P2046": [make_statement("P2046", "quantity", 454, unit="http://www.wikidata.org/entity/Q712226", references=[ssb])],
            "P856": [make_statement("P856", "url", "https://www.oslo.kommune.no")],
        },
    )
    samples.append(
        {
            "title": "Oslo",
            "qid": "Q585",
            "schema": "norsk_kommune",
            "local_params": {},
            "old_categories": [],
            "limit_report": {"limitreport-walltime": ["N/A (offline demo)"]},
            "store": s_oslo,
        }
    )
    # 3. Fjellrev (Mal:Rødliste/Wikidata — Mainland CR + Svalbard LC with Commons SVG diagrams)
    s_fox = WikibaseStore(current_qid="Q18498")
    s_fox.add_entity("Q4801540", labels={"nb": "Artsdatabanken"})
    s_fox.add_entity(
        "Q142591415",
        labels={"nb": "Norsk rødliste for arter 2021"},
        claims={
            "P629": [make_statement("P629", "wikibase-item", "Q3237455")],
            "P123": [make_statement("P123", "wikibase-item", "Q4801540")],
        },
    )
    fox_ref_main = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q142591415"),
            "P854": make_snak("P854", "url", "https://lister.artsdatabanken.no/rodlisteforarter/2021/369"),
        }
    )
    fox_ref_sval = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q142591415"),
            "P854": make_snak("P854", "url", "https://lister.artsdatabanken.no/rodlisteforarter/2021/370"),
        }
    )
    s_fox.add_entity(
        "Q18498",
        labels={"nb": "fjellrev"},
        claims={
            "P14254": [
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q219127",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q98059339"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q142591415"),
                        "P585": make_snak("P585", "time", "+2021-11-24", precision=11),
                    },
                    references=[fox_ref_main],
                ),
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q211005",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q25231"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q142591415"),
                        "P585": make_snak("P585", "time", "+2021-11-24", precision=11),
                    },
                    references=[fox_ref_sval],
                ),
            ]
        },
    )
    samples.append(
        {
            "title": "Fjellrev",
            "qid": "Q18498",
            "schema": "rodliste",
            "local_params": {},
            "old_categories": [],
            "limit_report": {"limitreport-walltime": ["N/A (offline demo)"]},
            "store": s_fox,
        }
    )
    return samples


def _commons_img_url(filename: str, width: int | None = None) -> str:
    """Resolve a Wikimedia Commons filename to its direct SVG or thumbnail URL."""
    clean = filename.strip().replace(" ", "_")
    if not clean:
        return ""
    clean = clean[0].upper() + clean[1:]
    digest = hashlib.md5(clean.encode("utf-8")).hexdigest()
    quoted = urllib.parse.quote(clean, safe="!$'()*,./:;@~_-")
    if clean.lower().endswith(".svg") or width is None:
        return f"https://upload.wikimedia.org/wikipedia/commons/{digest[0]}/{digest[:2]}/{quoted}"
    return f"https://upload.wikimedia.org/wikipedia/commons/thumb/{digest[0]}/{digest[:2]}/{quoted}/{width}px-{quoted}"


def _wikitext_to_preview_html(rendered: str) -> str:
    """Convert leftover inline wikitext (Fil:, [[link]], [url], bold/italic, headings) to HTML for report preview."""
    text = re.sub(
        r"(?m)^==\s*(.+?)\s*==$",
        lambda m: f"<h3>{m.group(1)}</h3>",
        rendered,
    )

    def _replace_file(m: re.Match[str]) -> str:
        inner = m.group(1)
        parts = [p.strip() for p in inner.split("|")]
        fname = parts[0]
        width: int | None = None
        alt = ""
        classes: list[str] = []
        for part in parts[1:]:
            wm = re.match(r"^(\d+)px$", part)
            if wm:
                width = int(wm.group(1))
            elif part.startswith("alt="):
                alt = part[4:]
            elif part.startswith("class="):
                classes.append(part[6:])
            elif part not in ("frameless", "ingenramme", "thumb", "border", "center", "left", "right"):
                alt = part
        url = _commons_img_url(fname, width)
        attrs = [f'src="{html.escape(url, quote=True)}"', 'loading="lazy"']
        if width is not None:
            attrs.append(f'width="{width}"')
        attrs.append(f'alt="{html.escape(alt or fname, quote=True)}"')
        if classes:
            attrs.append(f'class="{html.escape(" ".join(classes), quote=True)}"')
        return "<img " + " ".join(attrs) + " />"

    text = re.sub(r"\[\[(?:Fil|File|Image|Bilde):([^\]]+)\]\]", _replace_file, text, flags=re.IGNORECASE)

    def _replace_wikilink(m: re.Match[str]) -> str:
        inner = m.group(1)
        if "|" in inner:
            target, label = inner.split("|", 1)
        else:
            target, label = inner, inner
        target_s = target.strip()
        label_s = label.strip()
        if target_s.startswith("d:"):
            wd_path = urllib.parse.quote(target_s[2:].replace(" ", "_"), safe="/:#")
            return f'<a href="https://www.wikidata.org/wiki/{html.escape(wd_path, quote=True)}" rel="noopener">{label_s}</a>'
        wiki_path = urllib.parse.quote(target_s.replace(" ", "_"), safe="/:#(),-")
        return f'<a href="https://no.wikipedia.org/wiki/{html.escape(wiki_path, quote=True)}" rel="noopener">{label_s}</a>'

    text = re.sub(r"\[\[([^\]]+)\]\]", _replace_wikilink, text)

    def _replace_extlink(m: re.Match[str]) -> str:
        url = m.group(1)
        label = (m.group(2) or url).strip()
        return f'<a href="{html.escape(url, quote=True)}" rel="nofollow noopener">{label}</a>'

    text = re.sub(r"\[(https?://[^\s\]]+)(?:\s+([^\]]+))?\]", _replace_extlink, text)
    text = re.sub(r"'''([^']+)'''", r"<strong>\1</strong>", text)
    text = re.sub(r"''([^']+)''", r"<em>\1</em>", text)
    return text


def render_article_sample(sample: dict[str, Any]) -> dict[str, Any]:
    env = ScribuntoEnv(store=sample["store"], page_title=sample["title"])
    if sample["schema"] == "rodliste":
        raw = env.invoke("Modul:Rødliste/Wikidata", "norsk", args={"qid": sample["qid"] or ""}, parent_args={})
        page_wikitext = (
            f'<table class="infobox ib ib-taksoboks">'
            f'<caption class="ib-tittel">{html.escape(sample["title"])}</caption>'
            f'<tr class="ib-seksjon"><th class="ib-seksjon-celle" colspan="2">[[Miljøvern]]</th></tr>'
            f'<tr class="ib-rad"><td class="ib-rad-full" colspan="2">'
            f"'''[[Norsk rødliste for arter|Norsk rødliste]]:'''{raw}</td></tr></table>"
            f"\n\n== Referanser ==\n{{{{Referanser}}}}"
        )
    else:
        box = env.invoke(
            "Modul:Infoboks/motor",
            "vis",
            args={"1": sample["schema"]},
            parent_args=sample["local_params"],
        )
        prose = ""
        if sample["schema"] == "norsk_kommune":
            bef = env.invoke("Modul:Befolkning", "vis", args={}, parent_args={})
            prose = f"<p><strong>Brødtekst med <code>{{{{Befolkning}}}}</code>:</strong> Kommunen har {bef} innbyggere.</p>"
        page_wikitext = f"{box}\n{prose}\n== Referanser ==\n{{{{Referanser}}}}"

    cats = re.findall(r"\[\[Kategori:([^\]]+)\]\]", page_wikitext)
    clean_wikitext = re.sub(r"\[\[Kategori:[^\]]+\]\]", "", page_wikitext)

    # Supply any article-body <ref name="...">...</ref> definitions referenced by local infobox fields
    ref_defs = sample.get("ref_defs") or {}
    defined_names = {
        m.group(1) or m.group(2) or m.group(3)
        for m in re.finditer(
            r'<ref\b[^>]*\bname\s*=\s*(?:"([^"]+)"|\'([^\']+)\'|([^\s/>]+))[^>]*>.*?</ref>',
            clean_wikitext,
            re.IGNORECASE | re.DOTALL,
        )
    }
    def _hydrate_external_ref(m: re.Match[str]) -> str:
        rname = m.group(1) or m.group(2) or m.group(3)
        if rname and rname not in defined_names:
            defined_names.add(rname)
            body = ref_defs.get(rname, f"Referanse «{rname}» definert i artikkelteksten")
            return f'<ref name="{html.escape(rname, quote=True)}">{body}</ref>'
        return m.group(0)

    clean_wikitext = re.sub(
        r'<ref\b[^>]*\bname\s*=\s*(?:"([^"]+)"|\'([^\']+)\'|([^\s/>]+))[^/>]*/>',
        _hydrate_external_ref,
        clean_wikitext,
        flags=re.IGNORECASE,
    )

    cite = env.render_page(clean_wikitext)
    return {
        "title": sample["title"],
        "qid": sample["qid"],
        "schema": sample["schema"],
        "html": _wikitext_to_preview_html(cite.html),
        "categories": cats,
        "old_categories": sample["old_categories"],
        "limit_report": sample["limit_report"],
        "lua_ms": env.last_lua_ms,
        "wikibase_calls": sample["store"].wikibase_calls,
        "usage_aspects": sorted({f"{q}:{a}" for q, a in sample["store"].entity_usage}),
        "warnings": env.warnings,
    }


def generate_html_report(results: list[dict[str, Any]], css_text: str) -> str:
    cards = []
    for res in results:
        aspects_str = ", ".join(res["usage_aspects"][:12]) + (" ..." if len(res["usage_aspects"]) > 12 else "")
        cats_html = "".join(f'<span class="badge">{html.escape(c)}</span>' for c in res["categories"]) or "<em>Ingen</em>"
        cards.append(
            f"""
            <section class="sample-card">
                <h2>{html.escape(res['title'])} <small>({html.escape(str(res['qid']))} · {html.escape(res['schema'])})</small></h2>
                <div class="meta">
                    <span><strong>Lua-tid:</strong> {res['lua_ms']:.2f} ms</span>
                    <span><strong>Wikibase-kall:</strong> {res['wikibase_calls']}</span>
                    <span><strong>wbc_entity_usage:</strong> <code>{html.escape(aspects_str)}</code></span>
                </div>
                <div class="preview-frame">
                    {res['html']}
                </div>
                <div class="cats"><strong>Kategorier:</strong> {cats_html}</div>
            </section>
            """
        )

    return f"""<!DOCTYPE html>
<html lang="nb" class="skin-theme-clientpref-day">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>Infoboks &amp; Referanser — Sammenligningsrapport (nowiki)</title>
<style>
:root,
html.skin-theme-clientpref-day {{
	--color-base: #202122;
	--color-subtle: #54595d;
	--color-progressive: #3366cc;
	--color-destructive: #d73333;
	--color-success: #177860;
	--background-color-base: #ffffff;
	--background-color-neutral-subtle: #f8f9fa;
	--background-color-interactive: #eaecf0;
	--background-color-interactive-subtle: #f1f3f5;
	--border-color-base: #a2a9b1;
	--border-color-subtle: #c8ccd1;
}}
html.skin-theme-clientpref-night {{
	--color-base: #eaecf0;
	--color-subtle: #a2a9b1;
	--color-progressive: #88a3e8;
	--color-destructive: #ff6e6e;
	--color-success: #27b893;
	--background-color-base: #101418;
	--background-color-neutral-subtle: #202122;
	--background-color-interactive: #27292d;
	--background-color-interactive-subtle: #2a2d31;
	--border-color-base: #54595d;
	--border-color-subtle: #404244;
}}
body {{ font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; margin: 1.5rem; background: var(--background-color-base); color: var(--color-base); }}
a {{ color: var(--color-progressive); }}
code {{ background: var(--background-color-interactive-subtle); color: var(--color-base); padding: 0.1em 0.3em; border-radius: 3px; }}
.toolbar {{ display: flex; gap: 0.75rem; margin-bottom: 1.5rem; flex-wrap: wrap; }}
.toolbar button {{ padding: 0.45rem 0.9rem; border: 1px solid var(--border-color-base); border-radius: 4px; cursor: pointer; background: var(--background-color-neutral-subtle); color: var(--color-base); }}
.toolbar button:hover {{ background: var(--background-color-interactive); }}
.sample-card {{ border: 1px solid var(--border-color-subtle); background: var(--background-color-base); border-radius: 6px; padding: 1rem; margin-bottom: 2rem; overflow: auto; }}
.meta {{ display: flex; gap: 1.2rem; flex-wrap: wrap; font-size: 0.9rem; margin-bottom: 1rem; color: var(--color-subtle); }}
.badge {{ display: inline-block; background: var(--background-color-interactive); color: var(--color-base); padding: 0.15rem 0.45rem; border-radius: 3px; margin: 0.15rem; font-size: 0.85rem; }}
.mobile-view .preview-frame {{ max-width: 390px; border: 2px dashed var(--border-color-base); padding: 0.5rem; }}
{css_text}
</style>
</head>
<body>
<h1>Sammenligningsrapport: Nye norske infobokser og Wikidata-referanser</h1>
<div class="toolbar">
    <button onclick="document.documentElement.classList.toggle('skin-theme-clientpref-night');document.documentElement.classList.toggle('skin-theme-clientpref-day');">Bytt lys/mørk modus</button>
    <button onclick="document.body.classList.toggle('mobile-view');">Bytt mobilbredde (390px)</button>
    <button onclick="document.body.classList.toggle('showwd');">Vis/skjul Wikidata-proveniens (.showwd)</button>
</div>
{''.join(cards)}
</body>
</html>"""


def main() -> int:
    parser = argparse.ArgumentParser(description="Compare new Lua infoboxes against live nowiki articles.")
    parser.add_argument("--articles", nargs="+", default=["Henrik Ibsen", "Edvard Munch", "Jens Stoltenberg", "Oslo", "Fjellrev"])
    parser.add_argument("--out", default="reports/comparison.html")
    parser.add_argument("--offline-demo", action="store_true")
    args = parser.parse_args()

    if args.offline_demo:
        samples = build_offline_demo_samples()
    else:
        samples = []
        with httpx.Client(headers={"User-Agent": USER_AGENT}, timeout=20.0) as client:
            for title in args.articles:
                samples.append(fetch_live_article(client, title))

    results = [render_article_sample(s) for s in samples]
    css_text = (ROOT / "wiki" / "Modul" / "Infoboks" / "styles.css").read_text(encoding="utf-8")
    out_path = Path(args.out)
    if not out_path.is_absolute():
        out_path = ROOT / out_path
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(generate_html_report(results, css_text), encoding="utf-8")
    print(f"Wrote comparison report for {len(results)} articles to {out_path}")
    for r in results:
        print(f"  - {r['title']} ({r['schema']}): {r['lua_ms']:.2f} ms, {r['wikibase_calls']} wb calls, {len(r['categories'])} cats")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
