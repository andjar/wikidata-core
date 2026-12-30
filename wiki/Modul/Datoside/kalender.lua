-- Modul:Datoside/kalender
-- Norsk kalenderstøtte for Datoside: juliansk/gregoriansk skille (styrt av sprak.json),
-- ukedager, dager i året, ISO-ukenummer, påskeformel og bevegelige helligdager, samt
-- faste helligdager og merkedager på primstaven fra Modul:Datoside/kalender.json.
local dato = require('Modul:WikidataKjerne/dato')
local sprak = require('Modul:WikidataKjerne/sprak')
local kalenderData = mw.loadJsonData('Modul:Datoside/kalender.json')

local p = {}

local UKEDAGER = { 'mandag', 'tirsdag', 'onsdag', 'torsdag', 'fredag', 'lørdag', 'søndag' }

local function sortTall(y, m, d)
	return y * 10000 + m * 100 + d
end

--- Sant når datoen ligger før kalenderskillet (sprak.julianskSkille, standard 1700-03-01 på nb/nn).
function p.erJuliansk(y, m, d)
	return sortTall(y, m, d) < sprak.julianskSkille.sortTall
end

--- Siste dag i juliansk kalender rett før overgangsdagen (f.eks. 18. februar 1700 når skillet er 1. mars 1700).
function p.sisteJulianskeDag()
	local s = sprak.julianskSkille
	local gj = dato.gregorianskTilJuliansk(s.aar, s.maaned, s.dag)
	-- Én dag tilbake i juliansk kalender
	local y, m, d = gj.year, gj.month, gj.day - 1
	if d < 1 then
		m = m - 1
		if m < 1 then m = 12; y = y - 1 end
		d = dato.dagerIMaaned(y, m, true)
	end
	return y, m, d
end

--- Antall dager mellom en gregoriansk og juliansk overgangsdag (dager som ble hoppet over).
local function skilleOvergang(y, m, d, delta)
	local s = sprak.julianskSkille
	local jy, jm, jd = p.sisteJulianskeDag()
	if delta == 1 and y == jy and m == jm and d == jd then
		return s.aar, s.maaned, s.dag
	end
	if delta == -1 and y == s.aar and m == s.maaned and d == s.dag then
		return jy, jm, jd
	end
	return nil
end

--- Skifter dato ett steg frem (delta = 1) eller tilbake (delta = -1), og hopper over kalenderskillet.
function p.skiftDag(y, m, d, delta)
	local ny, nm, nd = skilleOvergang(y, m, d, delta)
	if ny then return ny, nm, nd end
	local jul = p.erJuliansk(y, m, d)
	d = d + delta
	if d < 1 then
		m = m - 1
		if m < 1 then m = 12; y = y - 1 end
		d = dato.dagerIMaaned(y, m, p.erJuliansk(y, m, 1))
	elseif d > dato.dagerIMaaned(y, m, jul) then
		d = 1
		m = m + 1
		if m > 12 then m = 1; y = y + 1 end
	end
	return y, m, d
end

--- Ukedag på norsk (uavhengig av MediaWikis gregorianske formatDate).
function p.ukedag(y, m, d, juliansk)
	if juliansk == nil then juliansk = p.erJuliansk(y, m, d) end
	local jdn = dato.julianskDagnummer(y, m, d, juliansk)
	return UKEDAGER[(jdn % 7) + 1]
end

--- Antall dager som mangler før overgangsdatoen sammenlignet med en ren gregoriansk kalender
-- (f.eks. 10 i både 1582 og 1700, slik at 1. mars 1700 er dag 50 og året har 355 dager).
local function antallHoppetOver(y)
	local s = sprak.julianskSkille
	if y ~= s.aar then return 0 end
	local jy, jm, jd = p.sisteJulianskeDag()
	if jy ~= y then return 0 end
	local gregFor = dato.julianskDagnummer(s.aar, s.maaned, s.dag, false) - dato.julianskDagnummer(y, 1, 1, false)
	local julTil = dato.julianskDagnummer(jy, jm, jd, true) - dato.julianskDagnummer(y, 1, 1, true) + 1
	return gregFor - julTil
