-- Modul:Befolkning
-- Prosa-wrapper for {{Befolkning}} og {{Wikidata-kilde}}, bygget oppå Modul:WikidataKjerne.
-- Garanterer identisk tall, årstall og <ref name="wd-..."> som Mal:Infoboks norsk kommune.
local kjerne = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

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

--- Hovedfunksjon for {{Befolkning}}:
-- @param |qid=, |format=tall_og_år|tall|år|dato|kilde, |ref=ja|nei, |maks_alder=10, |fallback=
function p.vis(frame)
	local args = hentArgs(frame)
	local qid = args.qid or mw.wikibase.getEntityIdForCurrentPage()
	if args.qid and not kjerne.erGyldigId(args.qid) then
		if mw.addWarning then
			mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, args.qid, 'qid', 'Befolkning'))
		end
		return ''
	end
	local fmt = args.format or 'tall_og_år'
	local medRef = (args.ref ~= 'nei')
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
		local fb = args.fallback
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
		if titleObj and titleObj.namespace == 0 then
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

--- Hovedfunksjon for {{Wikidata-kilde|P1082|qid=...}} til bruk etter punktum i brødtekst.
function p.kilde(frame)
	local args = hentArgs(frame)
	local pid = args[1] or args.egenskap or args.pid or 'P1082'
	local qid = args.qid or mw.wikibase.getEntityIdForCurrentPage()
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

return p
