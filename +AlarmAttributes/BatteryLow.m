% Concrete alarm definition inside the +AlarmAttributes package.
% "Sealed" prevents further subclassing; inherits the required structure from Alarm.
classdef (Sealed) BatteryLow < Alarm

    properties (Constant)
        ID       = 819238
        Name     = "BatteryLow"
        Priority = Priority.MEDIUM
        Message  = "Battery is low"
    end

end