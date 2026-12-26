-- Modul:Tabell/format/sport
-- Bruk formater = 'sport' for å vise blant annet plasseringer, medaljer og rekorder.
-- Funksjonene tar de samme argumentene som i WikidataKjerne/formater. Hele utsagnet
-- ligger i opt.utsagn. Vi bruker fellesfunksjonene for tall, tider og lenker.

local M = {}

local kjerne = require('Modul:WikidataKjerne')
local formater = require('Modul:WikidataKjerne/formater')

-- Plassering og medaljer ------------------------------------------------------------------------

local MEDALJE = {
	[1] = { mal = 'gold01', klasse = 'wd-rad-gull' },
	[2] = { mal = 'silver02', klasse = 'wd-rad-solv' },
	[3] = { mal = 'bronze03', klasse = 'wd-rad-bronse' },
}

local function plass(sn)
	local t = kjerne.snakTall(sn)
	return t and math.floor(t) or nil
end

--- 1–3 som medaljeikon (med skjult sorteringsnøkkel), ellers tallet.
function M.plassering(sn, opt)
	local n = plass(sn)
	if not n then return nil end
	local m = MEDALJE[n]
	if m and opt.frame then
		return {
			tekst = string.format('<span style="display:none">%02d </span>', n)
				.. opt.frame:expandTemplate{ title = m.mal },
			noekkel = tostring(n),
		}
	end
	return { tekst = tostring(n), noekkel = tostring(n) }
end

--- Radstil: CSS-klasse for medaljeplasser (fungerer i både lys og mørk modus).
function M.medaljefarge(sn)
	local n = plass(sn)
	return n and MEDALJE[n] and MEDALJE[n].klasse or nil
end

-- Nasjon -----------------------------------------------------------------------------------------

--- Landkode for flagget: beste P297, ellers første P297 uansett rang. Nederland (Q55) har bare en
-- foreldet P297 («NL» er ført på Kongeriket Nederlandene), og den gamle modulen brukte den.
-- Koden vises ikke; den velger bare flaggmal, så foreldet rang er akseptabelt her.
local function isoKode(land)
	local liste = kjerne.hentBesteUtsagn(land, 'P297')
	if #liste == 0 then
		liste = kjerne.hentAlleUtsagn(land, 'P297', { medForeldet = true })
	end
	for _, st in ipairs(liste) do
		local v = kjerne.snakVerdi(st.mainsnak)
		if type(v) == 'string' and v ~= '' then return v end
	end
	return nil
end

local nasjonCache = {}
local utvalg = require('Modul:WikidataKjerne/utvalg')

function M.nullstillCache()
	nasjonCache = {}
end

--- Delegasjon («Norge under EM i friidrett 2026») -> {{flagg|NO|lenke=…|lenketekst=Norge}}.
-- Uten land (P17) blir det en vanlig lenke til delegasjonen.
-- Unngår røde lenker til rå Q-ID-er når verken delegasjon eller land har artikkel.
function M.nasjon(sn, opt)
	local deleg = kjerne.snakId(sn)
	if not deleg then return nil end
	local key = deleg .. (opt.krevKilde and ':krev' or '') .. (opt.frame and ':f' or '')
	if nasjonCache[key] == nil then
		local ut
		local land = kjerne.snakId((utvalg.foerste(deleg, 'P17', opt.krevKilde) or {}).mainsnak)
		if land then
			local navn = kjerne.rensTekst(kjerne.hentEtikettRen(land) or land)
			local kode = isoKode(land)
			local maal = kjerne.hentSitelink(deleg) or kjerne.hentSitelink(land)
			if kode and opt.frame then
				local fargs = { kode, lenketekst = navn }
				if maal then fargs.lenke = maal end
				ut = opt.frame:expandTemplate{ title = 'flagg', args = fargs }
			elseif maal then
				ut = '[[' .. maal .. '|' .. navn .. ']]'
			else
				ut = navn
			end
		else
			ut = kjerne.hentLenke(deleg)
		end
		nasjonCache[key] = ut or false
	end
	return nasjonCache[key] or nil
end

-- Målinger ---------------------------------------------------------------------------------------


--- Sekunder -> «10,09» eller «3:09,62» (alltid to desimaler, som resultatlister).
function M.tid(sn, opt)
	return formater.formaterSnak(sn, 'varighet', { desimaler = opt.desimaler or 2 })
end

--- Meter som på Wikidata («20,8»), eller med fast antall desimaler (desimaler = 2 -> «20,80»).
-- «Ingen verdi» (ugyldig forsøk) vises som X.
function M.lengde(sn, opt)
	if sn and sn.snaktype == 'novalue' then return 'X' end
	return formater.formaterSnak(sn, 'tall', { desimaler = opt.desimaler })
