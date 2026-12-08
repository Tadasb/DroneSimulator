function rules = alarmRules(batteryLevel, requiredReturnPercent, hasCrashed)
    % Evaluate which alarms should currently be active based on batteryLevel (0..100%),
    % requiredReturnPercent (0..100%), and crash state, sorted highest-to-lowest priority.

    % When called with 1 argument by app1.mlapp, read the latest return requirement
    % and crash flag published by bindDroneControls / updateBatteryLevel.
    if nargin < 2
        if isappdata(0, 'DroneSimulator_RequiredReturnPercent')
            requiredReturnPercent = getappdata(0, 'DroneSimulator_RequiredReturnPercent');
        else
            requiredReturnPercent = 0;
        end
    end
    if nargin < 3
        if isappdata(0, 'DroneSimulator_HasCrashed')
            hasCrashed = logical(getappdata(0, 'DroneSimulator_HasCrashed'));
        else
            hasCrashed = false;
        end
    end

    % Evaluate crash, critical error, and low-battery error conditions.
    isCriticalLow = batteryLevel <= 10;
    isInsufficientToReturn = requiredReturnPercent > 0 && batteryLevel < requiredReturnPercent;
    isLowError = batteryLevel <= 40;

    % Build the list of alarms paired with whether each condition is currently true.
    rules = [
        rule(AlarmAttributes.DroneCrashed(), hasCrashed)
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
