-- Target page: Modul:SportsUtilities
local p = {}
local i18n = require('Module:SportsUtilities/i18n')

-- ===== Localization =====

local function langChain()
    return { mw.language.getContentLanguage():getCode(), 'nb', 'en' }
end

-- Looks up a translated string by key: tries the wiki's content language,
-- then Norwegian Bokmål, then English. Extra args are applied with
-- string.format if the string contains placeholders like %s.
function p.msg(key, ...)
    local str
    for _, lang in ipairs(langChain()) do
        if i18n[lang] and i18n[lang][key] then
            str = i18n[lang][key]
            break
        end
    end
    str = str or key
    if select('#', ...) > 0 then
        str = string.format(str, ...)
    end
    return str
end

-- ===== Rank styling =====

local medalColors = {
    ["1"] = "#ffffcc",
    ["2"] = "#e6e6e6",
    ["3"] = "#eec591"
}

local rankPrefixes = {
    ["1"] = '<span style="display:none">01 </span>{{gold01}}',
    ["2"] = '<span style="display:none">02 </span>{{silver02}}',
    ["3"] = '<span style="display:none">03 </span>{{bronze03}}'
}

function p.getRankStyle(rank)
    local bg = medalColors[tostring(rank)]
    local formattedRank = rankPrefixes[tostring(rank)] or tostring(rank)
    return bg, formattedRank
end

-- ===== Wikidata reference extraction =====

function p.extractReferences(statement, frame)
    local rowRefs = ""
    if not statement.references then return rowRefs end

    local defaultSource = p.msg('ref_default_source')

    for _, refBlock in ipairs(statement.references) do
        if refBlock.snaks then
            local url = ""
            local refText = ""

            if refBlock.snaks['P854'] and refBlock.snaks['P854'][1].datavalue then
                url = refBlock.snaks['P854'][1].datavalue.value
            end

            if refBlock.snaks['P1476'] and refBlock.snaks['P1476'][1].datavalue then
                refText = refBlock.snaks['P1476'][1].datavalue.value.text
            elseif refBlock.snaks['P248'] and refBlock.snaks['P248'][1].datavalue then
                local statedIn = refBlock.snaks['P248'][1].datavalue.value.id
                refText = mw.wikibase.getLabel(statedIn) or p.msg('ref_unknown_source')
            else
                refText = defaultSource
            end

            local refContent = (url ~= "") and string.format('[%s %s]', url, refText) or refText

            if refContent ~= defaultSource or url ~= "" then
                local refName = "wd_" .. mw.hash.hashValue("md5", refContent)
                rowRefs = rowRefs .. frame:extensionTag('ref', refContent, { name = refName })
            end
        end
    end
    return rowRefs
end

-- ===== Flag / nation builder (unchanged — no UI literals to localize) =====

function p.buildFlag(entityId)
    local entity = mw.wikibase.getEntity(entityId)
    if not entity then return "" end

    local teamLabel = mw.wikibase.getLabel(entityId) or entityId
    local wikiTitle = mw.wikibase.getSitelink(entityId) or teamLabel

    local countryStatements = entity:getBestStatements('P17')
    if countryStatements and #countryStatements > 0 and countryStatements[1].mainsnak.datavalue then
        local countryId = countryStatements[1].mainsnak.datavalue.value.id
        local countryEntity = mw.wikibase.getEntity(countryId)
        local countryName = mw.wikibase.getLabel(countryId) or countryId

        if countryEntity and countryEntity.claims and countryEntity.claims['P297'] then
            local isoCode = countryEntity.claims['P297'][1].mainsnak.datavalue.value
            if isoCode ~= "" then
                return "{{flagg|" .. isoCode .. "|lenke=" .. wikiTitle .. "|lenketekst=" .. countryName .. "}}"
            end
        end

        return "[[" .. wikiTitle .. "|" .. countryName .. "]]"
    end

    if type(teamLabel) == "string" then
        return teamLabel:gsub(" at the.*", "")
    end
    return tostring(teamLabel)
