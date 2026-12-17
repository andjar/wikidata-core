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
function p.maaned(n)
	return lang:formatDate('F', string.format('2000-%02d-01', n))
end
return p
