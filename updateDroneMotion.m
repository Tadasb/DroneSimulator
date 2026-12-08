function state = updateDroneMotion(state, throttle, turnInput, secondsPerStep, heightAboveGround, maxSpeedLimit)
    % Update drone heading (A/D turning) and forward/reverse velocity (W/S throttle)
    % without flipping heading when reversing. Max forward speed is 200 km/h (~55.56 m/s).
    % Inputs:
    %   state             struct with .Position ([x, y] m), .Heading (deg),
    %                     .ForwardSpeed (m/s), and .Velocity ([vx, vy] m/s)
    %   throttle          +1 (W forward), -1 (S slow/reverse), or 0 (brake)
    %   turnInput         +1 (A turn left/CCW), -1 (D turn right/CW), or 0
    %   secondsPerStep    time elapsed since the last flight tick (s)
    %   heightAboveGround current drone altitude above ground (m)
    %   maxSpeedLimit     optional forward speed cap in m/s (default 200/3.6 = 200 km/h)

    if ~isfield(state, 'ForwardSpeed')
        state.ForwardSpeed = 0;
    end
    if ~isfield(state, 'Velocity')
        state.Velocity = [0 0];
    end
    if nargin < 6 || isempty(maxSpeedLimit)
        maxSpeedLimit = 200 / 3.6;
    end

    % STUDENT EXERCISE: Return the unchanged state when heightAboveGround
    % is zero. Test with W/S/A/D held, first at ground
    % level and again after climbing. Use the actual height in meters.
    if heightAboveGround <= 0 || secondsPerStep <= 0
        if heightAboveGround <= 0
            state.ForwardSpeed = 0;
            state.Velocity = [0 0];
        end
        return
    end

    dt = max(0, secondsPerStep);
    maxReverseSpeed = min(maxSpeedLimit, 25); % Up to 90 km/h in reverse
    accelRate = 32;        % m/s^2 forward acceleration (0..200 km/h in ~1.74 s)
    reverseAccelRate = 22; % m/s^2 reverse acceleration
    brakeDecel = 45;       % m/s^2 rapid braking when neither W nor S is held
    turnRate = 120;        % deg/s yaw rate (+ left/CCW, - right/CW)

    % Turn left (A) or right (D); heading=0 points up (+Y).
    state.Heading = mod(state.Heading + turnInput * turnRate * dt + 180, 360) - 180;

    % Update signed ForwardSpeed without turning the drone around when reversing.
    v = state.ForwardSpeed;
    if throttle > 0
        if v < 0
            v = min(0, v + brakeDecel * dt);
        elseif v > maxSpeedLimit
            v = max(maxSpeedLimit, v - brakeDecel * dt);
        else
            v = min(maxSpeedLimit, v + accelRate * dt);
        end
    elseif throttle < 0
        if v > 0
            v = max(0, v - brakeDecel * dt);
        elseif v < -maxReverseSpeed
            v = min(-maxReverseSpeed, v + brakeDecel * dt);
        else
            v = max(-maxReverseSpeed, v - reverseAccelRate * dt);
        end
    else
        if v > 0
            v = max(0, v - brakeDecel * dt);
        elseif v < 0
            v = min(0, v + brakeDecel * dt);
        end
    end

    % Move along the drone's current heading (negative v moves backward along heading).
    forward = [-sind(state.Heading), cosd(state.Heading)];
    state.ForwardSpeed = v;
    state.Velocity = v * forward;
    state.Position = state.Position + state.Velocity * dt;
end
