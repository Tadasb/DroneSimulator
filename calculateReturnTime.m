function [etaSeconds, distanceMeters, requiredBatteryPercent] = calculateReturnTime(position, homePosition, altitudeHeight, speedPercent, totalCapacityWh)
    % Calculate horizontal distance (m), estimated time (s), and estimated
    % battery percentage (%) required to return to the docking station and land.
    % Inputs:
    %   position        current drone [x, y] position in grid units (m)
    %   homePosition    docking station [x, y] coordinates (m)
    %   altitudeHeight  current altitude above ground (m)
    %   speedPercent    optional target horizontal speed % (default 100)
    %   totalCapacityWh optional total battery pack capacity in Wh (default 6000)
    if nargin < 4 || isempty(speedPercent)
        speedPercent = 100;
    end
    if nargin < 5 || isempty(totalCapacityWh)
        totalCapacityWh = 6000;
    end

    maxHorizontalSpeed = 200 / 3.6; % m/s (200 km/h) at 100% speed (matches updateDroneMotion)
    maxVerticalSpeed = 60;          % m/s (matches updateDroneAltitude)
    maxVerticalAccel = 40;          % m/s^2 (matches updateDroneAltitude)
    dockRadius = 5;                 % m around home considered "at the station"
    minTransitHeight = 5;           % m minimum safe height used during return transit

    % Power model constants (Wh/s), matching updateBatteryLevel.m.
    hoverPower = 1.8;
    horizontalSpeedFactor = 0.15;
    horizontalDragFactor = 0.008;
    climbFactor = 0.25;
    descentFactor = 0.08;

    % Straight-line horizontal distance to the docking pad center.
    distanceMeters = norm(homePosition - position);
    if distanceMeters <= dockRadius && altitudeHeight <= 0.01
        etaSeconds = 0;
        requiredBatteryPercent = 0;
        return
    end

    if distanceMeters > dockRadius
        % Segment 1: climb to at least minTransitHeight before flying home.
        climbDistance = max(0, minTransitHeight - altitudeHeight);
        climbTime = verticalTravelTime(climbDistance, maxVerticalSpeed, maxVerticalAccel);
        transitHeight = max(altitudeHeight, minTransitHeight);

        % Segment 2: fly horizontally at >= 50% speed so ETA stays bounded even if slider is 0.
        returnSpeedPercent = max(50, speedPercent);
        horizontalSpeed = maxHorizontalSpeed * returnSpeedPercent / 100;
        horizontalTime = distanceMeters / horizontalSpeed;
    else
        % Already hovering over the docking station: only descent time remains.
        climbTime = 0;
        horizontalTime = 0;
        horizontalSpeed = 0;
        transitHeight = altitudeHeight;
    end

    % Segment 3: descend smoothly from transitHeight down to 0 m.
    descentTime = verticalTravelTime(transitHeight, maxVerticalSpeed, maxVerticalAccel);
    etaSeconds = climbTime + horizontalTime + descentTime;

    % Sum energy required for all three segments and express as % of total capacity.
    climbEnergy = climbTime * (hoverPower + climbFactor * maxVerticalSpeed);
    horizontalEnergy = horizontalTime * (hoverPower + horizontalSpeedFactor * horizontalSpeed ...
        + horizontalDragFactor * horizontalSpeed^2);
    descentEnergy = descentTime * (hoverPower + descentFactor * maxVerticalSpeed);
    requiredEnergyWh = climbEnergy + horizontalEnergy + descentEnergy;

    if totalCapacityWh > 0
        requiredBatteryPercent = 100 * requiredEnergyWh / totalCapacityWh;
    else
        requiredBatteryPercent = 0;
    end
end

function duration = verticalTravelTime(distance, maxSpeed, maxAccel)
    % Time to cover a vertical distance starting from rest under a speed cap
    % (maxSpeed) and acceleration cap (maxAccel).
    if distance <= 0
        duration = 0;
        return
    end

    % Distance required to accelerate from 0 up to maxSpeed: d = v^2 / (2a).
    rampDistance = maxSpeed^2 / (2 * maxAccel);
    if distance <= rampDistance
        % Short move: never reaches maxSpeed, so use d = 0.5 * a * t^2.
        duration = sqrt(2 * distance / maxAccel);
    else
        % Longer move: accelerate up to maxSpeed, then cruise at maxSpeed.
        duration = (maxSpeed / maxAccel) + (distance - rampDistance) / maxSpeed;
    end
end
