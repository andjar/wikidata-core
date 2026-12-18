-- Velg gammel eller ny infoboks før vi setter inn den første fotnoten.
local p = {}
local function velg(a, lokale)
	if a.aktiv ~= 'ja' or not a.skjema then return end
	local motor = require('Modul:Infoboks/motor')
	local skjema, blokker, feil = motor.losSkjema(a.skjema, lokale.blokker)
	if #blokker > 0 or #feil > 0 then return end
	local tillatt, parametre = {}, {}
	for navn in (a.tillatt or ''):gmatch('[^,]+') do tillatt[mw.text.trim(navn)] = true end
	for navn, felt in pairs(motor.templatedataData(a.skjema, skjema).params) do
		parametre[navn] = navn
		for _, alias in ipairs(felt.aliases or {}) do parametre[alias] = navn end
	end
	local sett = {}
	for navn, verdi in pairs(lokale) do
		if mw.text.trim(verdi) ~= '' then
			local felt = parametre[navn]
			if not felt or not tillatt[navn] or sett[felt] then return end
			sett[felt] = true
		end
	end
	return skjema
end

--- Bruker den gamle malen med mindre forsøket er aktivt og alle utfylte parametre
-- er tillatt i det nye skjemaet. Etter at vi har begynt å bygge den nye boksen,
-- kan vi ikke lenger gå tilbake uten fare for doble fotnoter.
function p.vis(frame)
	local a = frame.args
	if not a.gammel or mw.text.trim(a.gammel) == '' then
		return '<span class="error">Oppgi gammel=navn på en separat kopi av den gamle malen.</span>'
	end
	local forelder = frame:getParent()
	local lokale = {}
	for k, v in pairs(forelder and forelder.args or {}) do lokale[k] = v end
	local ok, skjema = pcall(velg, a, lokale)
	if ok and skjema then
		return require('Modul:Infoboks/motor').tegn(frame, a.skjema, nil, skjema)
	end
	if not ok then mw.addWarning('Kontroller infoboksskjemaet. Bruker gammel mal.') end
	return frame:expandTemplate{ title = a.gammel, args = lokale }
end
return p
