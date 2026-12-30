"""Offline MediaWiki 1.48 Scribunto Lua 5.1 runtime & Wikibase telemetry harness."""

from __future__ import annotations

import calendar
import hashlib
import html as py_html
import json
import re
import time
import urllib.parse
from dataclasses import dataclass, field
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any, Callable

import lupa.lua51 as lua51

from .cite import CiteRenderResult, render_citations

DEFAULT_WIKI_DIR = Path(__file__).resolve().parent.parent / "wiki"
VALID_ENTITY_ID_RE = re.compile(r"^[QP][1-9]\d*$")


_NOWIKI_CHARS = {
    '"': "&#34;", "&": "&#38;", "'": "&#39;", "<": "&#60;", "=": "&#61;", ">": "&#62;",
    "[": "&#91;", "]": "&#93;", "{": "&#123;", "|": "&#124;", "}": "&#125;",
}


def is_valid_entity_id(eid: Any) -> bool:
    return isinstance(eid, str) and bool(VALID_ENTITY_ID_RE.match(eid))

_IUCN_STATUS_NAMES_NO = {
    "EX": "Utryddet",
    "EW": "Utryddet i vill tilstand",
    "RE": "Regionalt utdødd",
    "CR": "Kritisk truet",
    "EN": "Sterkt truet",
    "VU": "Sårbar",
    "NT": "Nær truet",
    "LC": "Livskraftig",
    "DD": "Data mangler",
    "NE": "Ikke vurdert",
    "NA": "Ikke egnet",
}


def _expand_rodliste_template(kode: str, versjon: str = "3.1") -> str:
    """Reproduce no.wikipedia.org's Mal:Rødliste output (Commons SVG diagram + linked text)."""
    code = (kode or "LC").strip()
    ver = (versjon or "3.1").strip()
    label = _IUCN_STATUS_NAMES_NO.get(code, code)

    if ver == "no":
        if code in ("RE", "EW", "CR", "EN", "VU", "NT", "LC"):
            diagram = f"[[Fil:Status_iucn3.1_reg-{code}-no.svg|240px|alt={label}]]<br />"
        elif code == "DD":
            diagram = "[[Fil:Status_none_DD.svg|240px|alt=Data mangler]]<br />"
        elif code == "NE":
            diagram = "<small>(arten er ikke vurdert av [[Artsdatabanken]])</small><br />"
        elif code == "NA":
            diagram = "<small>(arten er ikke egnet for vurdering av [[Artsdatabanken]])</small><br />"
        else:
            diagram = ""
        target = "Norsk rødliste for arter#Gjeldende kategorier og kriterier"
        return f"{diagram}{code} &mdash; [[{target}|''{label}'']]"

    if code in ("EX", "EW", "CR", "EN", "VU", "NT", "LC"):
        diagram = f"[[Fil:Status_iucn3.1_{code}-no.svg|240px|alt={label}]]<br />"
    elif code in ("DD", "NE"):
        diagram = f"[[Fil:Status_none_{code}.svg|240px|alt={label}]]<br />"
    else:
        diagram = ""
    target = "IUCNs rødliste#Gjeldende rødlistekategorier"
    return f"<small>'''ver {ver}'''</small> {diagram}{code} &mdash; [[{target}|''{label}'']]"


def to_lua(lua: lua51.LuaRuntime, val: Any) -> Any:
    """Recursively convert Python dicts/lists into real native Lua tables."""
    if isinstance(val, dict):
        return lua.table_from({k: to_lua(lua, v) for k, v in val.items()})
    if isinstance(val, (list, tuple)):
        return lua.table_from([to_lua(lua, item) for item in val])
    return val


def from_lua(val: Any) -> Any:
    """Convert a Lua table back to Python dict/list where needed."""
    if lupa_is_table(val):
        keys = list(val.keys())
        if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
            return [from_lua(val[i]) for i in range(1, len(keys) + 1)]
        return {k: from_lua(val[k]) for k in keys}
    return val


def lupa_is_table(val: Any) -> bool:
    return lua51.lua_type(val) == "table"


def _fnv1_64(data: bytes) -> str:
    h = 0xCBF29CE484222325
    prime = 0x100000001B3
    mask = 0xFFFFFFFFFFFFFFFF
    for b in data:
        h = (h * prime) & mask
        h ^= b
    return f"{h:016x}"


def _format_num_nb(val: Any) -> str:
    """Format numbers according to MediaWiki nb locale (minimumGroupingDigits = 2).

    Mirrors Scribunto's Language:formatNum type check (number expected).
    """
    if not isinstance(val, (int, float)) or isinstance(val, bool):
        raise RuntimeError(f"bad argument #1 to 'formatNum' (number expected, got {type(val).__name__})")
    if isinstance(val, float) and val.is_integer():
        s = str(int(val))
    else:
        s = str(val)
        if "e" in s.lower():
            s = f"{val:f}".rstrip("0").rstrip(".") or "0"
    neg = s.startswith("-")
    raw = s.lstrip("+-")
    if "." in raw:
        int_part, dec_part = raw.split(".", 1)
    else:
        int_part, dec_part = raw, ""
    if len(int_part) >= 5:
        groups = []
        while int_part:
            groups.append(int_part[-3:])
            int_part = int_part[:-3]
        int_formatted = "\u00a0".join(reversed(groups))
    else:
        int_formatted = int_part
    out = ("−" if neg else "") + int_formatted
    if dec_part:
        out += "," + dec_part
    return out


