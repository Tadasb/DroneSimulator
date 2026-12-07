function [flightTimer, readFlightState] = bindDroneControls(app)
    % Translate UI input into a movement request on each flight tick.
    state = struct('Position', [60 30], 'Heading', 0);
    altitude = struct('Height', 0, 'VerticalSpeed', 0);
    horizontalVelocity = [0 0];
    horizontalAcceleration = 0;
    verticalAcceleration = 0;
    arrowKeys = {'leftarrow', 'rightarrow', 'downarrow', 'uparrow'};
    heldKeys = false(size(arrowKeys));
    updatePeriod = 0.05;
    drawDrone = design.createDroneView(app.FlightAxes);
    drawDrone(state);

    isPoweredOn = false;
    powerLabel = uilabel(app.ControlTab);
    powerLabel.Text = 'Power';
    powerLabel.FontWeight = 'bold';
    powerLabel.FontColor = [0.09 0.16 0.25];
    powerLabel.Position = [495 30 60 22];

    powerSwitch = uiswitch(app.ControlTab, 'slider');
    powerSwitch.Items = {'Off', 'On'};
    powerSwitch.Value = 'Off';
    powerSwitch.Position = [605 31 45 20];
    powerSwitch.ValueChangedFcn = @(~, ~) syncPowerState();

    app.UIFigure.WindowKeyPressFcn = @handleKey;
    app.UIFigure.WindowKeyReleaseFcn = @releaseKey;
    syncPowerState();
    flightTimer = timer('Name', 'Drone Flight', 'ExecutionMode', 'fixedSpacing', ...
        'Period', updatePeriod, 'TimerFcn', @(~, ~) advanceFlight());
    readFlightState = @getFlightState;

    function syncPowerState()
        isPoweredOn = strcmp(powerSwitch.Value, 'On');
        if isPoweredOn
            enableState = 'on';
        else
            enableState = 'off';
            heldKeys(:) = false;
            app.AltitudeSlider.Value = 50;
        end
        app.SpeedSlider.Enable = enableState;
        app.AltitudeSlider.Enable = enableState;
    end

    function handleKey(~, event)
        if isPoweredOn && app.TabGroup.SelectedTab == app.ControlTab
            heldKeys(strcmp(arrowKeys, event.Key)) = true;
        end
    end

    function releaseKey(~, event)
        heldKeys(strcmp(arrowKeys, event.Key)) = false;
    end

    function advanceFlight()
        if app.TabGroup.SelectedTab ~= app.ControlTab || ~isPoweredOn
            heldKeys(:) = false;
        end
        direction = [heldKeys(2) - heldKeys(1), heldKeys(4) - heldKeys(3)];
        speedPercent = app.SpeedSlider.Value * isPoweredOn;
        nextState = updateDroneMotion(state, direction, speedPercent, ...
            updatePeriod, altitude.Height);
        nextVelocity = (nextState.Position - state.Position) / updatePeriod;
        horizontalAcceleration = norm(nextVelocity - horizontalVelocity) / updatePeriod;
        horizontalVelocity = nextVelocity;
        if ~isequal(nextState, state)
            state = nextState;
            drawDrone(state);
        end

        climbControl = app.AltitudeSlider.Value;
        if ~isPoweredOn
            if altitude.Height > 0
                climbControl = 0;
            else
                climbControl = 50;
            end
        end
        nextAltitude = updateDroneAltitude(altitude, climbControl, updatePeriod);
        verticalAcceleration = (nextAltitude.VerticalSpeed - altitude.VerticalSpeed) / updatePeriod;
        if nextAltitude.Height ~= altitude.Height
            app.AltitudeGauge.Value = nextAltitude.Height;
            app.AltitudeValueLabel.Text = sprintf('%.1f m', nextAltitude.Height);
        end
        altitude = nextAltitude;
    end

    function drone = getFlightState()
        drone = struct( ...
            'IsPoweredOn', isPoweredOn, ...
            'HorizontalSpeed', norm(horizontalVelocity), ...
            'HorizontalAcceleration', horizontalAcceleration, ...
            'Altitude', altitude.Height, ...
            'VerticalSpeed', altitude.VerticalSpeed, ...
            'VerticalAcceleration', verticalAcceleration);
    end
end
