function nextLevel = updateBatteryLevel(currentLevel, drone, secondsPerStep)
    % Flight measurements from the latest flight tick:
    %   drone.HorizontalSpeed         grid units/s
    %   drone.HorizontalAcceleration  grid units/s^2
    %   drone.Altitude                m above ground
    %   drone.VerticalSpeed           m/s, positive during a climb
    %   drone.VerticalAcceleration    m/s^2

    % STUDENT EXERCISE: Replace the fixed rate with a function of drone state.
    % Choose a base rate and decide how travel speed, acceleration, and
    % climbing affect it. Remember that hovering still uses power.
    % Keep the rate nonnegative and express it in percentage points per second.
    % Compare battery use over the same time while landed, hovering, and climbing.

    drainRate = 0.05 * drone.HorizontalSpeed + 0.05 * drone.HorizontalAcceleration + 0.05 * drone.VerticalAcceleration + 0.05 * drone.VerticalSpeed + 0.05 * drone.VerticalAcceleration; +0.1

    nextLevel = min(100, max(0, currentLevel - drainRate * secondsPerStep));
end
