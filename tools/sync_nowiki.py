"""Sync exported wikidata-core pages safely to no.wikipedia.org via MediaWiki Action API.

Defaults to ``--dry-run`` (prints planned actions and unified diffs without writing).
Requires ``NOWIKI_USER`` and ``NOWIKI_PASSWORD`` environment variables for ``--apply``
(created via Spesial:Botpassord). Never prints or persists credentials.
"""

from __future__ import annotations

import argparse
import difflib
import fnmatch
import json
import os
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

import httpx

if __package__:
    from .bundle import ROOT
    from .export_nowiki_demo import export_wiki
else:
    from bundle import ROOT
    from export_nowiki_demo import export_wiki

DEFAULT_API = "https://no.wikipedia.org/w/api.php"
DEFAULT_PREFIX = "InfoboksV2"
USER_AGENT = "wikidata-core-sync/1.0 (https://github.com/andjar/wikidata-core)"

# Exact titles and prefixes permitted for sync (besides dynamic infobox_prefix).
ALLOWED_EXACT_TITLES = frozenset({
    "Modul:WikidataKjerne",
    "Modul:Datoside",
    "Modul:Wikidatatekst",
    "Modul:Befolkning",
    "Modul:Etterfølgerboks",
    "Modul:Wikidatalenker",
    "Modul:Medaljer",
    "Modul:Rødliste/Wikidata",
    "Modul:WikidataOppskrift",
    "Modul:WikidataMigrering",
    "Mal:Datoside",
    # Mal:Befolkning og Mal:Medaljestatistikk finnes allerede som eksisterende maler på no.wikipedia.org
    # og holdes derfor utenfor tillatelseslisten (bruk {{Wikidatatekst}} / {{#invoke:Medaljer|...}}).
    "Mal:Wikidata-kilde",
    "Mal:Wikidatatekst",
    "Mal:Etterfølgerboks",
    "Mal:Wikidatalenker",
    "Mal:Ordførerliste",
    "Mal:Embeteliste",
    "Mal:Bibliografi",
    "Mal:Bygninger i kommune",
    "Mal:Innehavere av verv",
    "Mal:Lagspillere",
    "Mal:Medaljeliste",
    "Mal:Medaljeoversikt",
    "Mal:Wikidata-medaljestatistikk",
    "Mal:Svømming finale",
    "Mal:Svømming heat",
    "Mal:Svømming stafett",
    "Mal:Utgivelser etter år",
    "Mal:Verk i punktliste",
    "Kategori:Datosider",
    "Kategori:Primstavdager",
    "Kategori:Utdaterte Wikidataindekser",
    "Kategori:Wikidataindekser med feil",
})

ALLOWED_PREFIXES = (
    "Modul:WikidataKjerne/",
    "Modul:Tabell/",
    "Modul:Datoside/",
    "Modul:Wikidatalenker/",
    "Mal:Wikidataindeks/",
    "Bruker:",
)


def is_placeholder_title(title: str) -> bool:
    """Return True for documentation example titles containing <QID>/<YYYY-MM-DD> placeholders."""
    return "<" in title or ">" in title


def is_allowed_title(title: str, infobox_prefix: str = DEFAULT_PREFIX) -> bool:
    """Return True only for titles allowed by the no.wikipedia.org sync policy.

    Explicitly blocks live unprefixed ``Modul:Infoboks*`` and ``Mal:Infoboks *``
    whenever ``infobox_prefix != "Infoboks"``, as well as placeholder titles.
    """
    norm = title.replace("_", " ").strip()
    if not norm or is_placeholder_title(norm):
        return False

    # Never touch live Infoboks pages when targeting a sandbox prefix like InfoboksV2
    if infobox_prefix != "Infoboks":
        if (
            norm == "Modul:Infoboks"
            or norm.startswith("Modul:Infoboks/")
            or norm == "Mal:Infoboks"
            or norm.startswith("Mal:Infoboks ")
            or norm.startswith("Mal:Infoboks/")
        ):
            return False

    # Allow /dok subpages of allowed templates
    base = norm[:-4] if norm.endswith("/dok") and norm.startswith("Mal:") else norm

    if base in ALLOWED_EXACT_TITLES:
        return True
    if any(base.startswith(pre) for pre in ALLOWED_PREFIXES):
        return True
    if base == f"Modul:{infobox_prefix}" or base.startswith(f"Modul:{infobox_prefix}/"):
        return True
    if base == f"Mal:{infobox_prefix}" or base.startswith(f"Mal:{infobox_prefix} "):
        return True
    return False


