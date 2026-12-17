-- Target page: Modul:SportsResults/Lagstafett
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

    -- Relay events query 'participating team' (P1923)
    local statements = entity:getBestStatements('P1923')
    if not statements or #statements == 0 then return formatLib.msg('error_no_teams') end

    local results = {}

    for _, statement in ipairs(statements) do
        if statement.mainsnak and statement.mainsnak.datavalue then
            local qualifiers = statement.qualifiers or {}

            -- 1. Extract Nation / Team using shared library
            local teamId = statement.mainsnak.datavalue.value.id
            local teamStr = formatLib.buildFlag(teamId)

            -- 2. Use Shared General Extractors
            local rank = formatLib.getRank(qualifiers)
            local lane = formatLib.getLane(qualifiers)
            local raceTime = formatLib.getTime(qualifiers)
            local athletesStr = formatLib.getAthletesList(qualifiers)
            local noteStr = formatLib.getNotes(qualifiers)
            local rowRefs = formatLib.extractReferences(statement, frame)

            table.insert(results, {
                rankNum = tonumber(rank) or 999,
                rank = rank,
                lane = lane,
                nation = teamStr,
                athletes = athletesStr,
                time = raceTime,
                note = noteStr,
                refs = rowRefs
            })
        end
    end

    table.sort(results, function(a, b) return a.rankNum < b.rankNum end)

    -- HTML Table Builder
    local tbl = mw.html.create('table'):addClass('wikitable sortable'):css('text-align', 'center')
    local header = tbl:tag('tr')
    header:tag('th'):wikitext(formatLib.msg('header_rank'))
    header:tag('th'):wikitext(formatLib.msg('header_lane'))
    header:tag('th'):wikitext(formatLib.msg('header_nation'))
    header:tag('th'):wikitext(formatLib.msg('header_athletes'))
    header:tag('th'):wikitext(formatLib.msg('header_time'))
    header:tag('th'):wikitext(formatLib.msg('header_note'))

    for _, row in ipairs(results) do
        local tr = tbl:tag('tr')
        local bgColor, formattedRank = formatLib.getRankStyle(row.rank)

        if bgColor then tr:css('background-color', bgColor) end

        tr:tag('td'):wikitext(formattedRank)
        tr:tag('td'):wikitext(row.lane)
        tr:tag('td'):attr('align', 'left'):wikitext(row.nation)
        tr:tag('td'):attr('align', 'left'):wikitext(row.athletes)
        tr:tag('td'):wikitext(row.time)
        tr:tag('td'):wikitext(row.note .. row.refs)
    end

    return frame:preprocess(tostring(tbl))
end

return p