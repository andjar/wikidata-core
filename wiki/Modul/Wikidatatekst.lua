-- Korte verdier og fotnoter i brødtekst, med samme felt og utvalg som oppskriftene.
local p = {}
local kjerne = require('Modul:WikidataKjerne')
local def = require('Modul:WikidataKjerne/definisjon')
local katalog = require('Modul:WikidataKjerne/egenskaper')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local formater = require('Modul:WikidataKjerne/formater')
local kilde = require('Modul:WikidataKjerne/kilde')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local function hentArgs(frame)
	local out = {}
	local parent = frame:getParent()
	for _, src in ipairs({ frame.args, parent and parent.args or {} }) do
		for k, v in pairs(src) do
			if v ~= nil then
				local t = mw.text.trim(tostring(v))
				if t ~= '' then out[k] = t end
			end
		end
	end
	return out
end

local function storForbokstav(s)
	if not s or s == '' then return s end
	local foerste = mw.ustring.sub(s, 1, 1)
	local resten = mw.ustring.sub(s, 2)
	return mw.ustring.upper(foerste) .. resten
end

--- Viser det siste folketallet med kilde og årstall. Bruk format=tall for å vise bare
-- tallet og ref=nei for å skjule fotnoten. Hvis vi mangler et tall med kilde, får du
-- teksten i fallback eller en tom streng.
function p.befolkning(frame)
	local args = hentArgs(frame)
	local qid = args.qid or kjerne.sideElement()
	if args.qid and not kjerne.erGyldigId(args.qid) then
		if mw.addWarning then
			mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, args.qid, 'qid', 'Befolkning'))
		end
		return ''
	end
	local fmt = args.format or 'tall_og_år'
	local medRef = (args.ref ~= 'nei' and args.referanser ~= 'nei')
	local maksAlder = tonumber(args.maks_alder) or 10

	local data = kjerne.hentBefolkning({
		qid = qid,
		krevKilde = true,
		maksAlder = maksAlder,
		frame = frame,
		medRef = medRef or (fmt == 'kilde'),
		maksKilder = 1,
	})

	if not data then
		local fb = args.fallback or args.reserve
		if fb and fb ~= '' then
			return '<span class="wikidata-content">' .. fb .. '</span>'
		end
		return ''
	end

	local kat = ''
	local titleObj = mw.title.getCurrentTitle()
	if data.erGammel then
		if mw.addWarning then
			local navn = kjerne.hentEtikettRen(qid) or qid or ''
			mw.addWarning(kjerne.formaterMal(i18n.advarsler.gammeltTall, navn, tostring(maksAlder)))
		end
		if titleObj and titleObj.namespace == 0 and require('Modul:WikidataKjerne/kategori').vedlikeholdAktiv() then
			kat = '[[Kategori:' .. i18n.kategorier.gammeltTall .. ']]'
		end
	end

	if fmt == 'kilde' then
		return (data.refTag or '') .. kat
	end

	local tekst
	if fmt == 'tall' then
		tekst = data.formatert
	elseif fmt == 'år' then
		tekst = data.aar or ''
	elseif fmt == 'dato' then
		tekst = data.datoFormatert or ''
	else
		tekst = data.aar and (data.formatert .. ' (' .. data.aar .. ')') or data.formatert
	end

	if args.stor_forbokstav == 'ja' then
		tekst = storForbokstav(tekst)
	end

	local refStr = medRef and (data.refTag or '') or ''
	return '<span class="wikidata-content">' .. tekst .. refStr .. '</span>' .. kat
end

--- Setter inn bare fotnoten. Prøv {{Wikidata-kilde|P1082|qid=Q585}} etter punktum.
-- For andre egenskaper velges ett utsagn med kilde blant dem med best rang.
function p.kilde(frame)
	local args = hentArgs(frame)
	local pid = args[1] or args.egenskap or args.pid or 'P1082'
	local qid = args.qid or kjerne.sideElement()
	if not kjerne.erGyldigId(qid) or not kjerne.erGyldigId(pid) then return '' end

	if pid == 'P1082' then
		local data = kjerne.hentBefolkning({
			qid = qid,
			krevKilde = true,
			frame = frame,
			medRef = true,
			maksKilder = 1,
		})
		return data and data.refTag or ''
	end

	local grupper = utvalg.utvalg(qid, {
		property = pid,
		velg = 'beste',
		kilde = 'krev',
	})
	local s = grupper[1] and grupper[1].utsagn and grupper[1].utsagn[1]
	if not s then return '' end
	local tag = kilde.lagRefTagger(frame, s, { qid = qid, pid = pid, maksKilder = 1 })
	return tag or ''
end

--- Setter en opplysning inn i en setning. En verdi i malen går foran Wikidata.
-- Bruk reserve (eller fallback) for å få en lesbar setning også når opplysningen mangler.
function p.vis(frame)
	local a = def.lesArgumenter(frame)
	if a.verdi then
		if a.verdi == 'uten' or a.verdi == '-' then return '' end
		return a.verdi
	end
	local reserve = a.reserve or a.fallback or ''
	if a.felt == 'befolkning' and (a.format or a.maks_alder or a.ref or a.fallback) then
		return p.befolkning(frame)
	end
	local felt = katalog.felt(a.felt)
	if not felt then
		mw.addWarning('Velg et kjent felt i Wikidatatekst.')
		return reserve
	end
	local kandidat = def.finnKandidat(frame, a)
	local id = kandidat and kandidat.element
	if not id or not id:match('^Q') or a.wikidata == 'nei' then return reserve end
	local spec = felt.wikidata
	if a.kun_kildebelagt == 'ja' then spec.kilde = 'krev' end
	if a.felt == 'rødliste' and not spec.hvor then
		local filtre = require('Modul:Infoboks/felles/filtre')
		spec.hvor = filtre.norskRodliste
	end
	local skjulRef = (a.referanser == 'nei' or a.ref == 'nei')
	local kunKilde = (a.format == 'kilde')
	local ut, kontekst = {}, kilde.nyKontekst(id)
	for _, treff in ipairs(utvalg.treff(kandidat, spec)) do
		local st = treff.utsagn
		if kunKilde then
			local refs = kilde.lagRefTagger(frame, st, { qid = id, pid = spec.property, kontekst = kontekst })
			if refs and refs ~= '' then table.insert(ut, refs) end
		else
			local fmt = spec.format
			if a.format == 'år' then
				fmt = 'år'
			elseif a.format == 'tall' then
				fmt = 'tall'
			elseif a.format == 'dato' then
				fmt = 'dato'
			end
			local v = formater.formaterUtsagn(st, fmt, {
				frame = frame, datoLenke = false, krevKilde = spec.kilde == 'krev',
			})
			if v then
				local refs = ''
				if not skjulRef and spec.kilde ~= 'skjul' then
					refs = kilde.lagRefTagger(frame, st, { qid = id, pid = spec.property, kontekst = kontekst })
				end
				table.insert(ut, v.tekst .. refs)
			end
		end
	end
	if #ut == 0 then return reserve end
	if kunKilde then return table.concat(ut) end
	-- Flere verdier blir «A, B og C» på innholdsspråket.
	local resultat = mw.text.listToText(ut)
	if a.stor_forbokstav == 'ja' then
		resultat = storForbokstav(resultat)
	end
	return resultat
end
return p
