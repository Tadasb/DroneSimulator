classdef (Sealed) BatteryWarning < Alarm
    properties (Constant)
        ID       = 819239
        Name     = "BatteryWarning"
        Priority = Priority.LOW
        Message  = "Battery warning (test)"
    end
end
