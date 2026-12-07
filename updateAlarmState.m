
function [state, activeEntries, headline] = updateAlarmState(state, rules, nowTime)
    if isempty(state)
        state.RaisedAt = NaT(size(rules));
        state.ClearedEntries = cell(0, 3);
    end

    activeEntries = cell(0, 3);
    clearedEntries = cell(0, 3);
    for index = 1:numel(rules)
        rule = rules(index);
        raisedAt = state.RaisedAt(index);

        if rule.IsActive
            if isnat(raisedAt)
                raisedAt = nowTime;
                state.RaisedAt(index) = raisedAt;
            end
            activeEntries(end + 1, :) = logRow(rule.Message, raisedAt, nowTime);
        elseif ~isnat(raisedAt)
            clearedEntries(end + 1, :) = logRow(rule.Message, raisedAt, nowTime);
            state.RaisedAt(index) = NaT;
        end
    end
    state.ClearedEntries = [clearedEntries; state.ClearedEntries];

    headline = '';
    if ~isempty(activeEntries)
        headline = activeEntries{1, 1};
        additionalCount = size(activeEntries, 1) - 1;
        if additionalCount > 0
            headline = sprintf('%s +%d', headline, additionalCount);
        end
    end
end

function entry = logRow(message, raisedAt, nowTime)
    elapsed = nowTime - raisedAt;
    elapsed.Format = 'hh:mm:ss';
    entry = {char(message), char(raisedAt, 'yyyy-MM-dd HH:mm:ss'), char(elapsed)};
end
