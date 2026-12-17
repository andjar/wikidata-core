-- Lokale maler og ikonfiler for norsk rødliste.
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local p = {}
local IUCN_KODE = {
	Q237350 = 'EX', Q239509 = 'EW', Q10594853 = 'RE', Q219127 = 'CR',
	Q96377276 = 'EN', Q278113 = 'VU', Q719675 = 'NT', Q211005 = 'LC',
	Q3245245 = 'DD', Q3350324 = 'NE', Q3350305 = 'NA',
}

local function rodlisteIkonFil(kode)
	if kode == 'RE' or kode == 'EW' or kode == 'CR' or kode == 'EN' or kode == 'VU' or kode == 'NT' or kode == 'LC' then
		return 'Status_iucn3.1_reg-' .. kode .. '-no.svg'
	elseif kode == 'DD' then
		return 'Status_none_DD.svg'
	elseif kode == 'EX' then
		return 'Status_iucn3.1_EX-no.svg'
	end
	return nil
end

local function hentIucnKode(qid)
	for _, s in ipairs(kjerne.hentBesteUtsagn(qid, 'P1813')) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.text and #sv.verdi.text == 2 then
			return sv.verdi.text:upper()
		end
	end
	return IUCN_KODE[qid]
end

local function kvalDatoTekst(s)
	local v = kjerne.kvalifikatorVerdi(s, { 'P585', 'P580' })
	return v and dato.hentAar(v) or nil
end

function p.vis(sn, opt)
	local qid = kjerne.snakId(sn)
	if not qid then return nil end
	local kode = hentIucnKode(qid)
	if not kode then return nil end
	local tekst
	if opt and opt.frame then
		-- Mal:Rødliste/3.1regEX finnes ikke på nowiki; globalt EX bruker 3.1-utgaven
		local malVersjon = (kode == 'EX') and '3.1' or 'no'
		tekst = opt.frame:expandTemplate{ title = 'Rødliste', args = { kode, malVersjon } }
	else
		local navnLbl = kjerne.hentEtikett(qid)
		local filnavn = rodlisteIkonFil(kode)
		local ikon = filnavn and ('[[Fil:' .. filnavn .. '|240px]]<br />') or ''
		local etikett = navnLbl and ("''" .. navnLbl .. "''") or kode
		tekst = ikon .. kode .. ' — ' .. etikett
	end
	local aar = opt and opt.utsagn and kvalDatoTekst(opt.utsagn)
	if aar then
		tekst = tekst .. ' (' .. aar .. ')'
	end
	return { tekst = tekst, noekkel = kode .. (aar or '') }
end

return p
