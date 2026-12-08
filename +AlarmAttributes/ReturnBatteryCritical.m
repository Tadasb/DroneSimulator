% Concrete critical-priority alarm definition inside the +AlarmAttributes package.
% Triggered when total battery drops below the percentage needed to fly back home.
classdef (Sealed) ReturnBatteryCritical < Alarm

    properties (Constant)
        ID       = 819241
        Name     = "ReturnBatteryCritical"
        Priority = Priority.HIGH
        Message  = "CRITICAL ERROR: Battery below level required to fly back home"
    end

end