end

-- ===== Badge builders (unchanged) =====

function p.makeRecordBadge(text, tooltip, bgColor, borderColor, textColor)
    textColor = textColor or "WHITE"
    return string.format(
        '<abbr title="%s" style="font-size:80%%; border-top-left-radius:0.6em; border-bottom-right-radius:0.6em; font-weight:bold; border:1px solid %s; background-color:%s; color:%s; padding:0 0.3em; text-decoration:none;">%s</abbr>',
        tooltip, borderColor, bgColor, textColor, text
    )
end

function p.makeExceptionBadge(text, tooltip, bgColor, borderColor, textColor)
    textColor = textColor or "WHITE"
    return string.format(
        '<abbr title="%s" style="font-size:80%%; border-top-right-radius:0.6em; border-bottom-left-radius:0.6em; font-weight:bold; border:2px solid %s; background-color:%s; color:%s; padding:0 0.3em; text-decoration:none;">%s</abbr>',
        tooltip, borderColor, bgColor, textColor, text
    )
end

-- ===== Characteristic -> badge mapping =====

-- Each key names an i18n code plus the badge's colors. Tooltip text always
-- comes from the live Wikidata label (see mapCharacteristic below) — there's
-- no manual translation to keep here.
local characteristicSpecs = {
    world_record         = { code = 'badge_world_record_code',        bg = 'DARKBLUE',  border = 'BLACK', text = 'WHITE' },
    championship_record  = { code = 'badge_championship_record_code', bg = 'ORANGERED', border = 'BLACK', text = 'WHITE' },
    european_record      = { code = 'badge_european_record_code',     bg = 'DARKGREEN', border = 'BLACK', text = 'WHITE' },
    national_record      = { code = 'badge_national_record_code',     bg = 'TEAL',      border = 'BLACK', text = 'WHITE' },
    season_best          = { code = 'badge_season_best_code',         bg = 'SLATEGRAY', border = 'BLACK', text = 'WHITE' },
    world_lead            = { code = 'badge_world_lead_code',          bg = 'SLATEGRAY', border = 'BLACK', text = 'WHITE' },
    european_lead          = { code = 'badge_european_lead_code',       bg = 'SLATEGRAY', border = 'BLACK', text = 'WHITE' },
    personal_best           = { code = 'badge_personal_best_code',       bg = 'LAVENDER',  border = 'BLACK', text = 'BLACK' },
    dnf                      = { code = 'badge_dnf_code', bg = 'RED',   border = 'BLACK', text = 'WHITE', exception = true },
    dns                      = { code = 'badge_dns_code', bg = 'RED',   border = 'LIME',  text = 'LIME',  exception = true },
    dsq                      = { code = 'badge_dsq_code', bg = 'BLACK', border = 'GREY',  text = 'WHITE', exception = true },
}

-- Wikidata QID of the qualifier's value item -> characteristic key. QIDs are
-- stable across time and language, unlike label text. An item with no entry
-- here simply produces no badge — nothing silently guesses at a match.
--
-- Format:
--   ['Q21142177'] = 'personal_best',
local characteristicByQid = {
    ['Q688615'] = 'world_record',
    ['Q13740903'] = 'championship_record',
    ['Q20588560'] = 'european_record',
    ['Q24034388'] = 'national_record',
    ['Q108756640'] = 'season_best',
    ['Q3304671'] = 'world_lead',
    ['Q110288132'] = 'european_lead',
    ['Q21142177'] = 'personal_best',
    ['Q1210380'] = 'dnf',
    ['Q1210382'] = 'dns',
    ['Q1229261'] = 'dsq'
}

-- Wikidata labels occasionally carry a trailing disambiguation, e.g.
-- "European leading (Europe leading)". Strip it so it doesn't leak into
-- the tooltip; if that ever eats a label that legitimately ends in
-- parentheses, drop this line and use the raw label instead.
local function cleanLabel(label)
    return label:gsub(" %b()$", ""):gsub("%s+$", "")
