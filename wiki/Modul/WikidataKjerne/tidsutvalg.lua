-- Sjekker når en opplysning gjaldt. Første og siste dag i en periode teller med.
-- En manglende grense er ikke i seg selv bevis for at en periode fortsatt løper.
local dato = require('Modul:WikidataKjerne/dato')
local snak = require('Modul:WikidataKjerne/snak')
local p = {}

local regler = {
	['på_dato'] = 'dato', i_periode = 'periode', overlapper = 'periode',
	['hendelse_på'] = 'tidspunkt', ['før'] = 'tidspunkt', etter = 'tidspunkt',
	['siste_før'] = 'tidspunkt',
}

function p.type(regel)
	return regler[regel]
end

local function dag(s)
	if not s or not s:match('^%d%d%d%d%-%d%d%-%d%d$') then return nil end
	local d = dato.parsTid({ time = s, precision = 11 })
	return d and d.aar > 0 and d.sortTall or nil
end

--- Leser datoene én gang per liste. Ugyldige datoer gir en forklaring til malbrukeren.
function p.les(regel, args)
	local typeRegel = regler[regel]
	if not typeRegel then return nil, 'Ukjent tidsregel.' end
	local fra, til
	if typeRegel == 'periode' then
		fra, til = dag(args.fra), dag(args.til)
		if args.dato or not fra or not til or fra > til then
			return nil, 'Oppgi fra og til i rekkefølge som ÅÅÅÅ-MM-DD.'
		end
	else
		fra = dag(args.dato)
		if args.fra or args.til or not fra then return nil, 'Oppgi dato som ÅÅÅÅ-MM-DD.' end
		til = fra
	end
	return { regel = regel, fra = fra, til = til }
end

-- Første og siste mulige dag. «2020» kan bety hvilken som helst dag i 2020.
local function grenser(st, pid)
	local liste = snak.kvalifikatorer(st, pid)
	if #liste ~= 1 then return nil end
	local v = snak.verdi(liste[1])
	if type(v) ~= 'table' or (v.calendarmodel and not tostring(v.calendarmodel):match('/Q1985727$'))
		or (v.before or 0) ~= 0 or (v.after or 0) ~= 0 then return nil end
	local d = dato.parsTid(v)
	if not d or d.fKr or d.aar < 1 or d.aar > 9999 or d.presisjon < 9 then return nil end
	local aar = d.aar * 10000
	if d.presisjon == 9 then return aar + 101, aar + 1231 end
	if d.presisjon == 10 then
		local m = aar + d.maaned * 100
		return m + 1, m + dato.dagerIMaaned(d.aar, d.maaned)
	end
	return d.sortTall, d.sortTall
end

--- Gir true ved sikkert treff, false når utsagnet faller utenfor og nil ved tvil.
-- Ved siste_før får vi også dagen vi skal sammenligne med andre treff.
function p.passer(st, tid)
	local regel, fra, til = tid.regel, tid.fra, tid.til
	if regler[regel] == 'tidspunkt' then
		local a, b = grenser(st, 'P585')
		if not a then return nil end
		if regel == 'før' then
			if b < fra then return true end
			if a >= fra then return false end
		elseif regel == 'etter' then
			if a > til then return true end
			if b <= til then return false end
		elseif regel == 'siste_før' then
			if a > til then return false end
			if a == b then return true, a end
		else
			if b < fra or a > til then return false end
			if a == b then return true end
		end
		return nil
	end

	local startMin, startMaks = grenser(st, 'P580')
	local sluttMin, sluttMaks = grenser(st, 'P582')
	if startMin and sluttMaks and startMin > sluttMaks then return nil end
	-- Ved overlapp kan perioden begynne så sent som siste dag i søket.
	local senesteStart = regel == 'overlapper' and til or fra
	local tidligsteSlutt = regel == 'overlapper' and fra or til
	if (startMin and startMin > senesteStart) or (sluttMaks and sluttMaks < tidligsteSlutt) then return false end
	if startMaks and sluttMin and startMaks <= senesteStart and sluttMin >= tidligsteSlutt
		and startMaks <= sluttMin then
		return true
	end
	return nil
end

--- Behold hele utsagnet med kildene. Velg siste tidspunkt separat for hvert element.
function p.filtrer(utsagn, tid)
	local treff, usikre, siste = {}, 0, nil
	for _, st in ipairs(utsagn) do
		local passer, dag = p.passer(st, tid)
		if passer == nil then
			usikre = usikre + 1
		elseif passer then
			if dag and (not siste or dag > siste) then treff, siste = {}, dag end
			if not dag or dag == siste then table.insert(treff, st) end
		end
	end
	-- En udaterbar måling kan være nyere enn den siste vi kjenner.
	if tid.regel == 'siste_før' and usikre > 0 then return {}, usikre end
	return treff, usikre
end

return p