end

--- Sant når datoen falt i det utelatte intervallet under kalenderskiftet (f.eks. 19.–28. februar 1700).
function p.erHoppetOver(y, m, d)
	local s = sprak.julianskSkille
	if y ~= s.aar then return false end
	local jy, jm, jd = p.sisteJulianskeDag()
	local n = sortTall(y, m, d)
	return n > sortTall(jy, jm, jd) and n < s.sortTall
end

--- Dagnummer i året (1..366), tar hensyn til skuddår i riktig kalender og eventuelt kalenderskille i året.
function p.dagIAaret(y, m, d, juliansk)
	if juliansk == nil then juliansk = p.erJuliansk(y, m, d) end
	local total = d
	for mm = 1, m - 1 do
		total = total + dato.dagerIMaaned(y, mm, juliansk)
	end
	local s = sprak.julianskSkille
	if y == s.aar and not juliansk then
		total = total - antallHoppetOver(y)
	end
	return total
end

--- Totalt antall dager i året (tar hensyn til skuddår og eventuelle utelatte dager i overgangsåret).
function p.dagerIAaret(y, juliansk)
	local s = sprak.julianskSkille
	if y == s.aar then
		local gregSkudd = (y % 4 == 0) and (y % 100 ~= 0 or y % 400 == 0)
		return (gregSkudd and 366 or 365) - antallHoppetOver(y)
	end
	if juliansk == nil then juliansk = (y < s.aar) end
	local skudd = (y % 4 == 0) and (juliansk or y % 100 ~= 0 or y % 400 == 0)
	return skudd and 366 or 365
end

--- ISO 8601-ukenummer for en gregoriansk dato.
function p.isoUke(y, m, d)
	local jdn = dato.julianskDagnummer(y, m, d, false)
	local wday = (jdn % 7) + 1 -- 1 = mandag .. 7 = søndag
	local torsdagJdn = jdn + (4 - wday)
	-- Finn årets 1. januar fra torsdagens gregorianske år
	local b = torsdagJdn + 32044
	local c = math.floor((4 * b + 3) / 146097)
	b = b - math.floor(146097 * c / 4)
	local e = math.floor((4 * b + 3) / 1461)
	b = b - math.floor(1461 * e / 4)
	local mm = math.floor((5 * b + 2) / 153)
	local tAar = 100 * c + e - 4800 + math.floor(mm / 10)
	local jan1Jdn = dato.julianskDagnummer(tAar, 1, 1, false)
	return math.floor((torsdagJdn - jan1Jdn) / 7) + 1
end

--- Påskedag (måned, dag) i oppgitt kalender.
-- Bruker Meeus' julianske algoritme for juliansk kalender, og den anonyme gregorianske algoritmen ellers.
function p.paaskedag(y, juliansk)
	if juliansk then
		local a = y % 4
		local b = y % 7
		local c = y % 19
		local d = (19 * c + 15) % 30
		local e = (2 * a + 4 * b - d + 34) % 7
		local m = math.floor((d + e + 114) / 31)
		local dag = ((d + e + 114) % 31) + 1
		return m, dag
	end
	local a = y % 19
	local b = math.floor(y / 100)
	local c = y % 100
	local d = math.floor(b / 4)
	local e = b % 4
	local f = math.floor((b + 8) / 25)
	local g = math.floor((b - f + 1) / 3)
	local h = (19 * a + b - d - g + 15) % 30
	local i = math.floor(c / 4)
	local k = c % 4
	local l = (32 + 2 * e + 2 * i - h - k) % 7
	local m = math.floor((a + 11 * h + 22 * l) / 451)
	local maaned = math.floor((h + l - 7 * m + 114) / 31)
	local dag = ((h + l - 7 * m + 114) % 31) + 1
	return maaned, dag
