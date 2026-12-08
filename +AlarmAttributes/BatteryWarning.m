% Concrete low-priority test alarm definition inside the +AlarmAttributes package.
% "Sealed" prevents further subclassing; inherits the required structure from Alarm.
classdef (Sealed) BatteryWarning < Alarm
    properties (Constant)
        ID       = 819239
        Name     = "BatteryWarning"
        Priority = Priority.LOW
        Message  = "Battery warning (test)"
    end
end
