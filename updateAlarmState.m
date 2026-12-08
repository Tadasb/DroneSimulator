function [state, activeEntries, headline] = updateAlarmState(state, rules, nowTime)
    % Track when each alarm started, how long it has been active, and archive
    % cleared alarms so the Alarm Logs tab and top banner stay up to date.
    %
    % Inputs:
    %   state    previous alarm state struct (empty [] on the very first run)
    %   rules    priority-sorted array of rule structs from alarmRules()
    %   nowTime  current timestamp (datetime('now'))

    % First run: allocate one NaT ("Not-a-Time") slot per rule and an empty log.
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
            % Newly raised alarm: stamp the exact start time.
            if isnat(raisedAt)
                raisedAt = nowTime;
                state.RaisedAt(index) = raisedAt;
            end
            activeEntries(end + 1, :) = logRow(rule.Message, raisedAt, nowTime);
        elseif ~isnat(raisedAt)
            % Alarm just cleared: record its final duration and reset its slot to NaT.
            clearedEntries(end + 1, :) = logRow(rule.Message, raisedAt, nowTime);
            state.RaisedAt(index) = NaT;
        end
    end
    % Prepend newly cleared alarms so the most recent history appears at the top.
    state.ClearedEntries = [clearedEntries; state.ClearedEntries];

    % Build the banner text from the highest-priority active alarm (+N if more are active).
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
    % Format one table row as {Message, RaisedAtTimestamp, ElapsedDuration}.
    elapsed = nowTime - raisedAt;
    elapsed.Format = 'hh:mm:ss';
    entry = {char(message), char(raisedAt, 'yyyy-MM-dd HH:mm:ss'), char(elapsed)};
end