def _normalize_module_relpath(name: str) -> list[Path]:
    """Map MediaWiki 'Modul:...' name to candidate relative file paths."""
    clean = name
    for prefix in ("Modul:", "Module:", "Mal:"):
        if clean.startswith(prefix):
            clean = clean[len(prefix) :]
            break

    def ascii_norm(s: str) -> str:
        return (
            s.replace("ø", "o")
            .replace("Ø", "O")
            .replace("å", "aa")
            .replace("Å", "Aa")
            .replace("æ", "ae")
            .replace("Æ", "Ae")
            .replace(" ", "_")
        )

    candidates = [
        Path(clean + ".lua"),
        Path(clean.replace(" ", "_") + ".lua"),
        Path(ascii_norm(clean) + ".lua"),
        Path(ascii_norm(clean).replace("/", "_") + ".lua"),
    ]
    return candidates


def _normalize_json_relpath(name: str) -> list[Path]:
    clean = name
    for prefix in ("Modul:", "Module:"):
        if clean.startswith(prefix):
            clean = clean[len(prefix) :]
            break
    if clean.endswith(".json"):
        clean = clean[:-5]
    return [
        Path(clean + ".json"),
        Path(clean.replace(" ", "_") + ".json"),
    ]


def _extract_entity_id_from_snak(snak: dict[str, Any]) -> str | None:
    if snak.get("snaktype") != "value":
        return None
    dv = snak.get("datavalue") or {}
    val = dv.get("value")
    if isinstance(val, dict):
        return val.get("id")
    return None


@dataclass
class WikibaseStore:
    """In-memory Wikibase repository with aspect-level telemetry."""

    entities: dict[str, dict[str, Any]] = field(default_factory=dict)
    current_qid: str | None = None
    resource_limit_qids: set[str] = field(default_factory=set)
    allow_get_entity: bool = False
    entity_access_limit: int = 500

    # Telemetry
    entity_usage: set[tuple[str, str]] = field(default_factory=set)
    accessed_entities: set[str] = field(default_factory=set)
    wikibase_calls: int = 0

    def record_entity_access(self, eid: str) -> None:
        if not is_valid_entity_id(eid):
            raise RuntimeError(f"Invalid Wikibase entity ID: '{eid}'")
        if eid not in self.accessed_entities:
            if len(self.accessed_entities) >= self.entity_access_limit:
                raise RuntimeError(
                    f"Wikibase entity access limit exceeded ({self.entity_access_limit} entities, failing on {eid})"
                )
            self.accessed_entities.add(eid)

    def add_entity(
        self,
        qid: str,
        *,
        labels: dict[str, str] | None = None,
        claims: dict[str, list[dict[str, Any]]] | None = None,
        sitelinks: dict[str, str] | None = None,
        descriptions: dict[str, str] | None = None,
    ) -> None:
        self.entities[qid] = {
            "id": qid,
            "labels": {lang: {"language": lang, "value": val} for lang, val in (labels or {}).items()},
            "claims": claims or {},
            "sitelinks": {site: {"site": site, "title": title} for site, title in (sitelinks or {}).items()},
            "descriptions": {lang: {"language": lang, "value": val} for lang, val in (descriptions or {}).items()},
        }

    def get_all_statements(self, qid: str, pid: str) -> list[dict[str, Any]]:
        self.record_entity_access(qid)
        self.wikibase_calls += 1
        self.entity_usage.add((qid, f"C.{pid}"))
        ent = self.entities.get(qid)
        if not ent:
            return []
        return list((ent.get("claims") or {}).get(pid, []))

    def get_best_statements(self, qid: str, pid: str) -> list[dict[str, Any]]:
        stmts = self.get_all_statements(qid, pid)
        non_dep = [s for s in stmts if s.get("rank", "normal") != "deprecated"]
        preferred = [s for s in non_dep if s.get("rank") == "preferred"]
        return preferred if preferred else non_dep

    def get_label_with_lang(self, qid: str, lang_chain: tuple[str, ...] = ("nb", "no", "nn", "mul", "en", "sv", "da")) -> tuple[str | None, str | None]:
        if not is_valid_entity_id(qid):
            raise RuntimeError(f"Invalid Wikibase entity ID: '{qid}'")
        self.wikibase_calls += 1
        ent = self.entities.get(qid)
        if not ent:
            self.entity_usage.add((qid, "L.nb"))
            return None, None
        labels = ent.get("labels") or {}
        for lang in lang_chain:
            if lang in labels:
                self.entity_usage.add((qid, f"L.{lang}"))
                return labels[lang]["value"], lang
        for lang, obj in labels.items():
            self.entity_usage.add((qid, f"L.{lang}"))
            return obj["value"], lang
        self.entity_usage.add((qid, "L.nb"))
        return None, None

    def get_label_by_lang(self, qid: str, lang: str) -> str | None:
        if not is_valid_entity_id(qid):
            raise RuntimeError(f"Invalid Wikibase entity ID: '{qid}'")
        self.wikibase_calls += 1
        self.entity_usage.add((qid, f"L.{lang}"))
        ent = self.entities.get(qid)
        if not ent:
            return None
        lbl = (ent.get("labels") or {}).get(lang)
        return lbl["value"] if lbl else None

    def get_sitelink(self, qid: str, global_site_id: str = "nowiki") -> str | None:
        if not is_valid_entity_id(qid):
            raise RuntimeError(f"Invalid Wikibase entity ID: '{qid}'")
        self.wikibase_calls += 1
        self.entity_usage.add((qid, "S"))
        ent = self.entities.get(qid)
        if not ent:
            return None
        sl = (ent.get("sitelinks") or {}).get(global_site_id)
        return sl["title"] if sl else None

    def get_referenced_entity_id(self, from_id: str, prop_id: str, to_ids: list[str], max_depth: int = 4) -> str | bool | None:
        self.record_entity_access(from_id)
        self.wikibase_calls += 1
        self.entity_usage.add((from_id, f"C.{prop_id}"))
        if from_id in self.resource_limit_qids:
            return False
        targets = set(to_ids)
        visited: set[str] = set()
        frontier = [from_id]
        depth = 0
        while frontier and depth < max_depth:
            next_frontier: list[str] = []
            for cur in frontier:
                if cur in visited:
                    continue
                visited.add(cur)
                for stmt in self.get_best_statements(cur, prop_id):
                    target = _extract_entity_id_from_snak(stmt.get("mainsnak") or {})
                    if not target:
                        continue
                    if target in targets:
                        return target
                    next_frontier.append(target)
                # Also follow P279 subclass chain after first P31 hop
                if depth > 0:
                    for stmt in self.get_best_statements(cur, "P279"):
                        target = _extract_entity_id_from_snak(stmt.get("mainsnak") or {})
                        if not target:
                            continue
                        if target in targets:
                            return target
                        next_frontier.append(target)
            frontier = next_frontier
            depth += 1
        return None