def git_short_sha() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "--short", "HEAD"],
            cwd=ROOT,
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
    except (FileNotFoundError, subprocess.CalledProcessError):
        return "ukjent"


def build_summary(action: str, sha: str | None = None) -> str:
    rev = sha or git_short_sha()
    verb = "Oppretter" if action == "create" else "Oppdaterer"
    return f"{verb} fra andjar/wikidata-core ({rev}); CC BY-SA 4.0, se ATTRIBUTION.md"


def compute_diff(title: str, remote_text: str, local_text: str) -> str:
    lines = difflib.unified_diff(
        remote_text.splitlines(keepends=True),
        local_text.splitlines(keepends=True),
        fromfile=f"remote/{title}",
        tofile=f"local/{title}",
    )
    return "".join(lines)


def load_manifest(export_dir: Path) -> list[dict[str, str]]:
    manifest_path = export_dir / "manifest.json"
    if not manifest_path.is_file():
        raise FileNotFoundError(f"Missing manifest.json in {export_dir}")
    return json.loads(manifest_path.read_text(encoding="utf-8"))


def load_state(state_file: Path) -> dict[str, int]:
    if not state_file.is_file():
        return {}
    data = json.loads(state_file.read_text(encoding="utf-8"))
    return {k: int(v) for k, v in data.items()}


