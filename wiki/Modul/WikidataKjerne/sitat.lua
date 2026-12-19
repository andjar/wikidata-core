-- Presentasjon av en ferdig valgt kilde. Tilpass sitatstilen her.
local kjerne = require('Modul:WikidataKjerne')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')
local sprak = require('Modul:WikidataKjerne/sprak')
local p = {}

local function byggCoins(felt)
	local deler = { 'ctx_ver=Z39.88-2004' }
	if felt.type == 'bok' then
		table.insert(deler, 'rft_val_fmt=' .. mw.uri.encode('info:ofi/fmt:kev:mtx:book', 'QUERY'))
		table.insert(deler, 'rft.genre=book')
		if felt.tittel then table.insert(deler, 'rft.btitle=' .. mw.uri.encode(mw.text.decode(felt.tittel), 'QUERY')) end
	else
		table.insert(deler, 'rft_val_fmt=' .. mw.uri.encode('info:ofi/fmt:kev:mtx:journal', 'QUERY'))
		table.insert(deler, 'rft.genre=unknown')
		if felt.tittel then table.insert(deler, 'rft.atitle=' .. mw.uri.encode(mw.text.decode(felt.tittel), 'QUERY')) end
		if felt.verk then table.insert(deler, 'rft.jtitle=' .. mw.uri.encode(mw.text.decode(felt.verk), 'QUERY')) end
	end
	if felt.datoIso then table.insert(deler, 'rft.date=' .. mw.uri.encode(felt.datoIso, 'QUERY')) end
	if felt.utgiver then table.insert(deler, 'rft.pub=' .. mw.uri.encode(mw.text.decode(felt.utgiver), 'QUERY')) end
	if felt.url then table.insert(deler, 'rft_id=' .. mw.uri.encode(felt.url, 'QUERY')) end
	return '<span class="Z3988" title="' .. mw.text.encode(table.concat(deler, '&')) .. '"></span>'
end

local function spraakNavn(kode)
	if mw.language and mw.language.fetchLanguageName then
		return mw.language.fetchLanguageName(kode, sprak.kode)
	end
	return kode
end

local function leggTilDel(deler, tekst)
	if not tekst then return end
	local ren = mw.text.trim(tostring(tekst)):gsub('%.+$', '')
	if ren ~= '' then
		table.insert(deler, ren)
	end
end

function p.formater(felt, opt)
	local deler = {}
	local harForfatter = (felt.forfattere and #felt.forfattere > 0)
	if harForfatter then
		local forf = table.concat(felt.forfattere, ', '):gsub('%.+$', '')
		if felt.datoVis then
			forf = forf .. ' (' .. felt.datoVis .. ')'
		end
		leggTilDel(deler, forf)
	end

	local tittelStr = felt.tittel or felt.verk
	if felt.url and tittelStr then
		local renUrl = kjerne.tryggUrl(felt.url)
		leggTilDel(deler, '[' .. renUrl .. ' «' .. tittelStr .. '»]')
	elseif tittelStr then
		leggTilDel(deler, "''" .. tittelStr .. "''")
	end

	if felt.verk and felt.tittel and felt.verk ~= felt.tittel then
		leggTilDel(deler, "''" .. felt.verk .. "''")
	end
	if felt.utgiver and felt.utgiver ~= felt.verk then
		leggTilDel(deler, felt.utgiver)
	end
	if not harForfatter and felt.datoVis then
		leggTilDel(deler, felt.datoVis)
	end
	if felt.bind then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.bind, felt.bind))
	end
	if felt.side then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.side, felt.side))
	end
	if felt.avsnitt then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.avsnitt, felt.avsnitt))
	end
	if felt.isbn then
		leggTilDel(deler, 'ISBN ' .. felt.isbn)
	end
	if felt.spraakKode and not sprak.lokale[felt.spraakKode] then
		local sn = spraakNavn(felt.spraakKode)
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.paaSpraak, sn))
	end
	if felt.arkivUrl then
		local renArkUrl = kjerne.tryggUrl(felt.arkivUrl)
		local arkTekst = felt.arkivDatoVis
			and kjerne.formaterMal(i18n.kilde.arkivert, felt.arkivDatoVis)
			or i18n.kilde.arkivertUtenDato
		leggTilDel(deler, '[' .. renArkUrl .. ' ' .. arkTekst .. ']')
	end
	if felt.besoktVis and (felt.url or felt.arkivUrl) then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.besokt, felt.besoktVis))
	end

	local hoved = table.concat(deler, '. ') .. '.'
	local cls = (felt.type == 'bok') and 'citation cs1 book' or 'citation cs1 web'
	local htmlStr = '<cite class="' .. cls .. '">' .. hoved .. '</cite>' .. byggCoins(felt)

	if opt and opt.qid and opt.pid then
		htmlStr = htmlStr .. '<span class="wd-referanse-kilde wb-edithandle"> &#91;'
			.. '[[d:' .. opt.qid .. '#' .. opt.pid .. '|' .. i18n.kilde.wikidataLenke .. ']]&#93;</span>'
	end
	return htmlStr
end

return p
