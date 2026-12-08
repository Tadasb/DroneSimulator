% Concrete critical-priority alarm definition inside the +AlarmAttributes package.
% Triggered when the drone hits 0 m elevation while flying or crashes mid-air.
classdef (Sealed) DroneCrashed < Alarm

    properties (Constant)
        ID       = 819242
        Name     = "DroneCrashed"
        Priority = Priority.HIGH
        Message  = "CRASH ERROR: Drone destroyed — GAME OVER (Score: 0)"
    end

end
