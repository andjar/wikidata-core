-- Modul:Rødliste/Wikidata
-- Norsk rødlistestatus (P14254) filtrert på Fastlands-Norge og Svalbard + Norsk rødliste-utgaver (P629=Q3237455).
-- Bruker Modul:WikidataKjerne/utvalg og Modul:WikidataKjerne/kilde slik at referanser følger CS1-standarden.
local kjerne = require('Modul:WikidataKjerne')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local kilde = require('Modul:WikidataKjerne/kilde')
local formater = require('Modul:WikidataKjerne/formater')
local filtre = require('Modul:Infoboks/felles/filtre')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local OMRAADE_NAVN = {
	Q98059339 = 'For fastlandet',
	Q25231 = 'For Svalbard',
}

--- Returnerer liste av valgte { omraadeQid, omraadeNavn, utsagn } for fastlandet og Svalbard.
function p.hent(qid, injiserteUtsagn)
	if not qid or qid == '' then return {} end
	local grupper = utvalg.utvalg(qid, {
		property = 'P14254',
		hvor = filtre.norskRodliste,
		grupper = 'P1001',
		gruppeRekkefolge = filtre.norskRodlisteOmraade,
		velg = { nyeste = 'P585' },
		kilde = 'krev',
	}, injiserteUtsagn)

	local ut = {}
	for _, g in ipairs(grupper) do
		local s = g.utsagn and g.utsagn[1]
		if s then
			table.insert(ut, {
				omraadeQid = g.gruppe,
				omraadeNavn = OMRAADE_NAVN[g.gruppe],
				utsagn = s,
			})
		end
	end
	return ut
end

--- Formaterer én rødlistelinje med ikon fra Mal:Rødliste og full CS1-referanse.
function p.formaterLinje(frame, post, qid, kontekst, visOmraade)
	local fmt = formater.formaterUtsagn(post.utsagn, 'rødliste', { frame = frame })
	if not fmt then return nil end
	local refStr = ''
	if frame then
		refStr = kilde.lagRefTagger(frame, post.utsagn, {
			qid = qid,
			pid = 'P14254',
			maksKilder = 1,
			kontekst = kontekst,
		})
	end
	local boks = mw.html.create('div'):addClass('ib-rodliste-post')
	if visOmraade and post.omraadeNavn then
		boks:tag('div'):addClass('ib-rodliste-omraade'):wikitext(post.omraadeNavn .. ':')
	end
	boks:wikitext(fmt.tekst .. refStr)
	return tostring(boks)
end

--- Overgangsmal for Mal:Taksoboks: {{#invoke:Rødliste/Wikidata|norsk|qid={{{qid|}}}}}
function p.norsk(frame)
	local parent = frame:getParent()
	local parentArgs = parent and parent.args or {}
	local lokal = parentArgs['rødlistestatusno'] and mw.text.trim(tostring(parentArgs['rødlistestatusno'])) or ''
	local rawQid = frame.args.qid and mw.text.trim(tostring(frame.args.qid)) or ''
	local qid = rawQid
	if qid == '' then qid = kjerne.sideElement() end
	if rawQid ~= '' and not kjerne.erGyldigId(rawQid) then
		if mw.addWarning then
			mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, rawQid, 'qid', 'Rødliste/Wikidata'))
		end
		return ''
	end

	if lokal == 'uten' or lokal == '-' then
		return ''
	end

	if lokal ~= '' then
		local titleObj = mw.title.getCurrentTitle()
		if not (titleObj and titleObj.namespace == 0
			and require('Modul:WikidataKjerne/kategori').vedlikeholdAktiv()) then
			return lokal
		end
		local poster = p.hent(qid)
		if #poster > 0 then
			return lokal .. '[[Kategori:' .. i18n.kategorier.rodlisteLokaltOgWikidata .. ']]'
		end
		return lokal
	end

	local poster = p.hent(qid)

	local kontekst = kilde.nyKontekst(qid)
	local linjer = {}
	for _, post in ipairs(poster) do
		local visOmraade = (#poster > 1) or (post.omraadeQid == 'Q25231')
		local l = p.formaterLinje(frame, post, qid, kontekst, visOmraade)
		if l then table.insert(linjer, l) end
	end
	if #linjer == 0 then
		return ''
	end
	local ts = frame:extensionTag('templatestyles', '', { src = 'Modul:Infoboks/styles.css' })
	return ts .. table.concat(linjer)
end

return p
