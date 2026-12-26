-- Modul:Infoboks/felles/sted
-- Delte rader for geografiske infobokser (kommune, sted), koblet til
-- WikidataKjerne.hentBefolkning for synkronisert folketall og <ref> med {{Befolkning}}.
local kjerne = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local filtre = require('Modul:Infoboks/felles/filtre')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local function foersteLokale(args, navneliste)
	for _, pn in ipairs(navneliste or {}) do
		local v = args[pn]
		if v and mw.text.trim(tostring(v)) ~= '' then
			return mw.text.trim(tostring(v))
		end
	end
	return nil
end

local function byggFolketall(rad, ctx)
	local args = ctx.args
	local lokal = foersteLokale(args, rad.param)
	if lokal == 'uten' or lokal == '-' then
		ctx.sporing.utenSkjuling = true
		return nil
	end
	if lokal then
		return { { label = rad.label, innhold = lokal, id = rad.id } }
	end
	if not ctx.wikidataAktiv or not ctx.qid then
		return nil
	end

	local data = kjerne.hentBefolkning({
		qid = ctx.qid,
		krevKilde = true,
		maksAlder = 10,
		frame = ctx.frame,
		medRef = ctx.kanHaRef(rad.id, rad.param, { rad.label }),
		maksKilder = 1,
		kildeKontekst = ctx.kildeKontekst,
		sporing = ctx.sporing,
	})
	if not data then
		return nil
	end
	if data.erGammel and ctx.erArtikkel then
		if require('Modul:WikidataKjerne/kategori').vedlikeholdAktiv(ctx.kategoriPolicy) then
			table.insert(ctx.kategorier, i18n.kategorier.gammeltTall)
		end
	end
	local tekst = data.formatert
	if data.aar then
		tekst = tekst .. ' (' .. data.aar .. ')'
	end
	return { { label = rad.label, innhold = tekst .. (data.refTag or ''), id = rad.id } }
end

