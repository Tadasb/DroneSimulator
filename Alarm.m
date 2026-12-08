% Abstract base class (blueprint) that every alarm in +AlarmAttributes inherits from.
% An Abstract class cannot be created directly; subclasses must define all 4 Constant properties.
classdef (Abstract) Alarm

    properties (Abstract, Constant)
        ID       (1,1) double
        Name     (1,1) string
        Priority (1,1) Priority
        Message  (1,1) string
    end

end