end

-- qid: Wikidata QID of the qualifier's value item
-- label: the item's current label in the wiki's language, as already
--        fetched by the caller via mw.wikibase.getLabel(qid) — used only
--        for the tooltip text, not for matching
function p.mapCharacteristic(qid, label)
    local specKey = qid and characteristicByQid[qid]
    if not specKey then return nil end

    local spec = characteristicSpecs[specKey]
    if not spec then return nil end

    local code = p.msg(spec.code)
    -- Tooltip comes straight from Wikidata's own label: it's already
    -- maintained in every language Wikidata covers via the standard label
    -- fallback chain, so there's no manual translation to keep in sync here.
    -- If a label is genuinely missing (shouldn't happen — every item should
    -- at least have an English label), show the raw QID instead of hiding
    -- the gap, so it's visible on the page and easy to go fix on Wikidata.
    local tooltip = (type(label) == "string" and label ~= "") and cleanLabel(label) or tostring(qid)

    if spec.exception then
        return p.makeExceptionBadge(code, tooltip, spec.bg, spec.border, spec.text)
    else
        return p.makeRecordBadge(code, tooltip, spec.bg, spec.border, spec.text)
    end
end

-- ===== Shared time formatter (unchanged) =====

function p.formatTime(seconds)
    if not seconds then return "" end
    local s = tonumber(seconds)
    if not s then return tostring(seconds) end

    local m = math.floor(s / 60)
    local rest = s - (m * 60)

    local timeStr = ""
    if m > 0 then
        timeStr = string.format("%d:%05.2f", m, rest)
    else
        timeStr = string.format("%.2f", rest)
    end
    return timeStr:gsub("%.", ",")
end

-- ===== Generic qualifier extractors =====

function p.getRank(qualifiers)
    if qualifiers['P1352'] and qualifiers['P1352'][1] and qualifiers['P1352'][1].datavalue then
        local val = qualifiers['P1352'][1].datavalue.value
        if type(val) == "table" then
            return tostring(val.amount or ""):gsub("^%+", "")
        else
            return tostring(val or "")
        end
    end
    return ""
end

function p.getLane(qualifiers)
    if qualifiers['P1545'] and qualifiers['P1545'][1] and qualifiers['P1545'][1].datavalue then
        return tostring(qualifiers['P1545'][1].datavalue.value or "")
    end
    return ""
end

function p.getTime(qualifiers)
    if qualifiers['P2781'] and qualifiers['P2781'][1] and qualifiers['P2781'][1].datavalue then
        local amountVal = qualifiers['P2781'][1].datavalue.value
        local rawTime = ""
        if type(amountVal) == "table" and amountVal.amount then
            rawTime = tostring(amountVal.amount):gsub("^%+", "")
        elseif type(amountVal) == "string" or type(amountVal) == "number" then
            rawTime = tostring(amountVal):gsub("^%+", "")
        end
        return p.formatTime(rawTime)
    end
    return ""
end

function p.getLength(qualifiers)
    if qualifiers['P2043'] and qualifiers['P2043'][1] then
        local snak = qualifiers['P2043'][1]
        if snak.snaktype == 'novalue' then
            return "X"
        elseif snak.datavalue then
            local amountVal = snak.datavalue.value
            if type(amountVal) == "table" and amountVal.amount then
                local amount = tostring(amountVal.amount):gsub("^%+", "")
                return amount:gsub("%.", ",")
            elseif type(amountVal) == "string" or type(amountVal) == "number" then
                local amount = tostring(amountVal):gsub("^%+", "")
                return amount:gsub("%.", ",")
            end
        end
    end
    return ""
end

