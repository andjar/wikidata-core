-- Feltnavn, Wikidata-egenskap, formaterer, utvalg og kilderegel.
local katalog = {
	befolkning = { 'Innbyggere', 'P1082', 'tall med år', { nyeste = 'P585' }, 'krev' },
	areal = { 'Areal', 'P2046', 'mengde', 'beste', 'krev' },
	['født'] = { 'Født', 'P569', 'dato' },
	['død'] = { 'Død', 'P570', 'dato' },
	yrke = { 'Yrke', 'P106', 'lenke', 'alle' },
	statsborgerskap = { 'Statsborgerskap', 'P27', 'lenke', 'alle' },
	arkitekt = { 'Arkitekt', 'P84', 'lenke', 'alle' },
	grunnlagt = { 'Grunnlagt', 'P571', 'dato' },
	['byggeår'] = { 'Oppført', 'P571', 'dato' },
	land = { 'Land', 'P17', 'lenke' },
	kommune = { 'Kommune', 'P131', 'lenke' },
	vern = { 'Vernestatus', 'P1435', 'lenke', 'alle' },
	['høyde'] = { 'Høyde', 'P2048', 'mengde', 'beste', 'krev' },
	nettsted = { 'Nettsted', 'P856', 'url' },
	['utgivelsesår'] = { 'Utgivelsesår', 'P577', 'år' },
	utgitt = { 'Utgitt', 'P577', 'dato' },
	forfatter = { 'Forfatter', 'P50', 'lenke', 'alle' },
	oversetter = { 'Oversetter', 'P655', 'lenke', 'alle' },
	sjanger = { 'Sjanger', 'P136', 'lenke', 'alle' },
	['språk'] = { 'Språk', 'P407', 'lenke', 'alle' },
	verk = { 'Utgave av', 'P629', 'lenke' },
	deltaker = { 'Deltaker', 'P710', 'lenke', 'alle' },
	plassering = { 'Plassering', 'P1352', 'tall' },
	tid = { 'Tid', 'P2781', 'varighet' },
	resultat = { 'Resultat', 'P2043', 'mengde' },
}

local p = {}
--- Gir en egen kopi av feltet, slik at en mal kan endre kildekravet uten å påvirke
-- andre maler. Eksempelvis gir felt('arkitekt').wikidata.property verdien P84. Ukjent navn gir nil.
function p.felt(navn)
	local f = katalog[navn]
	if not f then return nil end
	local velg = f[4] or 'beste'
	if type(velg) == 'table' then velg = { nyeste = velg.nyeste } end
	local spec = {
		property = f[2], format = f[3], velg = velg, kilde = f[5] or 'vis',
	}
	if navn == 'befolkning' then spec.utenKvalifikator = 'P518' end
	return { id = navn, label = f[1], param = { navn }, wikidata = spec }
end
return p
