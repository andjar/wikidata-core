"""Simulation of MediaWiki Extension:Cite for end-to-end == Referanser == testing."""

from __future__ import annotations

import html
import re
from dataclasses import dataclass, field


class CiteError(ValueError):
    """Raised when Extension:Cite encounters invalid or conflicting <ref> definitions."""


STRIP_RE = re.compile(r"\x7f'\"`UNIQ--(ref|templatestyles|nowiki)-(\d+)-QINU`\"'\x7f")
INLINE_REF_RE = re.compile(
    r"<ref(?P<attrs>(?:\s+[^<>]*?)?)\s*(?:/>|>(?P<body>.*?)</ref>)",
    re.DOTALL | re.IGNORECASE,
)
ATTR_RE = re.compile(r"""(\w+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>/]+))""")
REFLIST_RE = re.compile(r"<references\s*/?>|\{\{\s*[Rr]eferanser\s*(?:\|[^}]*)?\}\}")


@dataclass
class CiteEntry:
    number: int
    name: str | None
    group: str
    content: str
    backlinks: list[str] = field(default_factory=list)


@dataclass
class CiteRenderResult:
    html: str
    references_html: str
    entries: list[CiteEntry]
    inline_markers: list[str]
    templatestyles: list[str]


def _parse_attrs(attr_str: str) -> dict[str, str]:
    attrs: dict[str, str] = {}
    for m in ATTR_RE.finditer(attr_str or ""):
        key = m.group(1).lower()
        val = m.group(2) if m.group(2) is not None else (m.group(3) if m.group(3) is not None else m.group(4))
        attrs[key] = val or ""
    return attrs


def _alpha_label(idx: int) -> str:
    """Convert 0-based backlink index to a, b, ..., z, aa, ab..."""
    letters = []
    n = idx
    while True:
        letters.append(chr(ord("a") + (n % 26)))
        n = n // 26 - 1
        if n < 0:
            break
    return "".join(reversed(letters))


def render_citations(
    wikitext_or_html: str,
    strip_markers: dict[str, tuple[str, str, dict[str, str]]] | None = None,
) -> CiteRenderResult:
    """
    Resolve UNIQ--ref-...-QINU strip markers and inline <ref> tags into numbered
    <sup> markers and a rendered <ol class="references"> list at <references /> / {{Referanser}}.
    """
    strip_markers = strip_markers or {}
    entries: list[CiteEntry] = []
    by_key: dict[tuple[str, str], CiteEntry] = {}
    inline_markers: list[str] = []
    templatestyles: list[str] = []

    def register_ref(content: str, attrs: dict[str, str]) -> str:
        name = attrs.get("name") or None
        group = attrs.get("group", "")
        content = content or ""

        if name is not None:
            key = (group, name)
            existing = by_key.get(key)
            if existing is not None:
                if content and existing.content and content != existing.content:
                    raise CiteError(
                        f'Siteringsfeil: Ugyldig <ref>-tagg; navnet «{name}» er definert flere ganger med ulikt innhold'
                    )
                if content and not existing.content:
                    existing.content = content
                entry = existing
            else:
                entry = CiteEntry(
                    number=len(entries) + 1,
                    name=name,
                    group=group,
                    content=content,
                )
                entries.append(entry)
                by_key[key] = entry
        else:
            if not content:
                raise CiteError("Siteringsfeil: Tom <ref>-tagg uten navn")
            entry = CiteEntry(
                number=len(entries) + 1,
                name=None,
                group=group,
                content=content,
            )
            entries.append(entry)

        occ_idx = len(entry.backlinks)
        ref_id = f"cite_ref-{entry.name or entry.number}_{entry.number}-{occ_idx}"
        note_id = f"cite_note-{entry.name or entry.number}-{entry.number}"
        entry.backlinks.append(ref_id)

        marker = (
            f'<sup id="{html.escape(ref_id)}" class="reference">'
            f'<a href="#{html.escape(note_id)}">'
            f'<span class="cite-bracket">[</span>{entry.number}<span class="cite-bracket">]</span>'
            f"</a></sup>"
        )
        inline_markers.append(marker)
        return marker

    def replace_strip(match: re.Match[str]) -> str:
        token = match.group(0)
        kind = match.group(1)
        payload = strip_markers.get(token)
        if payload is None:
            return token
        tag_name, content, attrs = payload
        if kind == "templatestyles":
            templatestyles.append(attrs.get("src", ""))
            return ""
        if kind == "nowiki":
            return html.escape(content)
        if tag_name == "ref":
            return register_ref(content, attrs)
        return content

    # Step 1: Resolve strip markers in exact document order
    pass1 = STRIP_RE.sub(replace_strip, wikitext_or_html)

    # Step 2: Resolve inline <ref>...</ref> or <ref name="..."/> tags in exact document order
    pass2 = INLINE_REF_RE.sub(
        lambda m: register_ref(m.group("body") or "", _parse_attrs(m.group("attrs") or "")),
        pass1,
    )

    # Validate no named ref was left with empty content
    for entry in entries:
        if not entry.content.strip():
            raise CiteError(f'Siteringsfeil: <ref>-tagg med navnet «{entry.name}» mangler innhold')

    # Step 3: Render <ol class="references">...</ol>
    li_items: list[str] = []
    for entry in entries:
        note_id = f"cite_note-{entry.name or entry.number}-{entry.number}"
        if len(entry.backlinks) == 1:
            backlink_html = (
                f'<span class="mw-cite-backlink">'
                f'<a href="#{html.escape(entry.backlinks[0])}"><b>^</b></a>'
                f"</span>"
            )
        else:
            links = " ".join(
                f'<a href="#{html.escape(bid)}"><sup><i><b>{_alpha_label(i)}</b></i></sup></a>'
                for i, bid in enumerate(entry.backlinks)
            )
            backlink_html = f'<span class="mw-cite-backlink">^ {links}</span>'

        li_items.append(
            f'<li id="{html.escape(note_id)}">{backlink_html} '
            f'<span class="reference-text">{entry.content}</span></li>'
        )

    references_html = '<ol class="references">\n' + "\n".join(li_items) + "\n</ol>" if li_items else ""

    if REFLIST_RE.search(pass2):
        final_html = REFLIST_RE.sub(lambda _: references_html, pass2)
    else:
        final_html = pass2

    return CiteRenderResult(
        html=final_html,
        references_html=references_html,
        entries=entries,
        inline_markers=inline_markers,
        templatestyles=templatestyles,
    )
