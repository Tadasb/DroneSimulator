function altitude = updateDroneAltitude(altitude, climbControl, secondsPerStep)
    % Update vertical height (Z, in meters) and vertical speed (m/s) for one tick.
    % Inputs:
    %   altitude        struct with .Height (m) and .VerticalSpeed (m/s)
    %   climbControl    slider value from 0 (Descend) to 100 (Climb), 50 = Hold
    %   secondsPerStep  time elapsed since the last flight tick (s)
    %
    % The centered slider requests zero climb. Its ends request +/-60 m/s.
    commandedSpeed = 60 * (climbControl - 50) / 50;

    % STUDENT EXERCISE: Limit the change in vertical speed per step.
    % Use altitude.VerticalSpeed and secondsPerStep so takeoff and landing
    % ease in and out. Compare the result at two different update rates.
    % Cap how much vertical speed can change in one tick so motion eases smoothly
    % regardless of whether the timer runs fast or slow.
    maxVerticalAcceleration = 40; % m/s^2
    maxDeltaSpeed = maxVerticalAcceleration * max(0, secondsPerStep);
    speedDelta = commandedSpeed - altitude.VerticalSpeed;
    clampedDelta = min(maxDeltaSpeed, max(-maxDeltaSpeed, speedDelta));
    verticalSpeed = altitude.VerticalSpeed + clampedDelta;

    % Keep the drone between the ground and the simulation's 500 m ceiling.
    nextHeight = min(500, max(0, altitude.Height + verticalSpeed * secondsPerStep));

    % Recompute actual VerticalSpeed from the clamped height change so hitting
    % the 0 m ground or 500 m ceiling automatically zeroes out vertical speed.
    if secondsPerStep > 0
        altitude.VerticalSpeed = (nextHeight - altitude.Height) / secondsPerStep;
    end
    altitude.Height = nextHeight;
end