local function byggPolitiskLeder(rad, ctx)
	local args = ctx.args
	local lokal = foersteLokale(args, rad.param)
	if lokal == 'uten' or lokal == '-' then
		ctx.sporing.utenSkjuling = true
		return nil
	end
	if lokal then
		local parti = rad.partiParam and foersteLokale(args, rad.partiParam) or nil
		local aar = rad.aarParam and foersteLokale(args, rad.aarParam) or nil
		if parti == 'uten' or parti == '-' then parti = nil end
		if aar == 'uten' or aar == '-' then aar = nil end
		local tillegg = {}
		if parti and not lokal:find(parti, 1, true) then
			table.insert(tillegg, parti)
		end
		if aar and not lokal:find(aar, 1, true) then
			table.insert(tillegg, aar)
		end
		local tekst = (#tillegg > 0) and (lokal .. ' (' .. table.concat(tillegg, ', ') .. ')') or lokal
		return { { label = rad.label, innhold = tekst, id = rad.id } }
	end

	if not rad.property or not ctx.wikidataAktiv or not ctx.qid then
		return nil
	end
	local erKrev = (ctx.krevKildeAlle == true)
	local grupper = utvalg.utvalg(ctx.qid, {
		property = rad.property,
		hvor = rad.hvor,
		velg = 'beste',
		kilde = erKrev and 'krev' or 'vis',
		sporing = ctx.sporing,
	})
	local s = grupper[1] and grupper[1].utsagn and grupper[1].utsagn[1]
	if not s then return nil end
	local sv = kjerne.lesSnakVerdi(s.mainsnak)
	if sv.snaktype ~= 'value' or type(sv.verdi) ~= 'table' or not sv.verdi.id then
		return nil
	end
	local lenke = kjerne.hentLenke(sv.verdi.id)
	if not lenke or lenke == '' then return nil end
	local refStr = ''
	if ctx.kanHaRef(rad.id, rad.param, { rad.label }) then
		refStr = kilde.lagRefTagger(ctx.frame, s, {
			qid = ctx.qid,
			pid = rad.property,
			maksKilder = 1,
			kontekst = ctx.kildeKontekst,
		})
	end
	return { { label = rad.label, innhold = lenke .. refStr, id = rad.id } }
end

local function byggVaapen(rad, ctx)
	local lokal = foersteLokale(ctx.args, rad.param)
	if lokal == 'uten' or lokal == '-' then
		ctx.sporing.utenSkjuling = true
		return nil
	end
	if lokal then
		local innhold
		if lokal:find('%[%[') then
			innhold = lokal
		else
			local fil = kjerne.rensFilnavn(lokal)
			if not fil then return nil end
			innhold = '[[Fil:' .. fil .. '|100px|alt=' .. (rad.label or 'Våpen') .. ']]'
		end
		return { { type = 'vaapen', innhold = innhold, id = rad.id } }
	end
	if not rad.property or not ctx.wikidataAktiv or not ctx.qid then
		return nil
	end
	local p94 = utvalg.foerste(ctx.qid, rad.property, ctx.krevKildeAlle)
	local sv = p94 and kjerne.lesSnakVerdi(p94.mainsnak)
	if sv and sv.snaktype == 'value' and type(sv.verdi) == 'string' then
		local fil = kjerne.rensFilnavn(sv.verdi)
		if fil then
			return { { type = 'vaapen', innhold = '[[Fil:' .. fil .. '|100px|alt=' .. (rad.label or 'Våpen') .. ']]', id = rad.id } }
		end
	end
	return nil
end

p.byggere = {
	['sted.folketall'] = byggFolketall,
	['sted.politiskLeder'] = byggPolitiskLeder,
	['sted.vaapen'] = byggVaapen,
}

function p.folketall()
	return {
		id = 'folketall',
		label = 'Innbyggere',
		param = { 'innbyggere', 'folketall', 'befolkning' },
		property = 'P1082',
		kilde = 'krev',
		bygger = 'sted.folketall',
	}
end

function p.areal()
	return {
		id = 'areal',
		label = 'Areal',
		param = { 'areal' },
		wikidata = {
			property = 'P2046',
			velg = 'beste',
			format = 'areal',
			kilde = 'krev',
		},
	}
end

function p.ordforer()
	return {
		id = 'ordforer',
		label = 'Ordfører',
		param = { 'ordfører', 'ordførernavn' },
		ekstraParam = { 'ordførerparti', 'ordførerår' },
		partiParam = { 'ordførerparti' },
		aarParam = { 'ordførerår' },
		property = 'P6',
		hvor = filtre.gjeldende,
		kilde = 'vis',
		bygger = 'sted.politiskLeder',
	}
end

function p.varaordforer()
	return {
		id = 'varaordforer',
		label = 'Varaordfører',
		param = { 'varaordfører', 'varaordførernavn' },
		ekstraParam = { 'varaordførerparti', 'varaordførerår' },
		partiParam = { 'varaordførerparti' },
		aarParam = { 'varaordførerår' },
		bygger = 'sted.politiskLeder',
	}
end

function p.byraadsleder()
	return {
		id = 'byraadsleder',
		label = 'Byrådsleder',
		param = { 'byrådsleder', 'byrådsledernavn' },
		ekstraParam = { 'byrådslederparti', 'byrådslederår' },
		partiParam = { 'byrådslederparti' },
		aarParam = { 'byrådslederår' },
		bygger = 'sted.politiskLeder',
	}
end

function p.admSenter()
	return {
		id = 'adm_senter',
		label = 'Adm. senter',
		param = { 'adm. senter', 'adm_senter', 'administrasjonssenter' },
		wikidata = {
			property = 'P36',
			velg = 'beste',
			format = 'lenke',
			kilde = 'vis',
		},
	}
end

function p.hoyesteTopp()
	return {
		id = 'hoyeste_topp',
		label = 'Høyeste punkt',
		param = { 'høyeste_topp', 'høyeste punkt' },
		wikidata = {
			property = 'P610',
			velg = 'beste',
			format = 'lenke',
			kilde = 'vis',
		},
	}
end

function p.offisieltNavn()
	return {
		id = 'offisielt_navn',
		label = 'Offisielt navn',
		param = { 'offisielt navn', 'navn_lokalt' },
		wikidata = {
			property = 'P1448',
			hvor = filtre.bokmaal,
			velg = 'beste',
			format = 'monolingual',
			kilde = 'skjul',
		},
	}
end

function p.grunnlagt()
	return {
		id = 'grunnlagt',
		label = 'Opprettet',
		param = { 'opprettet', 'grunnlagt', 'etablert' },
		wikidata = {
			property = 'P571',
			velg = 'beste',
			format = 'dato',
			kilde = 'vis',
		},
	}
end

function p.nettsted()
	return {
		id = 'nettsted',
		label = 'Nettsted',
		param = { 'nettsted', 'hjemmeside', 'url' },
		wikidata = {
			property = 'P856',
			velg = 'beste',
			format = 'url',
			kilde = 'skjul',
		},
	}
end

function p.vaapen()
	return {
		id = 'vaapen',
		label = 'Kommunevåpen',
		param = { 'våpen', 'kommunevåpen' },
		property = 'P94',
		kilde = 'skjul',
		bygger = 'sted.vaapen',
	}
end

return p
