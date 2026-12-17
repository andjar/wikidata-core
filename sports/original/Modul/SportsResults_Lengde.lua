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

    local athletesData = {}
    local results = {}

    -- 1. Parse Main Event Participants (Overall Best Results & Details)
    for _, statement in ipairs(statements) do
        if statement.mainsnak and statement.mainsnak.datavalue then
            local qualifiers = statement.qualifiers or {}
            local athId = statement.mainsnak.datavalue.value.id
            
            local athName = mw.wikibase.getLabel(athId) or athId
            local wikiTitle = mw.wikibase.getSitelink(athId)
            local athleteLink = wikiTitle and ("[[" .. wikiTitle .. "|" .. athName .. "]]") or athName

            local teamStr = ""
            if qualifiers['P1268'] and qualifiers['P1268'][1] and qualifiers['P1268'][1].datavalue then
                teamStr = formatLib.buildFlag(qualifiers['P1268'][1].datavalue.value.id)
            end

            local rank = formatLib.getRank(qualifiers)
            local bestLength = formatLib.getLength(qualifiers)
            local sigEventBadge = formatLib.getSignificantEvent(qualifiers)
            local noteStr = formatLib.getNotes(qualifiers)
            local rowRefs = formatLib.extractReferences(statement, frame)

            if sigEventBadge ~= "" then
                if bestLength == "" then bestLength = sigEventBadge end
                if rank == "" then rank = "–" end
            end

            local athleteData = {
                id = athId,
                rankNum = tonumber(rank) or 999,
                rank = rank,
                nation = teamStr,
                athlete = athleteLink,
                result = bestLength,
                note = noteStr,
                refs = rowRefs,
                attempts = {}
            }
            
            -- Store by ID for easy attempt mapping later
            athletesData[athId] = athleteData
            table.insert(results, athleteData)
        end
    end

    -- 2. Parse Attempts via 'has part' (P527)
    local partStatements = entity:getBestStatements('P527')
    local numAttempts = #partStatements

    for i, partStmt in ipairs(partStatements) do
        if partStmt.mainsnak and partStmt.mainsnak.datavalue then
            local partId = partStmt.mainsnak.datavalue.value.id
            local partEntity = mw.wikibase.getEntity(partId)
            
            if partEntity then
                local partParticipants = partEntity:getBestStatements('P710')
                for _, pStmt in ipairs(partParticipants) do
                    if pStmt.mainsnak and pStmt.mainsnak.datavalue then
                        local athId = pStmt.mainsnak.datavalue.value.id
                        
                        -- If we have this athlete in the main results, add their attempt length
                        if athletesData[athId] then
                            local attemptLength = formatLib.getLength(pStmt.qualifiers)
                            -- Fallback to a dash if attemptLength returned an empty string
                            if attemptLength == "" then attemptLength = "–" end
                            athletesData[athId].attempts[i] = attemptLength
                        end
                    end
                end
            end
        end
    end

    -- Sort array based on primary rank
    table.sort(results, function(a, b) return a.rankNum < b.rankNum end)

    -- 3. HTML Table Builder
    local tbl = mw.html.create('table'):addClass('wikitable sortable'):css('text-align', 'center'):css('font-size', '90%')
    local header = tbl:tag('tr')
    
    header:tag('th'):wikitext(formatLib.msg('header_rank') or "Plass")
    header:tag('th'):wikitext(formatLib.msg('header_nation') or "Nasjon")
    header:tag('th'):wikitext(formatLib.msg('header_athlete') or "Utøver")

    -- Dynamically generate column headers for all available attempts
    for i = 1, numAttempts do
        header:tag('th'):wikitext(tostring(i))
    end

    header:tag('th'):wikitext(formatLib.msg('header_result') or "Resultat")
    header:tag('th'):wikitext(formatLib.msg('header_note') or "Note")

    for _, row in ipairs(results) do
        local tr = tbl:tag('tr')
        local bgColor, formattedRank = formatLib.getRankStyle(row.rank)
        if bgColor then tr:css('background-color', bgColor) end

        tr:tag('td'):wikitext(formattedRank)
        tr:tag('td'):attr('align', 'left'):wikitext(row.nation)
        tr:tag('td'):attr('align', 'left'):wikitext(row.athlete)

        -- Append each attempt result; fallback to '–' if an athlete skipped an attempt
        for i = 1, numAttempts do
            local attemptVal = row.attempts[i] or "–"
            tr:tag('td'):wikitext(attemptVal)
        end

        -- Emphasize final/best result by rendering it bold (if valid measure)
        local displayResult = row.result
        if displayResult ~= "" and displayResult ~= "X" and displayResult ~= "–" then
            displayResult = "'''" .. displayResult .. "'''"
        end

        tr:tag('td'):wikitext(displayResult)
        tr:tag('td'):wikitext(row.note .. row.refs)
    end

    return frame:preprocess(tostring(tbl))
end

return p