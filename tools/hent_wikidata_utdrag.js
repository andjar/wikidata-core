// Henter et kompakt utdrag fra Wikidata til testmiljøet (harness/wikidata_utdrag.py).
//
// Kjør i nettleserkonsollen på en side på www.wikidata.org (API-et svarer da uten CORS-problemer):
//
//   const u = await hentUtdrag({
//     egenskaper: { Q57665: ['P39'], Q585: ['P1082'] },   // elementer og egenskapene modulen leser
//     folg: { P1923: ['P17'], P17: ['P297'] },            // for verdier av P1923: hent også P17 osv.
//   });
//   copy(u.json)        // kopierer utdraget; lagre som f.eks. tests/data/<navn>.json
//
// Valg:
//   folg       { P: [P…] }  egenskaper som hentes på elementer som er verdi av P – som hovedverdi
//              eller kvalifikator (f.eks. { P4100: ['P465'] } henter partifarge for partiet i et verv)
//   kunVerdier { P: [Q…] }  ta bare med utsagn for P med en av disse hovedverdiene (gjør utdraget lite)
//   u.sha256            // sjekksum å sammenligne med etter lagring
//
// Alle elementer som nevnes (hovedverdier, kvalifikatorer, kilder) får etiketter (mul, nb, nn, en) og
// nowiki-lenke. `folg` sier hvilke egenskaper som i tillegg skal hentes på elementene som er verdier
// av en egenskap (i to ledd). Formatet er beskrevet i harness/wikidata_utdrag.py.

async function hentUtdrag({ egenskaper, folg = {}, kunVerdier = {}, spraak = ['mul', 'nb', 'nn', 'en'], maksKilder = 2 }) {
  const api = async (params) => (await fetch('https://www.wikidata.org/w/api.php?' + new URLSearchParams({
    format: 'json', formatversion: '2', origin: '*', ...params,
  }))).json();

  const hent = async (ider, props) => {
    const ut = {};
    for (let i = 0; i < ider.length; i += 50) {
      const r = await api({ action: 'wbgetentities', ids: ider.slice(i, i + 50).join('|'), props,
        languages: spraak.join('|'), sitefilter: 'nowiki' });
      Object.assign(ut, r.entities || {});
    }
    return ut;
  };

  const dt = {}, refs = {}, refNoekler = new Map(), e = {};
  const KAL_JULIANSK = 'http://www.wikidata.org/entity/Q1985786';

  const kode = (sn) => {
    if (sn.datatype) dt[sn.property] = sn.datatype;
    if (sn.snaktype === 'novalue') return '~n';
    if (sn.snaktype === 'somevalue') return '~s';
    const v = sn.datavalue.value;
    switch (sn.datavalue.type) {
      case 'wikibase-entityid': return v.id;
      case 'string': return 's:' + v;
      case 'quantity': return 'q:' + v.amount + (v.unit && v.unit !== '1' ? '|' + v.unit.split('/').pop() : '');
      case 'time': return 't:' + v.time + '/' + v.precision + (v.calendarmodel === KAL_JULIANSK ? '/J' : '');
      case 'monolingualtext': return 'm:' + v.language + ':' + v.text;
      default: return 'j:' + JSON.stringify(v);
    }
  };
  const elementerI = (sn, sett) => {
    const v = sn.datavalue && sn.datavalue.value;
    if (v && v.id && /^Q\d+$/.test(v.id)) sett.add(v.id);
  };
  const etiketter = (ent) => Object.fromEntries(spraak.filter(l => ent.labels && ent.labels[l]).map(l => [l, ent.labels[l].value]));
  const lenke = (ent) => (ent.sitelinks && ent.sitelinks.nowiki && ent.sitelinks.nowiki.title) || 0;

  // Hent egenskaper for en gruppe elementer, og samle elementene som nevnes
  const nevnt = new Set();
  const lastMed = async (plan, ledd) => {
    const ider = Object.keys(plan);
    if (!ider.length) return;
    const ents = await hent(ider, 'claims|labels|sitelinks');
    const neste = {};
    for (const [q, ent] of Object.entries(ents)) {
      if (ent.missing !== undefined) continue;
      const claims = {};
      const merkFolg = (pid, v) => {
        if (ledd < 2 && folg[pid] && v && v.id) {
          neste[v.id] = neste[v.id] || new Set();
          folg[pid].forEach((fp) => neste[v.id].add(fp));
        }
      };
      for (const p of plan[q]) {
        const lovlige = kunVerdier[p] && new Set(kunVerdier[p]);
        const utsagn = (ent.claims && ent.claims[p] || []).filter((st) => {
          const v = st.mainsnak.datavalue && st.mainsnak.datavalue.value;
          return !lovlige || (v && lovlige.has(v.id));
        });
        claims[p] = utsagn.map((st) => {
          const kv = {};
          for (const [qp, sns] of Object.entries(st.qualifiers || {})) {
            kv[qp] = sns.map(kode);
            sns.forEach((s) => { elementerI(s, nevnt); merkFolg(qp, s.datavalue && s.datavalue.value); });
          }
          const rids = (st.references || []).slice(0, maksKilder).map((r) => {
            const blokk = Object.fromEntries(Object.entries(r.snaks).map(([rp, sns]) => {
              sns.forEach((s) => elementerI(s, nevnt));
              return [rp, sns.map(kode)];
            }));
            const n = JSON.stringify(blokk);
            if (!refNoekler.has(n)) { const id = 'r' + (refNoekler.size + 1); refNoekler.set(n, id); refs[id] = blokk; }
            return refNoekler.get(n);
          });
          elementerI(st.mainsnak, nevnt);
          merkFolg(p, st.mainsnak.datavalue && st.mainsnak.datavalue.value);
          return [kode(st.mainsnak), { preferred: 'p', deprecated: 'd' }[st.rank] || 0, Object.keys(kv).length ? kv : 0, rids];
        });
      }
      const gml = e[q];
      e[q] = [etiketter(ent), lenke(ent), Object.assign(gml ? gml[2] : {}, claims), ledd === 0 ? 'rot' : 'fulgt'];
    }
    const nestePlan = {};
    for (const [q, s] of Object.entries(neste)) nestePlan[q] = [...s];
    await lastMed(nestePlan, ledd + 1);
  };

  await lastMed(egenskaper, 0);

  // Etiketter og lenker for alle andre elementer som nevnes
  const resten = [...nevnt].filter((q) => !e[q]);
  const ents = await hent(resten, 'labels|sitelinks');
  for (const [q, ent] of Object.entries(ents)) {
    if (ent.missing === undefined) e[q] = [etiketter(ent), lenke(ent), {}, 'etikett'];
  }

  const json = JSON.stringify({ hentet: new Date().toISOString(), dt, refs, e });
  const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(json));
  return { json, sha256: [...new Uint8Array(h)].map((b) => b.toString(16).padStart(2, '0')).join(''), antall: Object.keys(e).length };
}
