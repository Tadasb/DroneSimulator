function [flightTimer, readFlightState] = bindDroneControls(app)
    % Wire keyboard input, telemetry UI, multi-battery display, Power switch,
    % and Back-to-Home autopilot to the app, and start the 20 Hz flight loop.
    %
    % How this file is structured (closure pattern):
    %   Variables declared here (state, altitude, batteryEnergies, etc.) are
    %   shared by all the nested functions below. This lets the fast flight
    %   timer, keyboard callbacks, and 1-second battery timer share live state
    %   without using global variables.
    %
    % Returns:
    %   flightTimer      0.05 s timer started by startupFcn in app1.mlapp
    %   readFlightState  function handle (@getFlightState) called every 1 s by app1

    % Docking station center in world grid units (displayed as 0.0 m, 0.0 m).
    homePosition = [60 30];
    dockRadius = 5;       % Distance from base center (m) counted as docked
    minTransitHeight = 5; % Safe minimum height (m) used by Back to Home

    % Live flight state variables updated every 0.05 s tick.
    state = struct('Position', homePosition, 'Heading', 0);
    altitude = struct('Height', 0, 'VerticalSpeed', 0);
    horizontalVelocity = [0 0];
    horizontalAcceleration = 0;
    verticalAcceleration = 0;
    arrowKeys = {'leftarrow', 'rightarrow', 'downarrow', 'uparrow'};
    heldKeys = false(size(arrowKeys)); % Tracks which arrow keys are currently held down
    updatePeriod = 0.05;               % Flight loop interval in seconds (20 Hz)

    % Multi-battery pack: three cells with different capacities (300 Wh total).
    batteryNames = {'Bat 1 (50 Wh)', 'Bat 2 (100 Wh)', 'Bat 3 (150 Wh)'};
    batteryCapacities = [50, 100, 150];
    batteryEnergies = batteryCapacities;
    chargeRatePerBattery = 2.5; % Wh/s applied simultaneously to each battery
    lastSyncedTotalPercent = 100;

    % Power, autopilot ("Back to Home"), and drawing cache flags.
    isPoweredOn = false;
    wasControlsEnabled = true;
    isReturningHome = false;
    rthPhase = 'idle'; % 'idle' | 'climb' | 'transit' | 'land'
    lastDrawnCharging = true;

    % Create the 2D drone + docking pad graphics and draw the initial landed frame.
    drawDrone = design.createDroneView(app.FlightAxes, homePosition);
    drawDrone(state, true);

    % Telemetry labels below FlightAxes (coordinates in meters & return ETA)
    locationLabel = uilabel(app.ControlTab);
    locationLabel.FontWeight = 'bold';
    locationLabel.FontColor = [0.09 0.16 0.25];
    locationLabel.Position = [16 176 460 22];

    returnTimeLabel = uilabel(app.ControlTab);
    returnTimeLabel.FontColor = [0.18 0.34 0.45];
    returnTimeLabel.Position = [16 150 460 22];

    % Multi-battery status and individual cell bars (one row per battery)
    batteryStatusLabel = uilabel(app.ControlTab);
    batteryStatusLabel.FontSize = 11;
    batteryStatusLabel.FontWeight = 'bold';
    batteryStatusLabel.FontColor = [0.24 0.32 0.42];
    batteryStatusLabel.Position = [505 262 245 20];

    rowY = [236, 212, 188];
    batPercentLabels = gobjects(1, numel(batteryCapacities));
    batFillPanels = gobjects(1, numel(batteryCapacities));
    for idx = 1:numel(batteryCapacities)
        nameLbl = uilabel(app.ControlTab);
        nameLbl.Text = batteryNames{idx};
        nameLbl.FontSize = 11;
        nameLbl.FontColor = [0.24 0.32 0.42];
        nameLbl.Position = [505 rowY(idx) 105 20];

        % Gray background track + colored fill panel whose width scales with %.
        trackPanel = uipanel(app.ControlTab);
        trackPanel.BorderType = 'none';
        trackPanel.BackgroundColor = [0.89 0.92 0.95];
        trackPanel.Position = [614 rowY(idx) + 5 80 10];

        fillPanel = uipanel(trackPanel);
        fillPanel.BorderType = 'none';
        fillPanel.BackgroundColor = [0.10 0.48 0.56];
        fillPanel.Position = [1 1 80 10];
        batFillPanels(idx) = fillPanel;

        pctLbl = uilabel(app.ControlTab);
        pctLbl.HorizontalAlignment = 'right';
        pctLbl.FontSize = 11;
        pctLbl.FontWeight = 'bold';
        pctLbl.FontColor = [0.09 0.16 0.25];
        pctLbl.Position = [698 rowY(idx) 52 20];
        batPercentLabels(idx) = pctLbl;
    end

    % Back to Home button and Power switch
    returnHomeButton = uibutton(app.ControlTab, 'push');
    returnHomeButton.Text = 'Back to Home';
    returnHomeButton.FontWeight = 'bold';
    returnHomeButton.FontColor = [1 1 1];
    returnHomeButton.BackgroundColor = [0.12 0.45 0.36];
    returnHomeButton.Position = [505 82 245 38];
    returnHomeButton.ButtonPushedFcn = @(~, ~) toggleReturnHome();

    powerLabel = uilabel(app.ControlTab);
    powerLabel.Text = 'Power';
    powerLabel.FontWeight = 'bold';
    powerLabel.FontColor = [0.09 0.16 0.25];
    powerLabel.Position = [505 34 65 22];

    powerSwitch = uiswitch(app.ControlTab, 'slider');
    powerSwitch.Items = {'Off', 'On'};
    powerSwitch.Value = 'Off';
    powerSwitch.Position = [625 35 45 20];
    powerSwitch.ValueChangedFcn = @(~, ~) syncPowerState();

    % Attach keyboard callbacks, initialize UI states, and create the flight timer.
    app.UIFigure.WindowKeyPressFcn = @handleKey;
    app.UIFigure.WindowKeyReleaseFcn = @releaseKey;
    syncPowerState();
    refreshTelemetry();
    refreshBatteryWidgets();

    flightTimer = timer('Name', 'Drone Flight', 'ExecutionMode', 'fixedSpacing', ...
        'Period', updatePeriod, 'TimerFcn', @(~, ~) advanceFlight());
    readFlightState = @getFlightState;

    function syncPowerState()
        % Called when the Power switch is flipped (or after auto-landing at base).
        isPoweredOn = strcmp(powerSwitch.Value, 'On');
        if ~isPoweredOn
            cancelReturnHome();
            heldKeys(:) = false;
            if app.TotalBatteryLevelGauge.Value > 0
                app.AltitudeSlider.Value = 50;
            end
        end
        syncControlEnable();
    end

    function toggleReturnHome()
        % Start or cancel the autonomous Back-to-Home sequence.
        if app.TotalBatteryLevelGauge.Value <= 0
            return
        end
        if isReturningHome
            cancelReturnHome();
            return
        end

        distToBase = norm(state.Position - homePosition);
        if distToBase <= dockRadius && altitude.Height <= 0.01
            % Already docked and on the ground: power off so charging begins.
            powerSwitch.Value = 'Off';
            syncPowerState();
            return
        end

        % Power on automatically if needed and switch button to "Cancel Return".
        if ~isPoweredOn
            powerSwitch.Value = 'On';
            isPoweredOn = true;
        end
        isReturningHome = true;
        returnHomeButton.Text = 'Cancel Return';
        returnHomeButton.BackgroundColor = [0.72 0.34 0.10];
        heldKeys(:) = false;
        if app.SpeedSlider.Value < 50
            app.SpeedSlider.Value = 50;
        end

        % Pick the starting autopilot phase based on current position and height.
        if distToBase <= 0.5
            rthPhase = 'land';
        elseif altitude.Height < minTransitHeight
            rthPhase = 'climb';
        else
            rthPhase = 'transit';
        end
        syncControlEnable();
    end

    function cancelReturnHome()
        % Exit autopilot mode and restore the "Back to Home" button styling.
        isReturningHome = false;
        rthPhase = 'idle';
        if isvalid(returnHomeButton)
            returnHomeButton.Text = 'Back to Home';
            returnHomeButton.BackgroundColor = [0.12 0.45 0.36];
        end
    end

    function canFly = syncControlEnable()
        % Enforce power and zero-battery safety rules on sliders and buttons.
        hasBattery = app.TotalBatteryLevelGauge.Value > 0;
        canFly = isPoweredOn && hasBattery;
        if ~hasBattery
            % Battery empty: reset controls to 0 and prevent takeoff/flight.
            cancelReturnHome();
            heldKeys(:) = false;
            if app.SpeedSlider.Value ~= 0
                app.SpeedSlider.Value = 0;
            end
            if app.AltitudeSlider.Value ~= 0
                app.AltitudeSlider.Value = 0;
            end
            if isvalid(returnHomeButton)
                returnHomeButton.Enable = 'off';
            end
        else
            if isvalid(returnHomeButton)
                returnHomeButton.Enable = 'on';
            end
        end
        if canFly ~= wasControlsEnabled
            if canFly
                enableState = 'on';
            else
                enableState = 'off';
            end
            app.SpeedSlider.Enable = enableState;
            app.AltitudeSlider.Enable = enableState;
            wasControlsEnabled = canFly;
        end
    end

    function handleKey(~, event)
        % Record pressed arrow keys while powered, fueled, and on the Control tab.
        % Pressing an arrow key during Back-to-Home cancels autopilot for manual takeover.
        if isPoweredOn && app.TotalBatteryLevelGauge.Value > 0 ...
                && app.TabGroup.SelectedTab == app.ControlTab
            isArrow = strcmp(arrowKeys, event.Key);
            if any(isArrow)
                if isReturningHome
                    cancelReturnHome();
                end
                heldKeys(isArrow) = true;
            end
        end
    end

    function releaseKey(~, event)
        % Clear the arrow-key flag as soon as the user releases the key.
        heldKeys(strcmp(arrowKeys, event.Key)) = false;
    end

    function advanceFlight()
        % Main 20 Hz flight simulation loop (runs every 0.05 s via flightTimer).
        if ~isvalid(app.UIFigure)
            return
        end

        % Sync manual +10% button recharges into the individual battery cells.
        gaugeLevel = app.TotalBatteryLevelGauge.Value;
        if gaugeLevel > lastSyncedTotalPercent + 1e-4
            addedEnergy = ((gaugeLevel - lastSyncedTotalPercent) / 100) * sum(batteryCapacities);
            batteryEnergies = distributeAddedEnergy(batteryEnergies, batteryCapacities, addedEnergy);
            lastSyncedTotalPercent = 100 * sum(batteryEnergies) / sum(batteryCapacities);
            refreshBatteryWidgets();
        end

        canFly = syncControlEnable();
        if isReturningHome && canFly
            % Autonomous Back-to-Home state machine: climb -> transit -> land.
            toHome = homePosition - state.Position;
            distToBase = norm(toHome);
            switch rthPhase
                case 'climb'
                    direction = [0 0];
                    speedPercent = 0;
                    climbControl = 100;
                    app.AltitudeSlider.Value = 100;
                    if altitude.Height >= minTransitHeight
                        rthPhase = 'transit';
                    end
                case 'transit'
                    climbControl = 50;
                    app.AltitudeSlider.Value = 50;
                    if distToBase <= 0.5
                        direction = [0 0];
                        speedPercent = 0;
                        rthPhase = 'land';
                    else
                        direction = toHome;
                        returnSpeedPercent = max(50, app.SpeedSlider.Value);
                        % Clamp final-step speed so the drone lands right on center without overshooting.
                        maxStepSpeed = 100 * (distToBase / updatePeriod) / 28;
                        speedPercent = min(returnSpeedPercent, maxStepSpeed);
                    end
                case 'land'
                    direction = [0 0];
                    speedPercent = 0;
                    climbControl = 0;
                    app.AltitudeSlider.Value = 0;
                    if altitude.Height <= 0.01
                        % Touchdown complete: turn Power Off so docking station starts charging.
                        cancelReturnHome();
                        app.SpeedSlider.Value = 0;
                        app.AltitudeSlider.Value = 50;
                        powerSwitch.Value = 'Off';
                        syncPowerState();
                    end
                otherwise
                    direction = [0 0];
                    speedPercent = 0;
                    climbControl = 50;
            end
        else
            % Manual flight: convert held arrow keys into [right, up] vector.
            if app.TabGroup.SelectedTab ~= app.ControlTab || ~canFly
                heldKeys(:) = false;
            end
            direction = [heldKeys(2) - heldKeys(1), heldKeys(4) - heldKeys(3)];
            speedPercent = app.SpeedSlider.Value * canFly;
            climbControl = app.AltitudeSlider.Value;
            if ~canFly
                % If powered off or out of battery in mid-air, descend smoothly to 0 m.
                if altitude.Height > 0
                    climbControl = 0;
                else
                    climbControl = 50;
                end
            end
        end

        % Advance horizontal physics and estimate velocity & acceleration for battery model.
        nextState = updateDroneMotion(state, direction, speedPercent, ...
            updatePeriod, altitude.Height);
        nextVelocity = (nextState.Position - state.Position) / updatePeriod;
        horizontalAcceleration = norm(nextVelocity - horizontalVelocity) / updatePeriod;
        horizontalVelocity = nextVelocity;

        % Advance vertical physics and update the Altitude gauge/readout if height changed.
        nextAltitude = updateDroneAltitude(altitude, climbControl, updatePeriod);
        verticalAcceleration = (nextAltitude.VerticalSpeed - altitude.VerticalSpeed) / updatePeriod;
        if nextAltitude.Height ~= altitude.Height
            app.AltitudeGauge.Value = nextAltitude.Height;
            app.AltitudeValueLabel.Text = sprintf('%.1f m', nextAltitude.Height);
        end
        altitude = nextAltitude;

        % Check docking + charging condition (within 5 m of base, landed, Power Off).
        isAtStation = norm(nextState.Position - homePosition) <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        isCharging = isAtStation && isLanded && ~isPoweredOn;

        % Redraw the map only when the drone moved/rotated or charging highlight changed.
        if ~isequal(nextState, state) || isCharging ~= lastDrawnCharging
            state = nextState;
            drawDrone(state, isCharging);
            lastDrawnCharging = isCharging;
        else
            state = nextState;
        end

        refreshTelemetry();
        refreshBatteryWidgets();
    end

    function refreshTelemetry()
        % Update coordinates (relative to base = 0,0,0 m) and return-to-base ETA text.
        if ~isvalid(app.UIFigure)
            return
        end
        posMeters = state.Position - homePosition;
        locationLabel.Text = sprintf('Location: X %.1f m | Y %.1f m | Z %.1f m', ...
            posMeters(1), posMeters(2), altitude.Height);

        [etaSeconds, distanceMeters] = calculateReturnTime( ...
            state.Position, homePosition, altitude.Height, app.SpeedSlider.Value);
        isAtStation = distanceMeters <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        if isAtStation && isLanded
            returnTimeLabel.Text = 'Return to base: At docking station (0.0 m)';
        else
            returnTimeLabel.Text = sprintf('Return to base: %.1f s (%.1f m away)', ...
                etaSeconds, distanceMeters);
        end
    end

    function refreshBatteryWidgets()
        % Update each battery bar's width/color/percentage and the overall status line.
        if ~isvalid(app.UIFigure)
            return
        end
        isAtStation = norm(state.Position - homePosition) <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        isCharging = isAtStation && isLanded && ~isPoweredOn;

        for idx = 1:numel(batteryCapacities)
            pct = 100 * batteryEnergies(idx) / batteryCapacities(idx);
            batPercentLabels(idx).Text = sprintf('%.1f%%', pct);
            fillWidth = round(80 * pct / 100);
            % Hide the fill uipanel when width < 1 px because MATLAB rejects 0-width panels.
            if fillWidth < 1
                batFillPanels(idx).Visible = 'off';
            else
                batFillPanels(idx).Position = [1 1 fillWidth 10];
                batFillPanels(idx).Visible = 'on';
            end
            if isCharging
                batFillPanels(idx).BackgroundColor = [0.12 0.62 0.34];
            elseif pct < 10
                batFillPanels(idx).BackgroundColor = [0.78 0.20 0.18];
            elseif pct < 25
                batFillPanels(idx).BackgroundColor = [0.85 0.55 0.12];
            else
                batFillPanels(idx).BackgroundColor = [0.10 0.48 0.56];
            end
        end

        if isCharging
            if all(batteryEnergies >= batteryCapacities - 1e-6)
                batteryStatusLabel.Text = 'Status: Docked — Fully charged';
            else
                batteryStatusLabel.Text = 'Status: Docked — Charging...';
            end
        elseif app.TotalBatteryLevelGauge.Value <= 0
            batteryStatusLabel.Text = 'Status: Battery empty';
        elseif ~isPoweredOn
            batteryStatusLabel.Text = 'Status: Powered off';
        elseif isReturningHome
            batteryStatusLabel.Text = 'Status: Returning to base...';
        elseif norm(horizontalVelocity) > 0.05 || abs(altitude.VerticalSpeed) > 0.05
            batteryStatusLabel.Text = 'Status: Flying';
        elseif altitude.Height > 0.01
            batteryStatusLabel.Text = 'Status: Hovering';
        else
            batteryStatusLabel.Text = 'Status: Idle (Power On)';
        end
    end

    function applyBatteryUpdate(newEnergies, newTotalPercent, ~)
        % Callback invoked by updateBatteryLevel.m after each 1 s battery calculation.
        batteryEnergies = newEnergies;
        lastSyncedTotalPercent = newTotalPercent;
        refreshBatteryWidgets();
    end

    function drone = getFlightState()
        % Snapshot of live flight & battery state passed to updateBatteryLevel every 1 s.
        isAtStation = norm(state.Position - homePosition) <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        isCharging = isAtStation && isLanded && ~isPoweredOn;
        [etaSeconds, distanceMeters] = calculateReturnTime( ...
            state.Position, homePosition, altitude.Height, app.SpeedSlider.Value);

        drone = struct( ...
            'IsPoweredOn', isPoweredOn, ...
            'IsAtStation', isAtStation, ...
            'IsCharging', isCharging, ...
            'HorizontalSpeed', norm(horizontalVelocity), ...
            'HorizontalAcceleration', horizontalAcceleration, ...
            'Altitude', altitude.Height, ...
            'VerticalSpeed', altitude.VerticalSpeed, ...
            'VerticalAcceleration', verticalAcceleration, ...
            'PositionMeters', state.Position - homePosition, ...
            'DistanceToBase', distanceMeters, ...
            'ReturnTimeSeconds', etaSeconds, ...
            'Batteries', struct( ...
                'Capacities', batteryCapacities, ...
                'Energies', batteryEnergies, ...
                'ChargeRatePerBattery', chargeRatePerBattery, ...
                'TotalPercent', lastSyncedTotalPercent), ...
            'ApplyBatteryUpdate', @applyBatteryUpdate);
    end
end

function energies = distributeAddedEnergy(energies, capacities, addedEnergy)
    % Distribute manual "+10%" recharge energy evenly across non-full batteries.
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
