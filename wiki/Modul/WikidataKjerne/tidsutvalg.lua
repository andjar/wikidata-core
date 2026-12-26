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

function p.dag(s)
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
		fra, til = p.dag(args.fra), p.dag(args.til)
		if args.dato or not fra or not til or fra > til then
			return nil, 'Oppgi fra og til i rekkefølge som ÅÅÅÅ-MM-DD.'
		end
	else
		fra = p.dag(args.dato)
		if args.fra or args.til or not fra then return nil, 'Oppgi dato som ÅÅÅÅ-MM-DD.' end
		til = fra
	end
	return { regel = regel, fra = fra, til = til }
end

-- Første og siste mulige dag. «2020» kan bety hvilken som helst dag i 2020.
local function datogrenser(v, godtaJuliansk)
	if type(v) ~= 'table' or (v.before or 0) ~= 0 or (v.after or 0) ~= 0 then return nil end
	local erJuliansk = false
	if v.calendarmodel then
		local cal = tostring(v.calendarmodel)
		if cal:match('/Q1985786$') then
			if not godtaJuliansk then return nil end
			erJuliansk = true
		elseif not cal:match('/Q1985727$') then
			return nil
		end
	end
	local d = dato.parsTid(v)
	if not d or d.fKr or d.aar < 1 or d.aar > 9999 or d.presisjon < 9 then return nil end
	local aar = d.aar * 10000
	if d.presisjon == 9 then return aar + 101, aar + 1231, erJuliansk end
	if d.presisjon == 10 then
		local m = aar + d.maaned * 100
		return m + 1, m + dato.dagerIMaaned(d.aar, d.maaned, erJuliansk), erJuliansk
	end
	return d.sortTall, d.sortTall, erJuliansk
end

local function grenser(st, pid)
	local liste = snak.kvalifikatorer(st, pid)
	if #liste ~= 1 then return nil end
	return datogrenser(snak.verdi(liste[1]))
end

--- Finn dagen i hovedverdien eller blant kvalifikatorene. Flere like datoer
-- på samme utsagn gir ett treff. Behold verdien som faktisk traff.
-- Med opt.godtaJuliansk godtas også julianske datoer (Q1985786) og 3. returverdi er true for juliansk.
function p.hendelse(st, kvalifikator, dag, opt)
	local godtaJuliansk = opt and opt.godtaJuliansk == true
	local verdier = kvalifikator and snak.kvalifikatorer(st, kvalifikator) or { st.mainsnak }
	local usikker = false
	for _, sn in ipairs(verdier) do
		local v = snak.verdi(sn)
		local a, b, erJul = datogrenser(v, godtaJuliansk)
		if a == dag and b == dag then return true, v, erJul end
		if not a or (a <= dag and b >= dag) then usikker = true end
	end
	if usikker then return nil end
	return false
end

--- Dagens dato (UTC) som tall på formen ÅÅÅÅMMDD.
function p.iDag()
	return tonumber(os.date('!%Y%m%d'))
end

--- Sant når utsagnet har nøyaktig én sluttdato, og den er «ingen verdi» (novalue).
-- En manglende sluttdato regnes ikke som pågående: den kan like gjerne bare mangle.
function p.erAapenSlutt(st)
	local liste = snak.kvalifikatorer(st, 'P582')
	return #liste == 1 and liste[1].snaktype == 'novalue'
end

--- Gir true ved sikkert treff, false når utsagnet faller utenfor og nil ved tvil.
-- Med tid.aapenSlutt regnes «ingen verdi» som sluttdato som en pågående periode.
-- siste_før sammenligner flere utsagn og håndteres i filtrer.
function p.passer(st, tid)
	local regel, fra, til = tid.regel, tid.fra, tid.til
	if regel == 'hendelse_på' then
		-- En rad viser hele P585-feltet. Ikke vis andre datoer som del av treffet.
		if #snak.kvalifikatorer(st, 'P585') ~= 1 then return nil end
		local passer = p.hendelse(st, 'P585', fra)
		return passer
	end
	if regler[regel] == 'tidspunkt' then
		local a, b = grenser(st, 'P585')
		if not a then return nil end
		if regel == 'før' then
			if b < fra then return true end
			if a >= fra then return false end
		elseif regel == 'etter' then
			if a > til then return true end
			if b <= til then return false end
		end
		return nil
	end

	local startMin, startMaks = grenser(st, 'P580')
	local sluttMin, sluttMaks = grenser(st, 'P582')
	if not sluttMin and tid.aapenSlutt and p.erAapenSlutt(st) then
		-- «Ingen verdi» som sluttdato: perioden løper i dag. Om den fortsatt løper
		-- en dag fram i tid, vet vi ikke, så tidligste slutt er dagens dato.
		sluttMin, sluttMaks = p.iDag(), 99991231
	end
	if startMin and sluttMaks and startMin > sluttMaks then return nil end
	-- Start kan ikke være senere enn siste mulige slutt, eller omvendt.
	-- For et verv fra 15. august til «august» er tidligste slutt 15. august.
	if startMin and sluttMin then
		startMaks = math.min(startMaks, sluttMaks)
		sluttMin = math.max(sluttMin, startMin)
	end
	-- Ved overlapp kan perioden begynne så sent som siste dag i søket.
	local senesteStart = regel == 'overlapper' and til or fra
	local tidligsteSlutt = regel == 'overlapper' and fra or til
	if (startMin and startMin > senesteStart) or (sluttMaks and sluttMaks < tidligsteSlutt) then return false end
	if startMaks and sluttMin and startMaks <= senesteStart and sluttMin >= tidligsteSlutt then
		return true
	end
	return nil
end

--- Siste måling på eller før dagen. En måling med års- eller månedspresisjon har et
-- tidsrom med mulige dager. Den er bare et problem hvis den kan være nyere enn den
-- seneste målingen vi er sikre på. En måling uten lesbar dato gjør alltid svaret usikkert.
local function sisteFoer(utsagn, dag, godta)
	local kandidater, usikre = {}, 0
	for _, st in ipairs(utsagn) do
		if not godta or godta(st) then
			local a, b = grenser(st, 'P585')
			if not a then
				usikre = usikre + 1
			elseif a <= dag then
				table.insert(kandidater, { st = st, a = a, b = b, hoy = math.min(b, dag) })
			end
		end
	end
	if usikre > 0 or #kandidater == 0 then return {}, usikre end
	-- Den beste kandidaten har senest mulige første dag og ligger helt før søkedagen.
	local beste
	for _, k in ipairs(kandidater) do
		if not beste or k.a > beste.a then beste = k end
	end
	if beste.b > dag then return {}, 1 end
	local treff = {}
	for _, k in ipairs(kandidater) do
		if k.a == beste.a and k.b == beste.b then
			table.insert(treff, k.st)
		elseif k.hoy >= beste.a then
			-- Tidsrommene overlapper, så vi vet ikke hvilken måling som er nyest.
			return {}, 1
		end
	end
	return treff, 0
end

--- Behold hele utsagnet med kildene. Velg siste tidspunkt separat for hvert element.
function p.filtrer(utsagn, tid, godta)
	if tid.regel == 'siste_før' then return sisteFoer(utsagn, tid.til, godta) end
	local treff, usikre = {}, 0
	for _, st in ipairs(utsagn) do
		local passer = p.passer(st, tid)
		-- Ved kildekrav teller bare de kildebelagte treffene.
		if passer ~= false and godta and not godta(st) then passer = false end
		if passer == nil then
			usikre = usikre + 1
		elseif passer then
			table.insert(treff, st)
		end
	end
	return treff, usikre
end

return p
