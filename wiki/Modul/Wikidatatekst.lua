-- Korte verdier i brødtekst, med samme felt og utvalg som oppskriftene.
local p = {}
local def = require('Modul:WikidataKjerne/definisjon')
local katalog = require('Modul:WikidataKjerne/egenskaper')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local formater = require('Modul:WikidataKjerne/formater')
local kilde = require('Modul:WikidataKjerne/kilde')

--- Setter en opplysning inn i en setning. En verdi i malen går foran Wikidata.
-- Bruk reserve for å få en lesbar setning også når opplysningen mangler.
function p.vis(frame)
	local a = def.lesArgumenter(frame)
	if a.verdi then
		if a.verdi == 'uten' or a.verdi == '-' then return '' end
		return a.verdi
	end
	local felt = katalog.felt(a.felt)
	if not felt then
		mw.addWarning('Velg et kjent felt i Wikidatatekst.')
		return a.reserve or ''
	end
	local kandidat = def.finnKandidat(frame, a)
	local id = kandidat and kandidat.element
	if not id or not id:match('^Q') or a.wikidata == 'nei' then return a.reserve or '' end
	local spec = felt.wikidata
	if a.kun_kildebelagt == 'ja' then spec.kilde = 'krev' end
	local ut, kontekst = {}, kilde.nyKontekst(id)
	for _, treff in ipairs(utvalg.treff(kandidat, spec)) do
		local st = treff.utsagn
		local v = formater.formaterUtsagn(st, spec.format, {
			frame = frame, datoLenke = false, krevKilde = spec.kilde == 'krev',
		})
		if v then
			local refs = ''
			if a.referanser ~= 'nei' and spec.kilde ~= 'skjul' then
				refs = kilde.lagRefTagger(frame, st, { qid = id, pid = spec.property, kontekst = kontekst })
			end
			table.insert(ut, v.tekst .. refs)
		end
	end
	if #ut == 0 then return a.reserve or '' end
	-- Flere verdier blir «A, B og C» på innholdsspråket.
	return mw.text.listToText(ut)
end
return p
