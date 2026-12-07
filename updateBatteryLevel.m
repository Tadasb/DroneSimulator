function nextLevel = updateBatteryLevel(currentLevel, drone, secondsPerStep)
    % Flight measurements from the latest flight tick:
    %   drone.IsPoweredOn             logical, true when the drone is on
    %   drone.HorizontalSpeed         grid units/s
    %   drone.HorizontalAcceleration  grid units/s^2
    %   drone.Altitude                m above ground
    %   drone.VerticalSpeed           m/s, positive during a climb
    %   drone.VerticalAcceleration    m/s^2

    % No battery drain while the drone is switched off.
    isPoweredOn = ~isfield(drone, 'IsPoweredOn') || drone.IsPoweredOn;
    if ~isPoweredOn
        nextLevel = currentLevel;
        return
    end

    % STUDENT EXERCISE: Replace the fixed rate with a function of drone state.
    % Choose a base rate and decide how travel speed, acceleration, and
    % climbing affect it. Remember that hovering still uses power.
    % Keep the rate nonnegative and express it in percentage points per second.
    % Compare battery use over the same time while landed, hovering, and climbing.
    idleRate = 0.1; % Avionics draw while landed (%/s).
    hoverRate = 0.7; % Additional draw to stay airborne (%/s).
    horizontalSpeedFactor = 0.025; % %/s per grid unit/s.
    horizontalAccelFactor = 0.002; % %/s per grid unit/s^2.
    climbRateFactor = 0.5; % %/s per m/s of upward speed.
    verticalAccelFactor = 0.2; % %/s per m/s^2 of upward acceleration.

    isAirborne = drone.Altitude > 0 || drone.VerticalSpeed > 0;
    drainRate = idleRate ...
        + hoverRate * isAirborne ...
        + horizontalSpeedFactor * abs(drone.HorizontalSpeed) ...
        + horizontalAccelFactor * abs(drone.HorizontalAcceleration) ...
        + climbRateFactor * max(0, drone.VerticalSpeed) ...
        + verticalAccelFactor * max(0, drone.VerticalAcceleration);
    drainRate = max(0, drainRate);

    nextLevel = min(100, max(0, currentLevel - drainRate * secondsPerStep));
end