function p.getSignificantEvent(qualifiers)
    if qualifiers['P793'] then
        for _, eventSnak in ipairs(qualifiers['P793']) do
            if eventSnak.datavalue then
                local eventId = eventSnak.datavalue.value.id
                local eventLabel = mw.wikibase.getLabel(eventId)
                local badge = p.mapCharacteristic(eventId, eventLabel)
                if badge then return badge end
            end
        end
    end
    return ""
end

function p.getNotes(qualifiers)
    local notes = {}
    if qualifiers['P1552'] then
        for _, noteSnak in ipairs(qualifiers['P1552']) do
            if noteSnak.datavalue then
                local noteId = noteSnak.datavalue.value.id
                local noteLabel = mw.wikibase.getLabel(noteId)
                local mapped = p.mapCharacteristic(noteId, noteLabel)
                if mapped then table.insert(notes, mapped) end
            end
        end
    end
    return table.concat(notes, " ")
end

function p.getAthletesList(qualifiers)
    local athletes = {}
    if qualifiers['P527'] then
        for _, athleteSnak in ipairs(qualifiers['P527']) do
            if athleteSnak.datavalue then
                local athId = athleteSnak.datavalue.value.id
                local athName = mw.wikibase.getLabel(athId) or athId
                local wikiTitle = mw.wikibase.getSitelink(athId)
                if type(athName) == "string" then
                    if wikiTitle and wikiTitle ~= "" then
                        table.insert(athletes, "[[" .. wikiTitle .. "|" .. athName .. "]]")
                    else
                        table.insert(athletes, athName)
                    end
                end
            end
        end
    end
    return table.concat(athletes, "<br>")
end

-- ===== Cross-event traversal helpers =====
-- Shared by the overview (all delegations, top 3 per event) and delegation
-- (one nation, every event) modules, so the individual-vs-relay merge only
-- has to be written once.
 
-- Comma/whitespace-separated QID string -> plain array of QID strings.
-- ['Q1, Q2 Q3'] -> {'Q1','Q2','Q3'}. Used for the competition-class filter
-- parameter; unlike buildFlag/getAthletesList this deliberately does NOT
-- resolve labels, since callers only need the QIDs to compare against P2094.
function p.splitQids(inputStr)
    local qids = {}
    if not inputStr then return qids end
    for qid in inputStr:gmatch("[^,%s]+") do
        table.insert(qids, qid)
    end
    return qids
end
 
-- True if eventEntity's 'competition class' (P2094) matches one of classQids,
-- or if classQids is empty/nil (no filter requested -> everything matches).
-- P2094 is still being back-filled on many event items, so an event with no
-- P2094 statement at all simply won't match a non-empty filter yet — same
-- "no silent guessing" behavior as the badge QID table.
function p.eventMatchesClasses(eventEntity, classQids)
    if not classQids or #classQids == 0 then return true end
    if not eventEntity then return false end
    local classStatements = eventEntity:getBestStatements('P2094')
    for _, st in ipairs(classStatements or {}) do
        if st.mainsnak and st.mainsnak.datavalue then
            local classId = st.mainsnak.datavalue.value.id
            for _, wanted in ipairs(classQids) do
                if classId == wanted then return true end
            end
        end
    end
    return false
end
 
-- Label, wiki article title, and (if present) raw ISO date for an event
-- item. Fetched once and shared by callers that need both the row data
-- (getEventResults) and the event's own metadata, instead of each doing
-- its own mw.wikibase.getEntity call.
--
-- date is read from 'point in time' (P585) on the event item. This hasn't
-- been seen on a live event item yet (unlike every other property this
-- module reads) — if it's not populated, or not the right property, the
-- date just comes back empty; nothing downstream breaks.
function p.getEventMeta(eventQid)
    local entity = mw.wikibase.getEntity(eventQid)
    if not entity then return nil end
 
    local label = mw.wikibase.getLabel(eventQid) or eventQid
    local wikiTitle = mw.wikibase.getSitelink(eventQid)
 
    local isoDate = ""
    local dateStatements = entity:getBestStatements('P585')
    if dateStatements and dateStatements[1] and dateStatements[1].mainsnak.datavalue then
        local rawTime = dateStatements[1].mainsnak.datavalue.value.time
        if rawTime then
            -- Wikidata time values look like "+2026-08-11T00:00:00Z";
            -- strip the leading sign and everything from T onward.
            isoDate = rawTime:gsub("^%+", ""):gsub("T.*$", "")
        end
    end
 
    return { entity = entity, label = label, wikiTitle = wikiTitle, isoDate = isoDate }
