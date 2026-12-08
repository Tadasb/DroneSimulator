function rules = alarmRules(batteryLevel)
    % Evaluate which alarms should currently be active based on batteryLevel (0..100%),
    % and return them sorted from highest priority to lowest priority.

    % Trigger condition shared by both starter test alarms.
    batteryBelowThreshold = batteryLevel < 99;

    % Build the list of alarms paired with whether each condition is currently true.
    rules = [
        rule(AlarmAttributes.BatteryLow(), batteryBelowThreshold)
        rule(AlarmAttributes.BatteryWarning(), batteryBelowThreshold)
    ];

    % Sort rows so HIGH priority comes first, then MEDIUM, then LOW.
    % The first active row supplies the banner. Ties follow the list above.
    % This can be extended with new functions.
    priorities = [rules.Priority];
    order = [find(priorities == Priority.HIGH), ...
        find(priorities == Priority.MEDIUM), find(priorities == Priority.LOW)];
    rules = rules(order);
end

function result = rule(alarm, isActive)
    % Pack an Alarm object and its boolean state into a simple struct for updateAlarmState.
    result = struct('Message', alarm.Message, 'Priority', alarm.Priority, ...
        'IsActive', isActive);
end
