-- Språkvalg holdes adskilt fra redaksjonelle regler for kildebruk.
local lang = mw.language.getContentLanguage()
local kode = lang:getCode()
local data = mw.loadJsonData('Modul:WikidataKjerne/data/sprak.json')
local profil = data[kode] or data[kode == 'no' and 'nb' or 'en']
local p = { kode = kode, profil = profil, lokale = { mul = true }, prioritet = {}, etiketter = {} }
for i, spraak in ipairs(data[kode] and profil.navn or (kode == 'no' and profil.navn or { kode })) do
	p.lokale[spraak] = true
	p.prioritet[spraak] = i
	table.insert(p.etiketter, spraak)
end
if not p.lokale.en then table.insert(p.etiketter, 'en') end
local skilleIso = profil.julianskSkille or '1582-10-15'
local sy, sm, sd = skilleIso:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
sy, sm, sd = tonumber(sy) or 1582, tonumber(sm) or 10, tonumber(sd) or 15
p.julianskSkille = {
	iso = string.format('%04d-%02d-%02d', sy, sm, sd),
	aar = sy, maaned = sm, dag = sd,
	sortTall = sy * 10000 + sm * 100 + sd,
}
function p.maaned(n)
	return lang:formatDate('F', string.format('2000-%02d-01', n))
end
return p
