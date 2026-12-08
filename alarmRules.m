function rules = alarmRules(batteryLevel, requiredReturnPercent)
    % Evaluate which alarms should currently be active based on batteryLevel (0..100%)
    % and requiredReturnPercent (0..100%), and return them sorted highest-to-lowest priority.

    % When called with 1 argument by app1.mlapp, read the latest return requirement
    % published by bindDroneControls / updateBatteryLevel.
    if nargin < 2
        if isappdata(0, 'DroneSimulator_RequiredReturnPercent')
            requiredReturnPercent = getappdata(0, 'DroneSimulator_RequiredReturnPercent');
        else
            requiredReturnPercent = 0;
        end
    end

    % Evaluate error and critical error conditions.
    isCriticalLow = batteryLevel <= 10;
    isInsufficientToReturn = requiredReturnPercent > 0 && batteryLevel < requiredReturnPercent;
    isLowError = batteryLevel <= 40;

    % Build the list of alarms paired with whether each condition is currently true.
    rules = [
        rule(AlarmAttributes.BatteryCritical(), isCriticalLow)
        rule(AlarmAttributes.ReturnBatteryCritical(), isInsufficientToReturn)
        rule(AlarmAttributes.BatteryLow(), isLowError)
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