end

local BEVEGELIGE = {
	{ offset = -49, navn = 'fastelavnssøndag', lenke = 'Fastelavn' },
	{ offset = -7,  navn = 'palmesøndag', lenke = 'Palmesøndag' },
	{ offset = -3,  navn = 'skjærtorsdag', lenke = 'Skjærtorsdag' },
	{ offset = -2,  navn = 'langfredag', lenke = 'Langfredag' },
	{ offset = 0,   navn = '1. påskedag', lenke = 'Påskedag' },
	{ offset = 1,   navn = '2. påskedag', lenke = 'Andre påskedag' },
	{ offset = 2,   navn = '3. påskedag', lenke = 'Tredje påskedag', til = 1770 },
	{ offset = 39,  navn = 'Kristi himmelfartsdag', lenke = 'Kristi himmelfartsdag' },
	{ offset = 49,  navn = '1. pinsedag', lenke = 'Pinse' },
	{ offset = 50,  navn = '2. pinsedag', lenke = 'Andre pinsedag' },
	{ offset = 51,  navn = '3. pinsedag', lenke = 'Tredje pinsedag', til = 1770 },
}

local function passerAar(post, y)
	if post.fra and y < post.fra then return false end
	if post.til and y > post.til then return false end
	return true
end

--- Gir helligdager (faste og bevegelige) og primstav-merkedager for datoen.
function p.merkedager(y, m, d, juliansk)
	if juliansk == nil then juliansk = p.erJuliansk(y, m, d) end
	local mmdd = string.format('%02d-%02d', m, d)
	local helligdager, primstav = {}, {}

	for _, h in ipairs(kalenderData.helligdager or {}) do
		if h.dato == mmdd and passerAar(h, y) then
			table.insert(helligdager, { navn = h.navn, lenke = h.lenke })
		end
	end

	local pm, pd = p.paaskedag(y, juliansk)
	local paaskeJdn = dato.julianskDagnummer(y, pm, pd, juliansk)
	local denneJdn = dato.julianskDagnummer(y, m, d, juliansk)
	local diff = denneJdn - paaskeJdn
	for _, b in ipairs(BEVEGELIGE) do
		if b.offset == diff and passerAar(b, y) then
			table.insert(helligdager, { navn = b.navn, lenke = b.lenke })
		end
	end

	for _, pr in ipairs(kalenderData.primstav or {}) do
		if pr.dato == mmdd and passerAar(pr, y) then
			table.insert(primstav, { navn = pr.navn, lenke = pr.lenke })
		end
	end

	return { helligdager = helligdager, primstav = primstav }
end

--- Gir alt kalender.json allerede kjenner til for kalenderdagen, uavhengig av år:
-- { qid = { Q1 = true }, titler = { ['olsok'] = true } }. Brukes for å unngå at en
-- merkedag fra Wikidata gjentar en helligdag eller primstavdag (feltet «qid» kan være
-- én ID eller en liste). Årsgrensene ignoreres med vilje: tredje juledag skal ikke
-- dukke opp som «annen merkedag» etter 1770 bare fordi den ikke lenger er helligdag.
function p.kjente(m, d)
	local mmdd = string.format('%02d-%02d', m, d)
	local qid, titler = {}, {}
	local function normal(t)
		return mw.ustring.lower(mw.text.trim(((t or ''):gsub('_', ' '))))
	end
	for _, liste in ipairs({ kalenderData.helligdager or {}, kalenderData.primstav or {} }) do
		for _, post in ipairs(liste) do
			if post.dato == mmdd then
				if type(post.qid) == 'string' then
					qid[post.qid] = true
				elseif type(post.qid) == 'table' then
					for _, q in ipairs(post.qid) do qid[q] = true end
				end
				if post.lenke then titler[normal(post.lenke)] = true end
				if post.navn then titler[normal(post.navn)] = true end
			end
		end
	end
	return { qid = qid, titler = titler, normal = normal }
end

return p
