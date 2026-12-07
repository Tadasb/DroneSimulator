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

    app.UIFigure.WindowKeyPressFcn = @handleKey;
    app.UIFigure.WindowKeyReleaseFcn = @releaseKey;
    flightTimer = timer('Name', 'Drone Flight', 'ExecutionMode', 'fixedSpacing', ...
        'Period', updatePeriod, 'TimerFcn', @(~, ~) advanceFlight());
    readFlightState = @getFlightState;

    function handleKey(~, event)
        if app.TabGroup.SelectedTab == app.ControlTab
            heldKeys(strcmp(arrowKeys, event.Key)) = true;
        end
    end

    function releaseKey(~, event)
        heldKeys(strcmp(arrowKeys, event.Key)) = false;
    end

    function advanceFlight()
        if app.TabGroup.SelectedTab ~= app.ControlTab
            heldKeys(:) = false;
        end
        direction = [heldKeys(2) - heldKeys(1), heldKeys(4) - heldKeys(3)];
        nextState = updateDroneMotion(state, direction, app.SpeedSlider.Value, ...
            updatePeriod, altitude.Height);
        nextVelocity = (nextState.Position - state.Position) / updatePeriod;
        horizontalAcceleration = norm(nextVelocity - horizontalVelocity) / updatePeriod;
        horizontalVelocity = nextVelocity;
        if ~isequal(nextState, state)
            state = nextState;
            drawDrone(state);
        end

        nextAltitude = updateDroneAltitude(altitude, app.AltitudeSlider.Value, updatePeriod);
        verticalAcceleration = (nextAltitude.VerticalSpeed - altitude.VerticalSpeed) / updatePeriod;
        if nextAltitude.Height ~= altitude.Height
            app.AltitudeGauge.Value = nextAltitude.Height;
            app.AltitudeValueLabel.Text = sprintf('%.1f m', nextAltitude.Height);
        end
        altitude = nextAltitude;
    end

    function drone = getFlightState()
        drone = struct( ...
            'HorizontalSpeed', norm(horizontalVelocity), ...
            'HorizontalAcceleration', horizontalAcceleration, ...
            'Altitude', altitude.Height, ...
            'VerticalSpeed', altitude.VerticalSpeed, ...
            'VerticalAcceleration', verticalAcceleration);
    end
end