end
 
-- Normalized result rows for one event item, merging the two shapes results
-- can take. Now accepts optional filters to prevent Wikibase timeout crashes.
function p.getEventResults(eventQid, frame, filterDelegationQid, maxRank)
    local entity = mw.wikibase.getEntity(eventQid)
    if not entity then return {} end

    local results = {}

    local function resultAndNote(qualifiers)
        local result = p.getLength(qualifiers)
        if result == "" then result = p.getTime(qualifiers) end
        local sigEventBadge = p.getSignificantEvent(qualifiers)
        if result == "" and sigEventBadge ~= "" then result = sigEventBadge end
        return result, p.getNotes(qualifiers)
    end

    -- Individual events
    for _, statement in ipairs(entity:getBestStatements('P710') or {}) do
        if statement.mainsnak and statement.mainsnak.datavalue then
            local qualifiers = statement.qualifiers or {}
            
            -- 1. Extract cheap filter data first
            local rank = p.getRank(qualifiers)
            local rankNum = tonumber(rank) or 999
            
            local delegationQid = nil
            if qualifiers['P1268'] and qualifiers['P1268'][1] and qualifiers['P1268'][1].datavalue then
                delegationQid = qualifiers['P1268'][1].datavalue.value.id
            end

            -- 2. Only do expensive label/sitelink lookups if the row matches our filters
            if (not maxRank or rankNum <= maxRank) and (not filterDelegationQid or delegationQid == filterDelegationQid) then
                local athId = statement.mainsnak.datavalue.value.id
                local athName = mw.wikibase.getLabel(athId) or athId
                local wikiTitle = mw.wikibase.getSitelink(athId)
                local athleteLink = wikiTitle and ("[[" .. wikiTitle .. "|" .. athName .. "]]") or athName
                
                local nationStr = delegationQid and p.buildFlag(delegationQid) or ""
                local result, note = resultAndNote(qualifiers)

                table.insert(results, {
                    rankNum = rankNum,
                    rank = rank,
                    represents = delegationQid,
                    nation = nationStr,
                    athlete = athleteLink,
                    result = result,
                    note = note,
                    refs = frame and p.extractReferences(statement, frame) or ""
                })
            end
        end
    end

    -- Relay events
    for _, statement in ipairs(entity:getBestStatements('P1923') or {}) do
        if statement.mainsnak and statement.mainsnak.datavalue then
            local qualifiers = statement.qualifiers or {}
            
            -- 1. Extract cheap filter data first
            local teamQid = statement.mainsnak.datavalue.value.id
            local rank = p.getRank(qualifiers)
            local rankNum = tonumber(rank) or 999

            -- 2. Only do expensive lookups if the row matches our filters
            if (not maxRank or rankNum <= maxRank) and (not filterDelegationQid or teamQid == filterDelegationQid) then
                local nationStr = p.buildFlag(teamQid)
                local athleteStr = p.getAthletesList(qualifiers)
                local result, note = resultAndNote(qualifiers)

                table.insert(results, {
                    rankNum = rankNum,
                    rank = rank,
                    represents = teamQid,
                    nation = nationStr,
                    athlete = athleteStr,
                    result = result,
                    note = note,
                    refs = frame and p.extractReferences(statement, frame) or ""
                })
            end
        end
    end

    table.sort(results, function(a, b) return a.rankNum < b.rankNum end)
    return results
end

return p