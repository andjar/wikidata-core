-- Modul:WikidataKjerne/definisjon
-- Felles håndtering av deklarative definisjoner for motorene (infoboksmotoren og Modul:Tabell/motor):
--   * argumenter fra malkallet (én gjennomgang, forelderen vinner, ukjente parametre)
--   * hvilket Wikidata-element som skal brukes (qid=, posisjonsparameter eller sidens eget)
--   * lasting med arv (`arver`), med vern mot sirkler og for dyp arv
--   * kontroll av nøklene i en definisjon mot et skjema, så skrivefeil som «kvalifkator» blir
--     synlige (forhåndsvisning og /dok) i stedet for å bli stille ignorert
--
-- Skjemaformat for valider():
--   'string' | 'number' | 'boolean' | 'table' | 'function' | 'any'   en type
--   'string|table'                                                     én av flere typer
--   { felt = { nøkkel = skjema, … } }      tabell med kjente nøkler
--     aapen = true | function(t) … end      godta ukjente nøkler (alltid, eller når funksjonen sier ja)
--     eller = 'string'                      tillat også denne typen i stedet for tabellen
--   { liste = skjema }                     liste der hvert element følger skjemaet (eller = … som over)
--   { verdier = { 'a', 'b' } }             en av de oppgitte strengene

local p = {}

-- Argumenter --------------------------------------------------------------------------------------