end

--- Tid eller lengde etter egenskapen. «Ingen verdi» er X for lengder (P2043); for tider overlates den
-- til reserven (DNF/DNS-merke).
function M.maaling(sn, opt)
	if sn and sn.snaktype == 'novalue' then
		return sn.property == 'P2043' and 'X' or nil
	end
	if sn and sn.property == 'P2781' then return M.tid(sn, opt) end
	return M.lengde(sn, opt)
end
M['måling'] = M.maaling

--- Poengsum (P1351) formatert som tall.
function M.poeng(sn, opt)
	return formater.formaterSnak(sn, 'tall', { desimaler = opt and opt.desimaler })
end

--- Vindhastighet (P10695) formatert med fortegn («+1,2 m/s» / «−0,4 m/s»).
function M.vind(sn, opt)
	local n = kjerne.snakTall(sn)
	if not n then return nil end
	local absTxt = kjerne.formaterTall(math.abs(n), { desimaler = (opt and opt.desimaler) or 1 })
	if not absTxt then return nil end
	local fortegn = n > 0 and '+' or (n < 0 and '−' or '')
	return { tekst = fortegn .. absTxt .. ' m/s', noekkel = tostring(n), sortering = tostring(n) }
end

-- Merker (rekorder, DNF …) -------------------------------------------------------------------------
-- Kvalifikatorverdi (Q-ID) -> kode og farger. Ukjente verdier gir ikke merke. Verktøytipset er
-- Wikidata-etiketten.

local MERKER = {
	Q688615    = { kode = 'VR',  bg = 'DARKBLUE',  kant = 'BLACK', tekst = 'WHITE' },   -- verdensrekord
	Q13740903  = { kode = 'CR',  bg = 'ORANGERED', kant = 'BLACK', tekst = 'WHITE' },   -- mesterskapsrekord
	Q20588560  = { kode = 'ER',  bg = 'DARKGREEN', kant = 'BLACK', tekst = 'WHITE' },   -- europarekord
	Q24034388  = { kode = 'NR',  bg = 'TEAL',      kant = 'BLACK', tekst = 'WHITE' },   -- nasjonal rekord
	Q108756640 = { kode = 'SB',  bg = 'SLATEGRAY', kant = 'BLACK', tekst = 'WHITE' },   -- sesongbeste
	Q3304671   = { kode = 'WL',  bg = 'SLATEGRAY', kant = 'BLACK', tekst = 'WHITE' },   -- årsbeste i verden
	Q110288132 = { kode = 'EL',  bg = 'SLATEGRAY', kant = 'BLACK', tekst = 'WHITE' },   -- årsbeste i Europa
	Q21142177  = { kode = 'PB',  bg = 'LAVENDER',  kant = 'BLACK', tekst = 'BLACK' },   -- personlig rekord
	Q1210380   = { kode = 'DNF', bg = 'RED',   kant = 'BLACK', tekst = 'WHITE', unntak = true },
	Q1210382   = { kode = 'DNS', bg = 'RED',   kant = 'LIME',  tekst = 'LIME',  unntak = true },
	Q1229261   = { kode = 'DSQ', bg = 'BLACK', kant = 'GREY',  tekst = 'WHITE', unntak = true },
}
MERKER.Q141102600 = MERKER.Q13740903  -- EM-rekord i friidrett
M.MERKER = MERKER

--- Merke for én kvalifikatorverdi; nil for verdier som ikke er i tabellen.
-- Bruk velg = 'alle' for alle merker (merknader), 'første treff' for det første kjente (hendelse P793).
function M.merke(sn)
	local qid = kjerne.snakId(sn)
	local m = qid and MERKER[qid]
	if not m then return nil end
	local tips = (kjerne.hentEtikettRen(qid) or qid):gsub(' %b()$', ''):gsub('%s+$', '')
	local hjorner = m.unntak
		and 'border-top-right-radius:0.6em; border-bottom-left-radius:0.6em'
		or 'border-top-left-radius:0.6em; border-bottom-right-radius:0.6em'
	return {
		tekst = string.format(
			'<abbr title="%s" style="font-size:80%%; %s; font-weight:bold; border:%s solid %s; background-color:%s; color:%s; padding:0 0.3em; text-decoration:none;">%s</abbr>',
			kjerne.rensAttributt(tips), hjorner, m.unntak and '2px' or '1px', m.kant, m.bg, m.tekst, m.kode),
		noekkel = m.kode,
	}
end

return M
