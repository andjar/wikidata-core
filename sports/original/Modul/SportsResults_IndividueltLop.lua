-- Target page: Modul:SportsResults/IndividueltLøp
local p = {}
local formatLib = require('Module:SportsUtilities')

function p.main(frame)
    local args = frame.args
    if args[1] == nil or args[1] == "" then
        if frame.getParent then
            local parent = frame:getParent()
            if parent then args = parent.args end
        end
    end

    local qid = args and args[1] or nil
    local entity = qid and mw.wikibase.getEntity(qid) or mw.wikibase.getEntity()
    if not entity then return formatLib.msg('error_no_entity') end

    local statements = entity:getBestStatements('P710')
    if not statements or #statements == 0 then
        return formatLib.msg('error_no_participants')
    end

    local results = {}

    for _, statement in ipairs(statements) do
        if statement.mainsnak and statement.mainsnak.datavalue then
            local qualifiers = statement.qualifiers or {}

            -- 1. Athlete Data
            local athId = statement.mainsnak.datavalue.value.id
            local athName = mw.wikibase.getLabel(athId) or athId
            local wikiTitle = mw.wikibase.getSitelink(athId)
            local athleteLink = wikiTitle and ("[[" .. wikiTitle .. "|" .. athName .. "]]") or athName

            -- 2. Nation via 'represents' (P1268)
            local teamStr = ""
            if qualifiers['P1268'] and qualifiers['P1268'][1] and qualifiers['P1268'][1].datavalue then
                teamStr = formatLib.buildFlag(qualifiers['P1268'][1].datavalue.value.id)
            end

            -- 3. Use Shared General Extractors
            local rank = formatLib.getRank(qualifiers)
            local lane = formatLib.getLane(qualifiers)
            local raceTime = formatLib.getTime(qualifiers)
            local sigEventBadge = formatLib.getSignificantEvent(qualifiers)
            local noteStr = formatLib.getNotes(qualifiers)
            local rowRefs = formatLib.extractReferences(statement, frame)

            -- Handle DNF / DNS routing
            if sigEventBadge ~= "" then
                if raceTime == "" then raceTime = sigEventBadge end
                if rank == "" then rank = "–" end
            end

            table.insert(results, {
                rankNum = tonumber(rank) or 999,
                rank = rank,
                lane = lane,
                nation = teamStr,
                athlete = athleteLink,
                time = raceTime,
                note = noteStr,
                refs = rowRefs
            })
        end
    end

    table.sort(results, function(a, b) return a.rankNum < b.rankNum end)

    -- HTML Table Builder
    local tbl = mw.html.create('table'):addClass('wikitable sortable'):css('text-align', 'center'):css('font-size', '90%')
    local header = tbl:tag('tr')
    header:tag('th'):wikitext(formatLib.msg('header_rank'))
    --- header:tag('th'):wikitext(formatLib.msg('header_lane'))
    header:tag('th'):wikitext(formatLib.msg('header_nation'))
    header:tag('th'):wikitext(formatLib.msg('header_athlete'))
    header:tag('th'):wikitext(formatLib.msg('header_time'))
    header:tag('th'):wikitext(formatLib.msg('header_note'))

    for _, row in ipairs(results) do
        local tr = tbl:tag('tr')
        local bgColor, formattedRank = formatLib.getRankStyle(row.rank)

        if bgColor then tr:css('background-color', bgColor) end

        tr:tag('td'):wikitext(formattedRank)
        --- tr:tag('td'):wikitext(row.lane)
        tr:tag('td'):attr('align', 'left'):wikitext(row.nation)
        tr:tag('td'):attr('align', 'left'):wikitext(row.athlete)
        tr:tag('td'):wikitext(row.time)
        tr:tag('td'):wikitext(row.note .. row.refs)
    end

    return frame:preprocess(tostring(tbl))
end

return p