-- Target page: Modul:SportsResults/Semifinals
-- Fetches parts of a main event, filters for semi-finals (Q599999), 
-- and outputs a separate wikitable for each heat without medal formatting.
--
-- Usage: {{#invoke:SportsResults/Semifinals|main|Q1234567}}

local p = {}
local utils = require('Module:SportsUtilities')

function p.main(frame)
    local args = frame.args
    if args[1] == nil or args[1] == "" then
        if frame.getParent then
            local parent = frame:getParent()
            if parent then args = parent.args end
        end
    end

    local eventQid = args and args[1]
    if eventQid == "" then eventQid = nil end
    
    local eventEntity = eventQid and mw.wikibase.getEntity(eventQid) or mw.wikibase.getEntity()
    if not eventEntity then return utils.msg('error_no_entity') end
    
    if not eventQid then eventQid = mw.wikibase.getEntityIdForCurrentPage() end

    -- main event --(P527, has part(s))--> heats/semi-finals
    local partStatements = eventEntity:getBestStatements('P527')
    if not partStatements or #partStatements == 0 then
        return "No parts (P527) found for this event."
    end

    local output = {}

    for _, st in ipairs(partStatements) do
        if st.mainsnak and st.mainsnak.datavalue then
            local partQid = st.mainsnak.datavalue.value.id
            local partEntity = mw.wikibase.getEntity(partQid)
            
            -- Check if this specific part is an instance of (P31) semi-final (Q599999)
            local isSemiFinal = false
            if partEntity then
                local instanceStatements = partEntity:getBestStatements('P31')
                for _, inst in ipairs(instanceStatements) do
                    if inst.mainsnak and inst.mainsnak.datavalue and inst.mainsnak.datavalue.value.id == 'Q599999' then
                        isSemiFinal = true
                        break
                    end
                end
            end

            -- If it's a semi-final, generate its table
            if isSemiFinal then
                local heatLabel = mw.wikibase.getLabel(partQid) or partQid
                table.insert(output, "'''" .. heatLabel .. "'''")
                
                local results = utils.getEventResults(partQid, frame)
                
                local tbl = mw.html.create('table'):addClass('wikitable sortable'):css('font-size', '90%')
                local header = tbl:tag('tr')
                
                header:tag('th'):wikitext(utils.msg('header_rank') or 'Plassering')
                header:tag('th'):wikitext(utils.msg('header_nation') or 'Nasjon')
                header:tag('th'):wikitext(utils.msg('header_athlete') or 'Utøver')
                header:tag('th'):wikitext(utils.msg('header_result') or 'Resultat')
                header:tag('th'):wikitext(utils.msg('header_ref') or 'Ref')

                for _, row in ipairs(results) do
                    local tr = tbl:tag('tr')
                    
                    -- Output the raw rank directly, skipping the medal colors/icons
                    tr:tag('td'):attr('align', 'center'):wikitext(row.rank)
                    tr:tag('td'):wikitext(row.nation)
                    tr:tag('td'):wikitext(row.athlete)
                    
                    local resultText = row.result
                    if row.note and row.note ~= "" then 
                        resultText = resultText .. " " .. row.note 
                    end
                    tr:tag('td'):wikitext(resultText)
                    tr:tag('td'):wikitext(row.refs)
                end
                
                table.insert(output, tostring(tbl))
            end
        end
    end
    
    if #output == 0 then
        return "No semi-finals (Q599999) were found in the parts for this event."
    end

    return frame:preprocess(table.concat(output, "\n\n"))
end

return p