def save_state(state_file: Path, state: dict[str, int]) -> None:
    state_file.write_text(json.dumps(state, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")


LIVE_PROTECTED_TITLES = frozenset({
    "Mal:Befolkning",
    "Mal:Befolkning/dok",
    "Mal:Medaljestatistikk",
    "Mal:Medaljestatistikk/dok",
})

# Bot-maintained Listeria pages that should be created once if missing, then left
# alone on subsequent syncs so ListeriaBot's generated rows are not overwritten.
CREATE_ONLY_TITLES = frozenset({
    "Mal:Wikidataindeks/v1/merkedager",
})


def filter_manifest(entries: list[dict[str, str]], only: list[str] | None) -> list[dict[str, str]]:
    real_entries = [e for e in entries if not is_placeholder_title(e["title"])]
    if not only:
        return [e for e in real_entries if e["title"] not in LIVE_PROTECTED_TITLES]
    out = []
    for entry in real_entries:
        title = entry["title"]
        if any(fnmatch.fnmatch(title, pat) or title == pat for pat in only):
            out.append(entry)
    return out


def fetch_remote_pages(client: httpx.Client, api_url: str, titles: list[str], batch_size: int = 50) -> dict[str, dict[str, Any]]:
    remote: dict[str, dict[str, Any]] = {}
    for i in range(0, len(titles), batch_size):
        chunk = titles[i : i + batch_size]
        resp = client.get(
            api_url,
            params={
                "action": "query",
                "prop": "revisions",
                "titles": "|".join(chunk),
                "rvprop": "ids|content|contentmodel",
                "rvslots": "main",
                "format": "json",
                "formatversion": "2",
            },
        )
        resp.raise_for_status()
        payload = resp.json()
        for page in payload.get("query", {}).get("pages", []):
            title = page.get("title", "")
            if page.get("missing"):
                continue
            revs = page.get("revisions") or []
            if not revs:
                continue
            rev = revs[0]
            slot = (rev.get("slots") or {}).get("main") or {}
            remote[title] = {
                "revid": int(rev["revid"]),
                "content": slot.get("content", ""),
                "model": slot.get("contentmodel", ""),
            }
    return remote


def plan_sync(
    entries: list[dict[str, str]],
    export_dir: Path,
    remote_pages: dict[str, dict[str, Any]],
    state: dict[str, int],
    infobox_prefix: str = DEFAULT_PREFIX,
    force: bool = False,
) -> list[dict[str, Any]]:
    plan: list[dict[str, Any]] = []
    for entry in entries:
        title = entry["title"]
        if not is_allowed_title(title, infobox_prefix=infobox_prefix):
            raise ValueError(f"Blocked by sync allowlist: {title}")
        local_text = (export_dir / entry["file"]).read_text(encoding="utf-8")
        local_model = entry["model"]
        remote = remote_pages.get(title)

        if remote is None:
            plan.append({
                "action": "create",
                "title": title,
                "model": local_model,
                "content": local_text,
                "baserevid": None,
                "diff": compute_diff(title, "", local_text),
            })
            continue

        remote_text = remote["content"]
        remote_revid = remote["revid"]
        if (title in CREATE_ONLY_TITLES and not force) or (
            remote_text.rstrip("\n") == local_text.rstrip("\n")
            and (not remote.get("model") or remote["model"] == local_model)
        ):
            plan.append({
                "action": "unchanged",
                "title": title,
                "model": local_model,
                "content": local_text,
                "baserevid": remote_revid,
                "diff": "",
            })
            continue

        last_revid = state.get(title)
        if not force and last_revid is not None and remote_revid != last_revid:
            plan.append({
                "action": "conflict",
                "title": title,
                "model": local_model,
                "content": local_text,
                "baserevid": remote_revid,
                "last_revid": last_revid,
                "diff": compute_diff(title, remote_text, local_text),
            })
            continue

        plan.append({
            "action": "update",
            "title": title,
            "model": local_model,
            "content": local_text,
            "baserevid": remote_revid,
            "diff": compute_diff(title, remote_text, local_text),
        })
    return plan


def login_bot(client: httpx.Client, api_url: str, username: str, password: str) -> str:
    """Authenticate with BotPassword and return a CSRF token."""
    tok_resp = client.get(
        api_url,
        params={"action": "query", "meta": "tokens", "type": "login", "format": "json", "formatversion": "2"},
    )
    tok_resp.raise_for_status()
    login_token = tok_resp.json()["query"]["tokens"]["logintoken"]

    login_resp = client.post(
        api_url,
        data={
            "action": "login",
            "lgname": username,
            "lgpassword": password,
            "lgtoken": login_token,
            "format": "json",
            "formatversion": "2",
        },
    )
    login_resp.raise_for_status()
    login_data = login_resp.json().get("login", {})
    if login_data.get("result") != "Success":
        raise RuntimeError(f"Login failed: {login_data.get('result')} ({login_data.get('reason', '')})")

    csrf_resp = client.get(
        api_url,
        params={"action": "query", "meta": "tokens", "type": "csrf", "format": "json", "formatversion": "2"},
    )
    csrf_resp.raise_for_status()
    return csrf_resp.json()["query"]["tokens"]["csrftoken"]


def apply_sync(
    client: httpx.Client,
    api_url: str,
    plan: list[dict[str, Any]],
    state: dict[str, int],
    csrf_token: str,
    *,
    delay: float = 2.0,
    bot: bool = False,
    sha: str | None = None,
    infobox_prefix: str = DEFAULT_PREFIX,
    sleep_fn=time.sleep,
) -> dict[str, int]:
    """Execute planned creates/updates and return updated revid state."""
    new_state = dict(state)
    rev_sha = sha or git_short_sha()
    pending = [item for item in plan if item["action"] in ("create", "update")]
    for idx, item in enumerate(pending):
        title = item["title"]
        if not is_allowed_title(title, infobox_prefix=infobox_prefix):
            raise ValueError(f"Blocked by sync allowlist: {title}")
        data: dict[str, str] = {
            "action": "edit",
            "title": title,
            "text": item["content"],
            "contentmodel": item["model"],
            "summary": build_summary(item["action"], rev_sha),
            "token": csrf_token,
            "format": "json",
            "formatversion": "2",
        }
        if item.get("baserevid") is not None:
            data["baserevid"] = str(item["baserevid"])
        if bot:
            data["bot"] = "1"
        resp = client.post(api_url, data=data)
        resp.raise_for_status()
        payload = resp.json()
        if "error" in payload:
            err = payload["error"]
            raise RuntimeError(f"Edit failed for {title}: {err.get('code')} - {err.get('info')}")
        edit_info = payload.get("edit", {})
        if edit_info.get("result") != "Success":
            raise RuntimeError(f"Edit rejected for {title}: {edit_info}")
        if "newrevid" in edit_info:
            new_state[title] = int(edit_info["newrevid"])
        if delay > 0 and idx < len(pending) - 1:
            sleep_fn(delay)
    return new_state


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Sync exported wikidata-core pages to no.wikipedia.org.")
    parser.add_argument("--export-dir", default=None, help="Directory with manifest.json (default: export/<prefix>)")
    parser.add_argument("--rebuild", action="store_true", help="Rebuild export bundle before syncing")
    parser.add_argument("--prefix", default=DEFAULT_PREFIX, help="Infobox prefix (default: InfoboksV2)")
    parser.add_argument("--dry-run", action="store_true", default=True, help="Print planned changes and diffs without editing (default)")
    parser.add_argument("--apply", action="store_true", help="Apply edits to the wiki (disables dry-run)")
    parser.add_argument("--force", action="store_true", help="Overwrite pages even if remote revid changed since last sync")
    parser.add_argument("--delay", type=float, default=2.0, help="Seconds to wait between edits (default: 2.0)")
    parser.add_argument("--state-file", default=str(ROOT / ".sync_state.json"), help="Path to sync state JSON")
    parser.add_argument("--api", default=DEFAULT_API, help="MediaWiki Action API URL")
    parser.add_argument("--only", action="append", default=[], help="Glob/exact title filter (repeatable)")
    parser.add_argument("--demo-base", default=None, help="Include 7 showcase subpages under this Bruker: base title when building export")
    parser.add_argument("--bot", action="store_true", help="Mark edits with bot=1")
    args = parser.parse_args(argv)

    export_dir = Path(args.export_dir) if args.export_dir else (ROOT / "export" / args.prefix)
    if not export_dir.is_absolute():
        export_dir = ROOT / export_dir

    if args.rebuild or args.demo_base or not (export_dir / "manifest.json").is_file():
        export_wiki(export_dir, prefix_map={"Infoboks": args.prefix}, mode="full", prefix=args.prefix, demo_base=args.demo_base)

    entries = filter_manifest(load_manifest(export_dir), args.only)
    if not entries:
        print("No pages matched filter.")
        return 0

    for entry in entries:
        if not is_allowed_title(entry["title"], infobox_prefix=args.prefix):
            print(f"ERROR: Refusing disallowed title: {entry['title']}", file=sys.stderr)
            return 2

    state_file = Path(args.state_file)
    state = load_state(state_file)
    headers = {"User-Agent": USER_AGENT}

    with httpx.Client(headers=headers, timeout=30.0) as client:
        remote = fetch_remote_pages(client, args.api, [e["title"] for e in entries])
        plan = plan_sync(entries, export_dir, remote, state, infobox_prefix=args.prefix, force=args.force)

        counts = {"create": 0, "update": 0, "unchanged": 0, "conflict": 0}
        for item in plan:
            counts[item["action"]] += 1
            if item["action"] in ("create", "update", "conflict"):
                print(f"[{item['action'].upper()}] {item['title']} ({item['model']})")
                if item["action"] == "conflict":
                    print(f"  Remote revid {item['baserevid']} != last synced {item['last_revid']} (use --force to override)")
                if item["diff"]:
                    print(item["diff"], end="" if item["diff"].endswith("\n") else "\n")

        print(
            f"Summary: {counts['create']} create, {counts['update']} update, "
            f"{counts['unchanged']} unchanged, {counts['conflict']} conflict."
        )

        if not args.apply:
            print("Dry run only — no edits were submitted.")
            return 1 if counts["conflict"] else 0

        if counts["conflict"]:
            print("ERROR: Aborting due to conflicts (rerun with --force to override).", file=sys.stderr)
            return 1

        if counts["create"] == 0 and counts["update"] == 0:
            print("Everything is up to date.")
            return 0

        username = os.environ.get("NOWIKI_USER")
        password = os.environ.get("NOWIKI_PASSWORD")
        if not username or not password:
            print("ERROR: Set NOWIKI_USER and NOWIKI_PASSWORD environment variables for --apply.", file=sys.stderr)
            return 2

        csrf = login_bot(client, args.api, username, password)
        new_state = apply_sync(
            client,
            args.api,
            plan,
            state,
            csrf,
            delay=args.delay,
            bot=args.bot,
            infobox_prefix=args.prefix,
        )
        save_state(state_file, new_state)
        print(f"Applied {counts['create'] + counts['update']} edit(s); saved state to {state_file}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
