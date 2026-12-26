-- Modul:Befolkning
-- Overgangsmodul som videresender til Modul:Wikidatatekst.
local wt = require('Modul:Wikidatatekst')
return { vis = wt.befolkning, kilde = wt.kilde }
