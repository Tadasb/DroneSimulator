% Concrete critical-priority alarm definition inside the +AlarmAttributes package.
% Triggered when total battery drops to 10% or below.
classdef (Sealed) BatteryCritical < Alarm

    properties (Constant)
        ID       = 819240
        Name     = "BatteryCritical"
        Priority = Priority.HIGH
        Message  = "CRITICAL ERROR: Battery dropped to 10% or below"
    end

end