--- Leser malargumenter fra #invoke-rammen og malkallet i én gjennomgang (malkallet vinner).
-- Bare navngitte argumenter med innhold tas med (trimmet). Med opt.posisjonelle tas også nummererte
-- argumenter fra malkallet med (ikke fra #invoke, der første posisjon er definisjonens navn).
-- @param opt table|nil { kjente = { navn = true }, ignorer = function(navn) -> bool, posisjonelle = bool }
-- @return args, ukjente (sortert liste med navn som ikke er i opt.kjente; tom uten opt.kjente)
function p.lesArgumenter(frame, opt)
	opt = opt or {}
	local parent = frame and frame:getParent()
	local kilder = {}
	if not opt.kunForelder and frame and frame.args then table.insert(kilder, { args = frame.args, erForelder = false }) end
	if parent and parent.args then table.insert(kilder, { args = parent.args, erForelder = true }) end
	local args, ukjente, ukjentSett = {}, {}, {}
	for _, kilde in ipairs(kilder) do
		for k, v in pairs(kilde.args) do
			local trimmet = v ~= nil and mw.text.trim(tostring(v)) or ''
			if type(k) == 'string' then
				if trimmet ~= '' then
					args[k] = trimmet
					if opt.kjente and not opt.kjente[k] and not (opt.ignorer and opt.ignorer(k)) and not ukjentSett[k] then
						ukjentSett[k] = true
						table.insert(ukjente, k)
					end
				end
			elseif opt.posisjonelle and kilde.erForelder and trimmet ~= '' then
				args[k] = trimmet
			end
		end
	end
	table.sort(ukjente)
	return args, ukjente
end

--- Finner Wikidata-elementet: args.qid, (med opt.posisjon) første posisjonsparameter i malkallet
-- eller andre i #invoke, ellers sidens eget element.
-- @return qid|nil, info { sidensQid, egendefinert = bool, ugyldig = tekst|nil }
function p.finnElement(frame, args, opt)
	local kjerne = require('Modul:WikidataKjerne')
	local sidensQid = kjerne.sideElement()
	local info = { sidensQid = sidensQid, egendefinert = false }
	local oppgitt = args and args.qid
	if not oppgitt and opt and opt.posisjon then
		oppgitt = args and args[1]
		if not oppgitt and frame and frame.args and frame.args[2] then
			local v = mw.text.trim(tostring(frame.args[2]))
			if v ~= '' then oppgitt = v end
		end
	end
	if oppgitt and oppgitt ~= '' then
		oppgitt = mw.text.trim(oppgitt)
		if oppgitt:match('^Q[1-9]%d*$') and kjerne.erGyldigId(oppgitt) then
			info.egendefinert = (sidensQid ~= nil and oppgitt ~= sidensQid)
			return oppgitt, info
		end
		info.ugyldig = oppgitt
		return nil, info
	end
	return sidensQid, info
end

-- Sammenslåing og lasting -------------------------------------------------------------------------

local function dypKopi(v)
	if type(v) ~= 'table' then return v end
	local ut = {}
	for k, x in pairs(v) do ut[k] = dypKopi(x) end
	return ut
end
p.dypKopi = dypKopi

local function erListe(t)
	return type(t) == 'table' and (t[1] ~= nil or next(t) == nil)
end

--- Standard arv: tabeller med navngitte nøkler slås sammen rekursivt, lister erstattes helt,
-- og barnets verdier vinner. `arver` tas ikke med.
function p.slaaSammen(basis, over)
	local ut = dypKopi(basis)
	for k, v in pairs(over) do
		if k ~= 'arver' then
			if type(v) == 'table' and type(ut[k]) == 'table' and not erListe(v) and not erListe(ut[k]) then
				ut[k] = p.slaaSammen(ut[k], v)
			else
				ut[k] = dypKopi(v)
			end
		end
	end
	ut.arver = nil
	return ut
end

--- Laster en definisjon med arv.
-- @param prefiks string f.eks. 'Modul:Tabell/'
-- @param navn string
-- @param opt table|nil {
--   maksArv = 5,                              hvor mange nivåer `arver` som tillates
--   slaaSammen = function(forelder, barn, barnNavn) -> definisjon   (standard: p.slaaSammen)
--   rot = function(def, navn) -> definisjon   kalles på definisjonen uten arv (standard: dyp kopi)
--   skjema = skjema                           kontrolleres på hvert nivå før sammenslåing
--   motor = 'Modul:…'                         brukes i feilmeldinger
-- }
-- @return definisjon, problemer (liste med tekster fra skjemakontrollen)
function p.last(prefiks, navn, opt)
	opt = opt or {}
	local maksArv = opt.maksArv or 5
	local motor = opt.motor or (prefiks .. 'motor')
	local problemer = {}

	local function lastNivaa(n, dybde, sett)
		if sett[n] then
			error(motor .. ': Sirkulær arv i definisjonen «' .. n .. '»', 0)
		end
		sett[n] = true
		local raa
		if n:match('%.json$') then
			raa = dypKopi(mw.loadJsonData(prefiks .. n))
		else
			raa = require(prefiks .. n)
		end
		if type(raa) ~= 'table' then
			error(motor .. ': «' .. prefiks .. n .. '» returnerer ikke en tabell', 0)
		end
		if opt.skjema then
			for _, pr in ipairs(p.valider(raa, opt.skjema, n)) do table.insert(problemer, pr) end
		end
		if raa.arver then
			if dybde >= maksArv then
				if maksArv == 1 then
					error(motor .. ': Maks ett nivå med arver er tillatt (' .. navn .. ')', 0)
				end
				error(motor .. ': For dyp arv i definisjonen «' .. navn .. '» (maks ' .. maksArv .. ' nivåer)', 0)
			end
			local forelder = lastNivaa(raa.arver, dybde + 1, sett)
			return (opt.slaaSammen or p.slaaSammen)(forelder, raa, n)
		end
		if opt.rot then return opt.rot(raa, n) end
		return dypKopi(raa)
	end

	return lastNivaa(navn, 0, {}), problemer
end

-- Skjemakontroll ----------------------------------------------------------------------------------

local function typeOk(verdi, typer)
	if typer == 'any' then return true end
	local t = type(verdi)
	for ty in tostring(typer):gmatch('[^|]+') do
		if ty == t or ty == 'any' then return true end
	end
	return false
end

local function beskrivType(skjema)
	if type(skjema) == 'string' then return (skjema:gsub('|', ' eller ')) end
	if skjema.liste then return 'liste' .. (skjema.eller and (' eller ' .. skjema.eller) or '') end
	if skjema.verdier then return 'en av «' .. table.concat(skjema.verdier, '», «') .. '»' end
	return 'tabell' .. (skjema.eller and (' eller ' .. skjema.eller) or '')
end

local function sorterteNoekler(t)
	local ut = {}
	for k in pairs(t) do table.insert(ut, k) end
	table.sort(ut, function(a, b) return tostring(a) < tostring(b) end)
	return ut
end

--- Kontrollerer en definisjon mot et skjema.
-- @return liste med problemer, f.eks. «løp: kolonner[3].verdi: ukjent nøkkel «kvalifkator»»
function p.valider(verdi, skjema, sti)
	local problemer = {}
	local function feil(s, tekst)
		table.insert(problemer, (s ~= '' and (s .. ': ') or '') .. tekst)
	end
	local function sjekk(v, sk, s)
		if sk == nil or sk == 'any' then return end
		if type(sk) == 'string' then
			if not typeOk(v, sk) then
				feil(s, 'skal være ' .. beskrivType(sk) .. ', er ' .. type(v))
			end
			return
		end
		if sk.verdier then
			for _, lovlig in ipairs(sk.verdier) do
				if v == lovlig then return end
			end
			feil(s, 'ukjent verdi «' .. tostring(v) .. '» (lovlig: ' .. table.concat(sk.verdier, ', ') .. ')')
			return
		end
		if type(v) ~= 'table' then
			if not (sk.eller and typeOk(v, sk.eller)) then
				feil(s, 'skal være ' .. beskrivType(sk) .. ', er ' .. type(v))
			end
			return
		end
		if sk.liste then
			for k in pairs(v) do
				if type(k) ~= 'number' then
					feil(s, 'skal være en liste, men har nøkkelen «' .. tostring(k) .. '»')
				end
			end
			for i, x in ipairs(v) do
				sjekk(x, sk.liste, s .. '[' .. i .. ']')
			end
			return
		end
		local aapen = sk.aapen == true or (type(sk.aapen) == 'function' and sk.aapen(v))
		for _, k in ipairs(sorterteNoekler(v)) do
			local felt = sk.felt and sk.felt[k]
			local delSti = (s ~= '' and (s .. '.') or '') .. tostring(k)
			if felt then
				sjekk(v[k], felt, delSti)
			elseif not aapen then
				feil(s, 'ukjent nøkkel «' .. tostring(k) .. '»')
			end
		end
	end
	sjekk(verdi, skjema, '')
	if sti and sti ~= '' then
		for i, pr in ipairs(problemer) do problemer[i] = sti .. ': ' .. pr end
	end
	return problemer
end

--- Viser problemer som advarsler i forhåndsvisningen.
function p.advar(problemer, hva)
	if not mw.addWarning then return end
	for _, pr in ipairs(problemer or {}) do
		mw.addWarning((hva and (hva .. ': ') or '') .. pr)
	end
end

--- Wikitekst til /dok-sider: en tydelig liste over problemer, eller tom streng.
function p.dokProblemer(problemer)
	if not problemer or #problemer == 0 then return '' end
	local ut = { '<div class="error">Definisjonen har ' .. #problemer .. ' feil:</div>' }
	for _, pr in ipairs(problemer) do
		table.insert(ut, '* ' .. mw.text.nowiki(pr))
	end
	return table.concat(ut, '\n') .. '\n'
end

return p
