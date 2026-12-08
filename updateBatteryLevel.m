function nextLevel = updateBatteryLevel(currentLevel, drone, secondsPerStep)
    % Update battery energy (charging or discharging) for one battery tick and
    % return the new total battery percentage (0 to 100).
    %
    % Flight measurements from the latest flight tick:
    %   drone.IsPoweredOn             logical, true when the drone is on
    %   drone.IsCharging              logical, true when docked, landed, and off
    %   drone.HorizontalSpeed         grid units/s (m/s)
    %   drone.HorizontalAcceleration  grid units/s^2 (m/s^2)
    %   drone.Altitude                m above ground
    %   drone.VerticalSpeed           m/s, positive during a climb
    %   drone.VerticalAcceleration    m/s^2
    %   drone.Batteries               optional struct with Capacities, Energies,
    %                                 ChargeRatePerBattery, TotalPercent
    %   drone.ApplyBatteryUpdate      optional callback(energies, totalPct, netPower)

    % Use the multi-battery pack provided by bindDroneControls, or fall back to
    % a single virtual 300 Wh battery if this function is tested standalone.
    hasPack = isfield(drone, 'Batteries') && isstruct(drone.Batteries);
    if hasPack
        capacities = drone.Batteries.Capacities;
        energies = drone.Batteries.Energies;
        if isfield(drone.Batteries, 'ChargeRatePerBattery')
            chargeRatePerBattery = drone.Batteries.ChargeRatePerBattery;
        else
            chargeRatePerBattery = 2.5;
        end
        % If the user clicked "Recharge +10%" in the UI, add that energy into
        % the individual battery cells before calculating this tick's change.
        if currentLevel > drone.Batteries.TotalPercent + 1e-4
            addedEnergy = ((currentLevel - drone.Batteries.TotalPercent) / 100) * sum(capacities);
            energies = addEnergyEqually(energies, capacities, addedEnergy);
        end
    else
        capacities = 300;
        energies = capacities * min(100, max(0, currentLevel)) / 100;
        chargeRatePerBattery = 2.5;
    end

    dt = max(0, secondsPerStep);
    isCharging = isfield(drone, 'IsCharging') && drone.IsCharging;
    isPoweredOn = ~isfield(drone, 'IsPoweredOn') || drone.IsPoweredOn;

    if isCharging
        % Docked, landed, and powered off: charge every cell simultaneously
        % at the same Watt-hour rate (smaller cells hit 100% sooner).
        newEnergies = min(capacities, energies + chargeRatePerBattery * dt);
        if dt > 0
            netPower = sum(newEnergies - energies) / dt;
        else
            netPower = 0;
        end
    elseif ~isPoweredOn
        % Powered off away from the docking station: no charge and no drain.
        newEnergies = energies;
        netPower = 0;
    else
        % Powered on: compute total power draw (Wh/s) from flight state.
        % Drain rates in Wh/s across the multi-battery pack (300 Wh total).
        idlePower = 0.6;             % Landed and powered on
        hoverPower = 1.8;            % Minimal airborne rate (hovering)
        horizontalSpeedFactor = 0.15; % Wh/s per m/s
        horizontalAccelFactor = 0.005; % Wh/s per m/s^2
        climbFactor = 1.5;           % Wh/s per m/s upward
        descentFactor = 0.4;         % Wh/s per m/s downward
        verticalAccelFactor = 0.6;   % Wh/s per m/s^2 upward

        % Hovering uses hoverPower; moving horizontally or vertically adds load.
        isAirborne = drone.Altitude > 0 || abs(drone.VerticalSpeed) > 1e-3;
        if isAirborne
            drainPower = hoverPower ...
                + horizontalSpeedFactor * abs(drone.HorizontalSpeed) ...
                + horizontalAccelFactor * abs(drone.HorizontalAcceleration) ...
                + climbFactor * max(0, drone.VerticalSpeed) ...
                + descentFactor * max(0, -drone.VerticalSpeed) ...
                + verticalAccelFactor * max(0, drone.VerticalAcceleration);
        else
            drainPower = idlePower;
        end
        drainPower = max(0, drainPower);

        % Split the total energy drawn equally across remaining active batteries.
        newEnergies = drainEnergyEqually(energies, drainPower * dt);
        netPower = -drainPower;
    end

    % Compute the capacity-weighted total percentage across all batteries.
    totalCapacity = sum(capacities);
    if totalCapacity > 0
        nextLevel = min(100, max(0, 100 * sum(newEnergies) / totalCapacity));
    else
        nextLevel = 0;
    end

    % Push the updated per-cell energies back to bindDroneControls for display.
    if isfield(drone, 'ApplyBatteryUpdate') && isa(drone.ApplyBatteryUpdate, 'function_handle')
        drone.ApplyBatteryUpdate(newEnergies, nextLevel, netPower);
    end
end

function energies = addEnergyEqually(energies, capacities, addedEnergy)
    % Distribute addedEnergy evenly across batteries that are not yet full.
    % If a smaller battery fills up mid-step, spill the remainder into the others.
    remaining = max(0, addedEnergy);
    while remaining > 1e-9
        openIdx = find(energies < capacities - 1e-9);
        if isempty(openIdx)
            break
        end
        headroom = capacities(openIdx) - energies(openIdx);
        share = remaining / numel(openIdx);
        if all(headroom >= share - 1e-9)
            energies(openIdx) = min(capacities(openIdx), energies(openIdx) + share);
            remaining = 0;
        else
            minRoom = min(headroom);
            energies(openIdx) = min(capacities(openIdx), energies(openIdx) + minRoom);
            remaining = remaining - minRoom * numel(openIdx);
        end
    end
end

function energies = drainEnergyEqually(energies, totalDrain)
    % Draw totalDrain evenly across batteries that still have charge.
    % Once a smaller battery hits 0 Wh, remaining batteries share the full load.
    remaining = max(0, totalDrain);
    while remaining > 1e-9
        activeIdx = find(energies > 1e-9);
        if isempty(activeIdx)
            energies(:) = 0;
            break
        end
        available = energies(activeIdx);
        share = remaining / numel(activeIdx);
        if all(available >= share - 1e-9)
            energies(activeIdx) = max(0, energies(activeIdx) - share);
            remaining = 0;
        else
            minAvail = min(available);
            energies(activeIdx) = max(0, energies(activeIdx) - minAvail);
            remaining = remaining - minAvail * numel(activeIdx);
        end
    end
    energies(energies < 1e-9) = 0;
end