_MW_HTML_LUA = r"""
local VOID_TAGS = {
    area = true, base = true, br = true, col = true, embed = true,
    hr = true, img = true, input = true, link = true, meta = true,
    param = true, source = true, track = true, wbr = true,
}

local function escapeAttr(s)
    s = tostring(s)
    s = s:gsub('&', '&amp;')
    s = s:gsub('"', '&quot;')
    s = s:gsub('<', '&lt;')
    s = s:gsub('>', '&gt;')
    return s
end

local HtmlBuilder = {}
HtmlBuilder.__index = HtmlBuilder

local function newNode(tagName, parent)
    return setmetatable({
        _tagName = tagName,
        _parent = parent,
        _attrs = {},
        _attrOrder = {},
        _classes = {},
        _classSet = {},
        _styles = {},
        _styleOrder = {},
        _nodes = {},
    }, HtmlBuilder)
end

function HtmlBuilder:tag(tagName)
    local child = newNode(tagName, self)
    table.insert(self._nodes, child)
    return child
end

function HtmlBuilder:addClass(cls)
    if not cls or cls == '' then return self end
    for c in tostring(cls):gmatch('%S+') do
        if not self._classSet[c] then
            self._classSet[c] = true
            table.insert(self._classes, c)
        end
    end
    return self
end

function HtmlBuilder:attr(name, val)
    if type(name) == 'table' then
        for k, v in pairs(name) do
            self:attr(k, v)
        end
        return self
    end
    if val == nil then
        self._attrs[name] = nil
        return self
    end
    if self._attrs[name] == nil then
        table.insert(self._attrOrder, name)
    end
    self._attrs[name] = tostring(val)
    return self
end

function HtmlBuilder:css(name, val)
    if type(name) == 'table' then
        for k, v in pairs(name) do
            self:css(k, v)
        end
        return self
    end
    if val ~= nil then
        if self._styles[name] == nil then
            table.insert(self._styleOrder, name)
        end
        self._styles[name] = tostring(val)
    end
    return self
end

function HtmlBuilder:wikitext(...)
    for i = 1, select('#', ...) do
        local v = select(i, ...)
        if v ~= nil and v ~= '' then
            table.insert(self._nodes, tostring(v))
        end
    end
    return self
end

function HtmlBuilder:node(other)
    if other ~= nil then
        table.insert(self._nodes, other)
    end
    return self
end

function HtmlBuilder:newline()
    table.insert(self._nodes, '\n')
    return self
end

function HtmlBuilder:done()
    return self._parent or self
end

function HtmlBuilder:allDone()
    local cur = self
    while cur._parent do
        cur = cur._parent
    end
    return cur
end

function HtmlBuilder:__tostring()
    if not self._tagName or self._tagName == '' then
        local out = {}
        for _, n in ipairs(self._nodes) do
            table.insert(out, tostring(n))
        end
        return table.concat(out)
    end

    local attrs = {}
    if #self._classes > 0 then
        table.insert(attrs, 'class="' .. escapeAttr(table.concat(self._classes, ' ')) .. '"')
    end
    for _, k in ipairs(self._attrOrder) do
        local v = self._attrs[k]
        if v ~= nil and k ~= 'class' and k ~= 'style' then
            table.insert(attrs, k .. '="' .. escapeAttr(v) .. '"')
        end
    end
    -- Like Scribunto's mw.html: style comes after the other attributes
    if #self._styleOrder > 0 then
        local st = {}
        for _, k in ipairs(self._styleOrder) do
            if self._styles[k] ~= nil then
                table.insert(st, k .. ':' .. self._styles[k])
            end
        end
        if #st > 0 then
            table.insert(attrs, 'style="' .. escapeAttr(table.concat(st, ';')) .. '"')
        end
    end

    local openTag = '<' .. self._tagName
    if #attrs > 0 then
        openTag = openTag .. ' ' .. table.concat(attrs, ' ')
    end
    if VOID_TAGS[self._tagName] then
        return openTag .. ' />'
    end
    local inner = {}
    for _, n in ipairs(self._nodes) do
        table.insert(inner, tostring(n))
    end
    return openTag .. '>' .. table.concat(inner) .. '</' .. self._tagName .. '>'
end

mw = mw or {}
mw.html = {
    create = function(tagName)
        return newNode(tagName, nil)
    end
}
"""


