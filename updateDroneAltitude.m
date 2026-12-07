function altitude = updateDroneAltitude(altitude, climbControl, secondsPerStep)
    % The centered slider requests zero climb. Its ends request +/-3 m/s.
    commandedSpeed = 3 * (climbControl - 50) / 50;

    % STUDENT EXERCISE: Limit the change in vertical speed per step.
    % Use altitude.VerticalSpeed and secondsPerStep so takeoff and landing
    % ease in and out. Compare the result at two different update rates.
    maxVerticalAcceleration = 2; % m/s^2
    maxDeltaSpeed = maxVerticalAcceleration * max(0, secondsPerStep);
    speedDelta = commandedSpeed - altitude.VerticalSpeed;
    clampedDelta = min(maxDeltaSpeed, max(-maxDeltaSpeed, speedDelta));
    verticalSpeed = altitude.VerticalSpeed + clampedDelta;

    % Keep the drone between the ground and the simulations 30 m ceiling.
    nextHeight = min(30, max(0, altitude.Height + verticalSpeed * secondsPerStep));
    if secondsPerStep > 0
        altitude.VerticalSpeed = (nextHeight - altitude.Height) / secondsPerStep;
    end
    altitude.Height = nextHeight;
end
