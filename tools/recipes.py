"""Generate copyable template pages with matching, static TemplateData."""
import html
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from harness.scribunto import ScribuntoEnv

PRESETS = {
    "Infoboks_bygning": ("bygning", ""),
    "Infoboks_historisk_bygning": ("historisk_bygning", ""),
    "Infoboks_bok": ("bok", ""),
    "Infoboks_primstavdag": ("primstavdag", ""),
    "Bygninger_i_kommune": ("bygninger", ""),
    "Bibliografi": ("bibliografi", ""),
    "Utgivelser_etter_aar": ("utgivelser", ""),
    "Lagspillere": ("samling", "navn nummer fra til kilder"),
    "Innehavere_av_verv": ("samling", "navn fra til kilder"),
    "Verk_i_punktliste": ("bibliografi", "tittel utgivelsesår kilder"),
    "Svomming_finale": ("individuell_tid", "plassering utøver tid rekord kilder"),
    "Svomming_heat": ("heat", "plassering bane utøver resultat kilder"),
    "Svomming_stafett": ("stafett", "plassering nasjon utøvere tid rekord kilder"),
}


COLLECTIONS = {
    "Lagspillere": {"relasjon": "P54", "tidsregel": "på_dato", "rad": "element",
                    "beskrivelse": "Viser hvem som spilte for laget på en bestemt dato. Spillere uten kjent start- eller sluttdato er utelatt.",
                    "kvalifikator2": "P1618", "format2": "tekst", "etikett2": "Draktnummer"},
    "Innehavere_av_verv": {"relasjon": "P39", "tidsregel": "overlapper", "valgfri_tid": "ja", "sorter": "fra",
                           "beskrivelse": "Viser hvem som har hatt vervet, eventuelt bare i hele eller deler av et tidsrom. Hver periode med kjent start og slutt får en egen rad."},
}


def recipes():
    env = ScribuntoEnv()
    for name, (base, columns) in PRESETS.items():
        mode = "infoboks" if name.startswith("Infoboks") else "tabell"
        if name == "Verk_i_punktliste":
            mode = "forHver"
        args = {"grunnlag": base, **COLLECTIONS.get(name, {})}
        args.update({f"kolonne{i}": c for i, c in enumerate(columns.split(), 1)})
        call = "{{#invoke:WikidataOppskrift|" + mode + "".join(f"\n|{k}={v}" for k, v in args.items())
        preview = env.invoke("Modul:WikidataOppskrift", mode, args={**args, "visning": "templatedata"})
        td = html.unescape(preview).removeprefix("<pre><templatedata>").removesuffix("</templatedata></pre>")
        data = json.dumps(json.loads(td), ensure_ascii=False, indent=2, sort_keys=True)
        text = call + "}}<noinclude>\n" + call + "\n|visning=dok}}\n<templatedata>\n" + data + "\n</templatedata>\n</noinclude>\n"
        yield ROOT / "wiki" / "Mal" / (name + ".wikitext"), text, mode, args


if __name__ == "__main__":
    for path, text, *_ in recipes():
        path.write_text(text, encoding="utf-8")
