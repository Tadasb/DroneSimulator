function rules = alarmRules(batteryLevel)
    batteryBelowThreshold = batteryLevel < 99;

    rules = [
        rule(AlarmAttributes.BatteryLow(), batteryBelowThreshold)
        rule(AlarmAttributes.BatteryWarning(), batteryBelowThreshold)
    ];

    % The first active row supplies the banner. Ties follow the list above.
    % This can be extended with new functions.
    priorities = [rules.Priority];
    order = [find(priorities == Priority.HIGH), ...
        find(priorities == Priority.MEDIUM), find(priorities == Priority.LOW)];
    rules = rules(order);
end

function result = rule(alarm, isActive)
    result = struct('Message', alarm.Message, 'Priority', alarm.Priority, ...
        'IsActive', isActive);
end
