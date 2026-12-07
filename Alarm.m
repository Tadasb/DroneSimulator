classdef (Abstract) Alarm

    properties (Abstract, Constant)
        ID       (1,1) double
        Name     (1,1) string
        Priority (1,1) Priority
        Message  (1,1) string
    end

end