class ScribuntoEnv:
    """Isolated Scribunto Lua 5.1 runtime with Wikibase mocks & Extension:Cite integration."""

    def __init__(
        self,
        *,
        store: WikibaseStore | None = None,
        wiki_dir: Path | None = None,
        content_language: str = "nb",
        site_id: str | None = None,
        page_title: str = "Edvard Munch",
        namespace: int = 0,
        page_content: str = "== Referanser ==\n{{Referanser}}",
        current_date: tuple[int, int, int] = (2026, 12, 16),
        template_expander: Callable[[str, dict[str, str]], str] | None = None,
        existing_pages: set[str] | list[str] | None = None,
        pages: dict[str, str] | None = None,
    ) -> None:
        self.wiki_dir = Path(wiki_dir or DEFAULT_WIKI_DIR)
        self.store = store or WikibaseStore()
        self.page_title = page_title
        self.namespace = namespace
        self.page_content = page_content
        self.current_date = current_date
        self.template_expander = template_expander
        self.existing_pages = set(existing_pages or ())
        # Innhold for andre sider enn den gjeldende (mw.title.new(x):getContent()), f.eks. datasider
        self.pages: dict[str, str] = dict(pages or {})

        self.warnings: list[str] = []
        self.logs: list[str] = []
        self.strip_markers: dict[str, tuple[str, str, dict[str, str]]] = {}
        self._strip_seq = 0
        self.json_cache: dict[str, Any] = {}
        self.load_json_calls: dict[str, int] = {}
        self.load_data_cache: dict[str, Any] = {}
        self.expand_template_calls: list[tuple[str, dict[str, str]]] = []
        self.last_lua_ms: float = 0.0

        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        self._setup_runtime(content_language, site_id)

    def _setup_runtime(self, content_language: str, site_id: str | None) -> None:
        lua = self.lua

        # Install Lua 5.1 package.loaders entry for Modul:*
        def py_module_loader(mod_name: str) -> Any:
            if not isinstance(mod_name, str):
                return f"invalid module name: {mod_name}"
            for rel in _normalize_module_relpath(mod_name):
                candidate = self.wiki_dir / "Modul" / rel
                if candidate.is_file():
                    src = candidate.read_text(encoding="utf-8")
                    # Compile via Lua load
                    return src, str(candidate)
            return None, f"module '{mod_name}' not found under {self.wiki_dir / 'Modul'}"

        lua.globals()["_py_resolve_module"] = py_module_loader
        lua.execute(
            """
            table.insert(package.loaders, 2, function(modname)
                local src, info = _py_resolve_module(modname)
                if not src then
                    return '\\n\\t' .. tostring(info)
                end
                local fn, err = loadstring(src, '@' .. tostring(info))
                if not fn then
                    error('Syntax error in ' .. tostring(modname) .. ': ' .. tostring(err))
                end
                return fn
            end)
            """
        )

        # Install mw.html and deterministic os.date in Lua (Scribunto has no mw.date!)
        def os_date(fmt: str = "%c", ts: Any = None) -> Any:
            if ts is not None:
                dt = datetime.fromtimestamp(float(ts), tz=timezone.utc)
            else:
                y, m, d = self.current_date
                dt = datetime(y, m, d, tzinfo=timezone.utc)
            fmt_s = str(fmt or "%c")
            if fmt_s.startswith("!"):
                fmt_s = fmt_s[1:]
            if fmt_s == "*t":
                tt = dt.timetuple()
                return lua.table_from(
                    {
                        "year": tt.tm_year,
                        "month": tt.tm_mon,
                        "day": tt.tm_mday,
                        "hour": tt.tm_hour,
                        "min": tt.tm_min,
                        "sec": tt.tm_sec,
                        "yday": tt.tm_yday,
                        "wday": ((tt.tm_wday + 1) % 7) + 1,
                        "isdst": False,
                    }
                )
            return dt.strftime(fmt_s)

        lua.globals()["os"]["date"] = os_date
        lua.execute(_MW_HTML_LUA)

        # mw.loadJsonData / mw.loadData / mw.clone / mw.addWarning / mw.log
        def load_json_data(page_name: str) -> Any:
            self.load_json_calls[page_name] = self.load_json_calls.get(page_name, 0) + 1
            if page_name in self.json_cache:
                return self.json_cache[page_name]
            for rel in _normalize_json_relpath(page_name):
                candidate = self.wiki_dir / "Modul" / rel
                if candidate.is_file():
                    data = json.loads(candidate.read_text(encoding="utf-8"))
                    tbl = to_lua(lua, data)
                    self.json_cache[page_name] = tbl
                    return tbl
            raise FileNotFoundError(f"JSON data page not found: {page_name}")

        def load_data(mod_name: str) -> Any:
            if mod_name not in self.load_data_cache:
                self.load_data_cache[mod_name] = lua.globals().require(mod_name)
            return self.load_data_cache[mod_name]

        def add_warning(msg: str) -> None:
            self.warnings.append(str(msg))

        def mw_log(*args: Any) -> None:
            self.logs.append("\t".join(str(a) for a in args))

        # mw.hash
        def hash_value(algo: str, val: str) -> str:
            algo_l = str(algo).lower()
            raw = str(val).encode("utf-8")
            if algo_l == "fnv164":
                return _fnv1_64(raw)
            if algo_l in hashlib.algorithms_available:
                return hashlib.new(algo_l, raw).hexdigest()
            raise ValueError(f"Unsupported hash algorithm: {algo}")

        def list_algorithms() -> Any:
            return to_lua(lua, ["md5", "sha1", "sha256", "fnv164"])

        # mw.text
        def text_trim(s: Any, charset: str | None = None) -> str:
            txt = "" if s is None else str(s)
            return txt.strip(charset) if charset else txt.strip()

        def text_nowiki(s: str) -> str:
            # Mirrors Scribunto's mw.text.nowiki (mw.text.lua): character entities for wikitext
            # specials, line-start markup, "----", "__", "://" and ISBN/RFC/PMID magic links.
            txt = re.sub(r"""["&'<=>\[\]{|}]""", lambda m: _NOWIKI_CHARS[m.group(0)], str(s))
            txt = "\n" + txt
            txt = re.sub(r"[\r\n][#*:; \t]", lambda m: m.group(0)[0] + "&#%d;" % ord(m.group(0)[1]), txt)
            txt = re.sub(r"([\r\n])----", r"\1&#45;---", txt)
            txt = txt[1:]
            txt = txt.replace("__", "&#95;_")
            txt = txt.replace("://", "&#58;//")
            txt = re.sub(r"(ISBN|RFC|PMID)(\s)", lambda m: m.group(1) + "&#%d;" % ord(m.group(2)), txt)
            return txt

        def text_encode(s: str) -> str:
            return py_html.escape(str(s), quote=True)

        def text_decode(s: str) -> str:
            return py_html.unescape(str(s))

        def text_json_decode(s: str) -> Any:
            return to_lua(lua, json.loads(str(s)))

        def text_json_encode(tbl: Any, flags: int = 0) -> str:
            return json.dumps(from_lua(tbl), ensure_ascii=False)

        # mw.ustring (UTF-8 aware helpers)
        def u_len(s: str) -> int:
            return len(str(s))

        def u_sub(s: str, i: int, j: int | None = None) -> str:
            txt = str(s)
            start = (i - 1) if i > 0 else max(0, len(txt) + i)
            if j is None:
                return txt[start:]
            end = j if j >= 0 else len(txt) + j + 1
            return txt[start:end]

        def u_lower(s: str) -> str:
            return str(s).lower()

        def u_upper(s: str) -> str:
            return str(s).upper()

        # mw.uri
        def uri_encode(s: str, enctype: str = "QUERY") -> str:
            txt = str(s)
            if str(enctype).upper() == "PATH":
                return urllib.parse.quote(txt, safe="")
            if str(enctype).upper() == "WIKI":
                return urllib.parse.quote(txt.replace(" ", "_"), safe="/:")
            return urllib.parse.quote_plus(txt)

        def uri_decode(s: str, enctype: str = "QUERY") -> str:
            txt = str(s)
            if str(enctype).upper() in ("PATH", "WIKI"):
                return urllib.parse.unquote(txt)
            return urllib.parse.unquote_plus(txt)

        def uri_new(url_str: Any) -> Any:
            if not isinstance(url_str, str) or not url_str.strip():
                raise RuntimeError("Malformed URI")
            if re.search(r'[\s<>\[\]"{}|\\^`]', url_str) or re.search(r"%(?![0-9A-Fa-f]{2})", url_str):
                raise RuntimeError(f"Malformed URI: {url_str}")
            parsed = urllib.parse.urlparse(url_str)
            try:
                port = parsed.port
            except ValueError as exc:
                raise RuntimeError(f"Malformed URI port: {exc}") from exc
            return to_lua(
                lua,
                {
                    "protocol": parsed.scheme,
                    "host": parsed.hostname or "",
                    "port": port,
                    "path": parsed.path,
                    "queryString": parsed.query,
                    "fragment": parsed.fragment,
                },
            )

        # mw.language
        def format_num(self_lang: Any, n: Any) -> str:
            if content_language == "en":
                return format(int(n) if int(n) == n else n, ",")
            return _format_num_nb(n)

        def ucfirst(self_lang: Any, text: Any) -> str:
            t = str(text)
            return t[:1].upper() + t[1:]

        def lcfirst(self_lang: Any, text: Any) -> str:
            t = str(text)
            return t[:1].lower() + t[1:]

        maaneder_nb = ["januar", "februar", "mars", "april", "mai", "juni", "juli", "august",
                       "september", "oktober", "november", "desember"]

        def format_date(self_lang: Any, fmt: Any, date: Any = None) -> str:
            """Language:formatDate for the codes used by the modules here: j, d, n, m, F, Y."""
            m = re.match(r"^\s*(\d{4})-(\d{2})-(\d{2})", str(date or ""))
            if not m:
                raise RuntimeError(f"formatDate: unsupported date {date!r}")
            y, mo, d = int(m.group(1)), int(m.group(2)), int(m.group(3))
            if not (1 <= mo <= 12 and 1 <= d <= 31):
                raise RuntimeError(f"formatDate: invalid date {date!r}")
            kart = {"j": str(d), "d": f"{d:02d}", "n": str(mo), "m": f"{mo:02d}", "F": maaneder_nb[mo - 1], "Y": str(y)}
            import calendar
            if content_language == "en":
                kart["F"] = calendar.month_name[mo]
            date_obj = datetime(y, mo, d)
            kart.update({"z": str(date_obj.timetuple().tm_yday - 1), "L": str(int(calendar.isleap(y))),
                         "W": date_obj.strftime("%V"), "l": "mandag tirsdag onsdag torsdag fredag lørdag søndag".split()[date_obj.weekday()]})
            return "".join(kart.get(c, c) for c in str(fmt))

        # nowiki's content language is "nb" (Scribunto: mw.language.getContentLanguage():getCode())
        lang_obj = lua.table_from({"formatNum": format_num, "getCode": lambda self_lang: content_language,
                                   "ucfirst": ucfirst, "lcfirst": lcfirst, "formatDate": format_date})

        # mw.title
        def make_title_obj(title_str: str, ns: int = 0) -> Any:
            ns_names = {0: "", 10: "Mal", 828: "Modul"}
            ns_prefix = ns_names.get(ns, "")
            prefixed = f"{ns_prefix}:{title_str}" if ns_prefix else title_str
            return lua.table_from(
                {
                    "text": title_str,
                    "prefixedText": prefixed,
                    "subpageText": title_str.split("/")[-1],
                    "namespace": ns,
                    "nsText": ns_prefix,
                    "exists": prefixed in self.existing_pages or prefixed in self.pages,
                    "getContent": lambda self_t: self.pages.get(prefixed, self.page_content if title_str == self.page_title else None),
                }
            )

        # mw.wikibase
        def wb_is_valid_entity_id(eid: Any) -> bool:
            return is_valid_entity_id(eid)

        def wb_get_entity_id() -> str | None:
            return self.store.current_qid

        def wb_get_best(qid: str, pid: str) -> Any:
            return to_lua(lua, self.store.get_best_statements(str(qid), str(pid)))

        def wb_get_all(qid: str, pid: str) -> Any:
            return to_lua(lua, self.store.get_all_statements(str(qid), str(pid)))

        chain = tuple(dict.fromkeys((content_language, "nb", "no", "nn", "mul", "en", "sv", "da")))
        site_id = site_id or ("nowiki" if content_language in ("no", "nb") else content_language + "wiki")

        def wb_get_label_with_lang(qid: str) -> tuple[str | None, str | None]:
            return self.store.get_label_with_lang(str(qid), chain)

        def wb_get_label(qid: str) -> str | None:
            lbl, _ = self.store.get_label_with_lang(str(qid), chain)
            return lbl

        def wb_get_label_by_lang(qid: str, lang: str) -> str | None:
            return self.store.get_label_by_lang(str(qid), str(lang))

        def wb_get_sitelink(qid: str, site: str | None = None) -> str | None:
            return self.store.get_sitelink(str(qid), str(site or site_id))

        def wb_get_entity_id_for_title(title: str, site: str | None = None) -> str | None:
            want = str(site or site_id)
            for qid, ent in self.store.entities.items():
                sl = (ent.get("sitelinks") or {}).get(want)
                if sl and sl.get("title") == str(title):
                    return qid
            return None

        def wb_get_referenced_entity_id(from_id: str, prop_id: str, to_ids_tbl: Any) -> Any:
            to_ids = from_lua(to_ids_tbl)
            if isinstance(to_ids, dict):
                to_ids = list(to_ids.values())
            res = self.store.get_referenced_entity_id(str(from_id), str(prop_id), [str(x) for x in to_ids])
            return res

        def wb_get_entity(qid: str | None = None) -> Any:
            target = str(qid or self.store.current_qid or "")
            self.store.record_entity_access(target)
            self.store.entity_usage.add((target, "X"))
            if not self.store.allow_get_entity:
                raise RuntimeError(f"Forbidden mw.wikibase.getEntity('{target}') call — triggers X aspect!")
            ent = self.store.entities.get(target)
            if ent is None:
                return None
            # Like Wikibase: an entity object with getBestStatements/getAllStatements/... methods
            return lua.globals()["_wrapEntity"](to_lua(lua, ent))

        def wb_format_value(snak_tbl: Any) -> str:
            snak = from_lua(snak_tbl)
            if not isinstance(snak, dict) or snak.get("snaktype") != "value":
                return ""
            dv = snak.get("datavalue") or {}
            val = dv.get("value")
            if isinstance(val, dict):
                if "id" in val:
                    lbl, _ = self.store.get_label_with_lang(val["id"])
                    return lbl or val["id"]
                if "time" in val:
                    return val["time"]
                if "amount" in val:
                    return val["amount"]
                if "text" in val:
                    return val["text"]
            return str(val or "")

        lua.execute(
            """
            _wrapEntity = function(e)
                local methods = {}
                function methods.getAllStatements(self, pid) return (self.claims or {})[pid] or {} end
                function methods.getBestStatements(self, pid)
                    local pref, norm = {}, {}
                    for _, st in ipairs((self.claims or {})[pid] or {}) do
                        if st.rank == 'preferred' then pref[#pref + 1] = st
                        elseif st.rank ~= 'deprecated' then norm[#norm + 1] = st end
                    end
                    return #pref > 0 and pref or norm
                end
                function methods.getLabel(self, lang)
                    local l = (self.labels or {})[lang or 'nb']
                    return l and l.value or nil
                end
                function methods.getSitelink(self, site)
                    local s = (self.sitelinks or {})[site or 'nowiki']
                    return s and s.title or nil
                end
                return setmetatable(e, { __index = methods })
            end
            """
        )

        mw_tbl = lua.globals()["mw"]
        mw_tbl["loadJsonData"] = load_json_data
        mw_tbl["loadData"] = load_data
        mw_tbl["addWarning"] = add_warning
        mw_tbl["log"] = mw_log
        mw_tbl["clone"] = lua.eval(
            """
            function(val)
                local function copy(v, seen)
                    if type(v) ~= 'table' then return v end
                    if seen[v] then return seen[v] end
                    local res = {}
                    seen[v] = res
                    for k, item in pairs(v) do
                        res[copy(k, seen)] = copy(item, seen)
                    end
                    return setmetatable(res, getmetatable(v))
                end
                return copy(val, {})
            end
            """
        )
        mw_tbl["hash"] = lua.table_from({"hashValue": hash_value, "listAlgorithms": list_algorithms})
        mw_tbl["text"] = lua.table_from(
            {
                "trim": text_trim,
                "split": lua.eval(
                    """
                    function(s, pattern, plain)
                        local res = {}
                        local str = tostring(s or '')
                        local pat = tostring(pattern or '')
                        if pat == '' then
                            for i = 1, #str do table.insert(res, str:sub(i, i)) end
                            return res
                        end
                        local start = 1
                        while true do
                            local i, j = str:find(pat, start, plain)
                            if not i then
                                table.insert(res, str:sub(start))
                                break
                            end
                            table.insert(res, str:sub(start, i - 1))
                            start = j + 1
                            if j < i then start = i + 1 end
                        end
                        return res
                    end
                    """
                ),
                "nowiki": text_nowiki,
                # Like Scribunto's mw.text.listToText with the nb messages
                # comma-separator (", ") and and (" og ").
                "listToText": lua.eval(
                    """
                    function(list, sep, conj)
                        sep = sep or ', '
                        conj = conj or ' og '
                        local n = #list
                        if n == 0 then return '' end
                        if n == 1 then return list[1] end
                        return table.concat(list, sep, 1, n - 1) .. conj .. list[n]
                    end
                    """
                ),
                "encode": text_encode,
                "decode": text_decode,
                "jsonDecode": text_json_decode,
                "jsonEncode": text_json_encode,
            }
        )
        mw_tbl["ustring"] = lua.table_from(
            {
                "len": u_len,
                "sub": u_sub,
                "lower": u_lower,
                "upper": u_upper,
                "find": lua.globals()["string"]["find"],
                "match": lua.globals()["string"]["match"],
                "gsub": lua.globals()["string"]["gsub"],
                "gmatch": lua.globals()["string"]["gmatch"],
                "char": lua.globals()["string"]["char"],
                "codepoint": lua.globals()["string"]["byte"],
            }
        )
        mw_tbl["uri"] = lua.table_from({"encode": uri_encode, "decode": uri_decode, "new": uri_new})
        _LANG_NAMES_NB = {
            "nb": "norsk bokmål",
            "nn": "nynorsk",
            "no": "norsk",
            "da": "dansk",
            "sv": "svensk",
            "fo": "færøysk",
            "is": "islandsk",
            "en": "engelsk",
            "de": "tysk",
            "fr": "fransk",
            "es": "spansk",
            "it": "italiensk",
            "nl": "nederlandsk",
            "pt": "portugisisk",
            "pl": "polsk",
            "ru": "russisk",
            "la": "latin",
            "ja": "japansk",
            "zh": "kinesisk",
            "uk": "ukrainsk",
            "fi": "finsk",
        }
        mw_tbl["getContentLanguage"] = lambda: lang_obj  # Scribunto alias for mw.language.getContentLanguage
        mw_tbl["language"] = lua.table_from(
            {
                "getContentLanguage": lambda: lang_obj,
                "fetchLanguageName": lambda code, in_lang="nb": _LANG_NAMES_NB.get(str(code).lower(), str(code)),
            }
        )
        mw_tbl["title"] = lua.table_from(
            {
                "getCurrentTitle": lambda: make_title_obj(self.page_title, self.namespace),
                "new": lambda t, ns=0: make_title_obj(str(t), int(ns or 0)),
            }
        )
        mw_tbl["wikibase"] = lua.table_from(
            {
                "isValidEntityId": wb_is_valid_entity_id,
                "getEntityIdForCurrentPage": wb_get_entity_id,
                "getEntityIdForTitle": wb_get_entity_id_for_title,
                "getBestStatements": wb_get_best,
                "getAllStatements": wb_get_all,
                "getDescription": lambda qid: (self.store.entities.get(qid, {}).get("descriptions", {}).get(content_language) or {}).get("value"),
                "getLabel": wb_get_label,
                "getLabelWithLang": wb_get_label_with_lang,
                "getLabelByLang": wb_get_label_by_lang,
                "getSitelink": wb_get_sitelink,
                "getReferencedEntityId": wb_get_referenced_entity_id,
                "getEntity": wb_get_entity,
                "getEntityObject": wb_get_entity,
                "formatValue": wb_format_value,
                "renderSnak": wb_format_value,
            }
        )

    def _make_frame(
        self,
        args: dict[str, Any] | None = None,
        parent_args: dict[str, Any] | None = None,
    ) -> Any:
        lua = self.lua

        def extension_tag(self_f: Any, name: str, content: str = "", attrs: Any = None) -> str:
            tag_name = str(name).lower()
            attrs_py = from_lua(attrs) if attrs is not None else {}
            if not isinstance(attrs_py, dict):
                attrs_py = {}
            attrs_norm = {str(k): str(v) for k, v in attrs_py.items() if v is not None}
            self._strip_seq += 1
            marker = f"\x7f'\"`UNIQ--{tag_name}-{self._strip_seq}-QINU`\"'\x7f"
            self.strip_markers[marker] = (tag_name, "" if content is None else str(content), attrs_norm)
            return marker

        def expand_template(self_f: Any, spec_tbl: Any) -> str:
            spec = from_lua(spec_tbl)
            title = str(spec.get("title", ""))
            targs = spec.get("args") or {}
            targs_str = {str(k): str(v) for k, v in (targs.items() if isinstance(targs, dict) else enumerate(targs, 1))}
            self.expand_template_calls.append((title, targs_str))
            if self.template_expander:
                return self.template_expander(title, targs_str)
            if title in ("Rødliste", "Mal:Rødliste"):
                kode = targs_str.get("1", "")
                versjon = targs_str.get("2", "3.1")
                return _expand_rodliste_template(kode, versjon)
            return f"{{{{{title}}}}}"

        def _convert_frame_args(raw: dict[str, Any] | None) -> dict[int | str, str]:
            out: dict[int | str, str] = {}
            for k, v in (raw or {}).items():
                if v is None:
                    continue
                if isinstance(k, int) or (isinstance(k, str) and k.isdigit() and int(k) >= 1):
                    out[int(k)] = str(v)
                else:
                    out[str(k)] = str(v)
            return out

        parent_frame = None
        if parent_args is not None:
            parent_frame = lua.table_from(
                {
                    "args": to_lua(lua, _convert_frame_args(parent_args)),
                    "getParent": lambda self_f: None,
                    "extensionTag": extension_tag,
                    "expandTemplate": expand_template,
                    "preprocess": lambda self_f, s: self._preprocess(str(s)),
                    "getTitle": lambda self_f: self.page_title,
                }
            )

        return lua.table_from(
            {
                "args": to_lua(lua, _convert_frame_args(args)),
                "getParent": lambda self_f: parent_frame,
                "extensionTag": extension_tag,
                "expandTemplate": expand_template,
                "preprocess": lambda self_f, s: self._preprocess(str(s)),
                "getTitle": lambda self_f: "Modul:Infoboks/motor",
            }
        )

    def _preprocess(self, text: str) -> str:
        """frame:preprocess: expand innermost {{name|a|k=v}} calls through template_expander.

        Without an expander the text is returned unchanged (as before). This is enough to run
        modules that build template calls as text and preprocess them at the end."""
        if not self.template_expander:
            return text
        pattern = re.compile(r"\{\{([^{}]*)\}\}")
        for _ in range(50):
            def repl(m: re.Match[str]) -> str:
                parts = m.group(1).split("|")
                name = parts[0].strip()
                targs: dict[str, str] = {}
                pos = 1
                for part in parts[1:]:
                    if "=" in part:
                        k, v = part.split("=", 1)
                        targs[k.strip()] = v.strip()
                    else:
                        targs[str(pos)] = part
                        pos += 1
                self.expand_template_calls.append((name, targs))
                return self.template_expander(name, targs)
            new = pattern.sub(repl, text)
            if new == text:
                break
            text = new
        return text

    def to_lua(self, val: Any) -> Any:
        """Convert Python dict/list to a native Lua table in this runtime."""
        return to_lua(self.lua, val)

    def _reset_invoke_caches(self) -> None:
        loaded = self.lua.globals().package.loaded
        for mname in ("Modul:WikidataKjerne", "Modul:WikidataKjerne/kilde", "Modul:WikidataKjerne/utvalg", "Modul:WikidataKjerne/dato"):
            mod = loaded[mname]
            if mod is not None and mod["nullstillCache"] is not None:
                mod.nullstillCache()

    def invoke(
        self,
        module_name: str,
        func_name: str,
        *,
        args: dict[str, Any] | None = None,
        parent_args: dict[str, Any] | None = None,
    ) -> str:
        """Execute {{#invoke:module_name|func_name|...}} and measure Lua execution time."""
        self._reset_invoke_caches()
        frame = self._make_frame(args=args, parent_args=parent_args)
        t0 = time.perf_counter()
        mod = self.lua.globals().require(module_name)
        fn = mod[func_name]
        result = fn(frame)
        self.last_lua_ms = (time.perf_counter() - t0) * 1000.0
        return "" if result is None else str(result)

    def render_page(self, wikitext: str) -> CiteRenderResult:
        """Resolve all accumulated strip markers and <ref>/<references /> on a simulated page."""
        return render_citations(wikitext, strip_markers=self.strip_markers)
