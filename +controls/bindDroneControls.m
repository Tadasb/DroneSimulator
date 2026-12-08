function [flightTimer, readFlightState] = bindDroneControls(app)
    % Wire keyboard input (W/S forward/reverse, A/D turn left/right, Up/Down climb,
    % Space bomb), responsive fullscreen layout (map on left, all HUD/controls/mini-map
    % on right), moving visible tanks, multi-battery display, Power switch, Restart Game,
    % ground-crash Game Over logic, and Back-to-Home autopilot.
    %
    % Returns:
    %   flightTimer      0.05 s timer started by startupFcn in app1.mlapp
    %   readFlightState  function handle (@getFlightState) called every 1 s by app1

    % Docking station center in world grid units (displayed as 0.0 m, 0.0 m).
    homePosition = [60 30];
    dockRadius = 5;       % Distance from base center (m) counted as docked
    minTransitHeight = 5; % Safe minimum height (m) used by Back to Home

    % Live flight state variables updated every 0.05 s tick.
    maxForwardSpeedMs = 200 / 3.6; % 200 km/h (~55.56 m/s)
    state = struct('Position', homePosition, 'Heading', 0, ...
        'ForwardSpeed', 0, 'Velocity', [0 0]);
    altitude = struct('Height', 0, 'VerticalSpeed', 0);
    climbControl = 50; % 0 = descend, 50 = hold, 100 = climb (hidden from UI)
    horizontalVelocity = [0 0];
    horizontalAcceleration = 0;
    verticalAcceleration = 0;
    updatePeriod = 0.05; % Flight loop interval in seconds (20 Hz)

    % Keyboard input tracking: A/D (turn), W/S (forward/reverse), Up/Down (climb), Space (bomb), bbb (atom).
    moveKeys = {'a', 'd', 's', 'w'};
    heldMoveKeys = false(1, 4);
    climbKeys = {'downarrow', 'uparrow'};
    heldClimbKeys = false(1, 2);
    spaceHeld = false;
    bHeld = false;
    bPressTimes = [];

    % Game state: 25 enemy tanks, 100 bombs, blast radius, and scoring.
    maxBombs = 100;
    bombsRemaining = maxBombs;
    hitRadius = 12;   % Blast radius (m) on ground impact
    bombGravity = 15; % Downward acceleration (m/s^2) of dropped bombs
    tanks = createTankMap(homePosition, 25);
    totalTanks = numel(tanks);
    destroyedCount = 0;
    securedScore = 0;
    missionStarted = false;
    missionElapsed = 0;
    bestTimeBonus = 0;
    bestTotalScore = 0;
    savedScoreMark = 0;
    bombsUsed = 0;
    batteryChargedWh = 0;
    bombs = struct('Position', {}, 'Height', {}, 'InitialHeight', {}, 'VerticalSpeed', {}, 'IsAtom', {});
    explosions = struct('Position', {}, 'Age', {}, 'Duration', {}, 'IsAtom', {});
    hasCrashed = false;
    missionWon = false;

    % Multi-battery pack: three cells with different capacities (6000 Wh total).
    batteryNames = {'Bat 1 (1000 Wh)', 'Bat 2 (2000 Wh)', 'Bat 3 (3000 Wh)'};
    batteryCapacities = [1000, 2000, 3000];
    batteryEnergies = batteryCapacities;
    chargeRatePerBattery = 50; % Wh/s applied simultaneously to each battery

    % Power, autopilot ("Back to Home"), layout width cache, and drawing flags.
    isPoweredOn = false;
    isReturningHome = false;
    rthPhase = 'idle'; % 'idle' | 'climb' | 'transit' | 'land'
    lastDrawnCharging = true;
    forceRedraw = true;
    barTrackW = 290;
    batTrackW = 104;

    % Create the 2D battlefield graphics (base, tanks, drone, reticle, bombs).
    drawDrone = design.createDroneView(app.FlightAxes, homePosition);

    % Tactical mini-map at the top of the right HUD column
    miniMapAxes = uiaxes(app.ControlTab);
    disableDefaultInteractivity(miniMapAxes);
    miniMapAxes.Toolbar.Visible = 'off';
    miniMapAxes.Color = [0.11 0.16 0.20];
    miniMapAxes.XColor = [0.45 0.55 0.62];
    miniMapAxes.YColor = [0.45 0.55 0.62];
    miniMapAxes.XTick = [];
    miniMapAxes.YTick = [];
    miniMapAxes.Box = 'on';
    miniMapAxes.DataAspectRatio = [1 1 1];

    hold(miniMapAxes, 'on');
    ringAngles = linspace(0, 2 * pi, 48);
    for ringRadius = [200, 400, 600]
        plot(miniMapAxes, homePosition(1) + ringRadius * cos(ringAngles), ...
            homePosition(2) + ringRadius * sin(ringAngles), ...
            'Color', [0.22 0.33 0.38], 'LineWidth', 0.8);
    end
    plot(miniMapAxes, homePosition(1), homePosition(2), 's', 'MarkerSize', 7, ...
        'MarkerFaceColor', [0.20 0.78 0.42], 'MarkerEdgeColor', [0.85 0.98 0.90], ...
        'LineWidth', 1);
    text(miniMapAxes, homePosition(1), homePosition(2) - 42, 'BASE', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', ...
        'FontSize', 8, 'FontWeight', 'bold', 'Color', [0.45 0.90 0.60]);
    miniViewBoxPlot = plot(miniMapAxes, NaN, NaN, '--', ...
        'Color', [0.55 0.72 0.78], 'LineWidth', 1);
    miniHeadingPlot = plot(miniMapAxes, NaN, NaN, ...
        'Color', [0.35 0.92 1.00], 'LineWidth', 1.8);
    miniDronePlot = plot(miniMapAxes, homePosition(1), homePosition(2), 'o', ...
        'MarkerSize', 7, 'MarkerFaceColor', [0.20 0.85 1.00], ...
        'MarkerEdgeColor', [1 1 1], 'LineWidth', 1.2);
    hold(miniMapAxes, 'off');

    % Game HUD labels (right column)
    scoreLabel = uilabel(app.ControlTab);
    scoreLabel.FontSize = 13;
    scoreLabel.FontWeight = 'bold';
    scoreLabel.FontColor = [0.09 0.16 0.25];

    bombsLabel = uilabel(app.ControlTab);
    bombsLabel.FontSize = 12;
    bombsLabel.FontWeight = 'bold';
    bombsLabel.FontColor = [0.24 0.32 0.42];

    missionLabel = uilabel(app.ControlTab);
    missionLabel.FontSize = 11;
    missionLabel.FontWeight = 'bold';
    missionLabel.FontColor = [0.12 0.45 0.36];

    % Telemetry labels (right column)
    locationLabel = uilabel(app.ControlTab);
    locationLabel.FontSize = 11;
    locationLabel.FontWeight = 'bold';
    locationLabel.FontColor = [0.09 0.16 0.25];

    returnTimeLabel = uilabel(app.ControlTab);
    returnTimeLabel.FontSize = 11;
    returnTimeLabel.FontColor = [0.18 0.34 0.45];

    % Speed (km/h) & Altitude (m) indicators (right column)
    speedTitleLabel = uilabel(app.ControlTab);
    speedTitleLabel.Text = 'Speed';
    speedTitleLabel.FontSize = 11;
    speedTitleLabel.FontWeight = 'bold';
    speedTitleLabel.FontColor = [0.24 0.32 0.42];

    speedValueLabel = uilabel(app.ControlTab);
    speedValueLabel.Text = '0.0 km/h';
    speedValueLabel.HorizontalAlignment = 'right';
    speedValueLabel.FontSize = 11;
    speedValueLabel.FontWeight = 'bold';
    speedValueLabel.FontColor = [0.09 0.16 0.25];

    speedTrackPanel = uipanel(app.ControlTab);
    speedTrackPanel.BorderType = 'none';
    speedTrackPanel.BackgroundColor = [0.89 0.92 0.95];

    speedFillPanel = uipanel(speedTrackPanel);
    speedFillPanel.BorderType = 'none';
    speedFillPanel.BackgroundColor = [0.12 0.48 0.72];
    speedFillPanel.Position = [1 1 1 8];
    speedFillPanel.Visible = 'off';

    altTitleLabel = uilabel(app.ControlTab);
    altTitleLabel.Text = 'Altitude';
    altTitleLabel.FontSize = 11;
    altTitleLabel.FontWeight = 'bold';
    altTitleLabel.FontColor = [0.24 0.32 0.42];

    altValueLabel = uilabel(app.ControlTab);
    altValueLabel.Text = '0.0 m';
    altValueLabel.HorizontalAlignment = 'right';
    altValueLabel.FontSize = 11;
    altValueLabel.FontWeight = 'bold';
    altValueLabel.FontColor = [0.09 0.16 0.25];

    altTrackPanel = uipanel(app.ControlTab);
    altTrackPanel.BorderType = 'none';
    altTrackPanel.BackgroundColor = [0.89 0.92 0.95];

    altFillPanel = uipanel(altTrackPanel);
    altFillPanel.BorderType = 'none';
    altFillPanel.BackgroundColor = [0.16 0.56 0.42];
    altFillPanel.Position = [1 1 1 8];
    altFillPanel.Visible = 'off';

    % Multi-battery status and individual cell bars (right column)
    batteryStatusLabel = uilabel(app.ControlTab);
    batteryStatusLabel.FontSize = 11;
    batteryStatusLabel.FontWeight = 'bold';
    batteryStatusLabel.FontColor = [0.24 0.32 0.42];

    batNameLabels = gobjects(1, numel(batteryCapacities));
    batTrackPanels = gobjects(1, numel(batteryCapacities));
    batPercentLabels = gobjects(1, numel(batteryCapacities));
    batFillPanels = gobjects(1, numel(batteryCapacities));
    for idx = 1:numel(batteryCapacities)
        nameLbl = uilabel(app.ControlTab);
        nameLbl.Text = batteryNames{idx};
        nameLbl.FontSize = 11;
        nameLbl.FontColor = [0.24 0.32 0.42];
        batNameLabels(idx) = nameLbl;

        trackPanel = uipanel(app.ControlTab);
        trackPanel.BorderType = 'none';
        trackPanel.BackgroundColor = [0.89 0.92 0.95];
        batTrackPanels(idx) = trackPanel;

        fillPanel = uipanel(trackPanel);
        fillPanel.BorderType = 'none';
        fillPanel.BackgroundColor = [0.10 0.48 0.56];
        fillPanel.Position = [1 1 batTrackW 8];
        batFillPanels(idx) = fillPanel;

        pctLbl = uilabel(app.ControlTab);
        pctLbl.HorizontalAlignment = 'right';
        pctLbl.FontSize = 11;
        pctLbl.FontWeight = 'bold';
        pctLbl.FontColor = [0.09 0.16 0.25];
        batPercentLabels(idx) = pctLbl;
    end

    % Back to Home button, Restart Game button, Power switch, and key hint
    returnHomeButton = uibutton(app.ControlTab, 'push');
    returnHomeButton.Text = 'Back to Home';
    returnHomeButton.FontWeight = 'bold';
    returnHomeButton.FontColor = [1 1 1];
    returnHomeButton.BackgroundColor = [0.12 0.45 0.36];
    returnHomeButton.ButtonPushedFcn = @(~, ~) toggleReturnHome();

    restartButton = uibutton(app.ControlTab, 'push');
    restartButton.Text = 'Restart Game';
    restartButton.FontWeight = 'bold';
    restartButton.FontColor = [1 1 1];
    restartButton.BackgroundColor = [0.25 0.34 0.44];
    restartButton.ButtonPushedFcn = @(~, ~) restartGame();

    powerLabel = uilabel(app.ControlTab);
    powerLabel.Text = 'Power';
    powerLabel.FontWeight = 'bold';
    powerLabel.FontColor = [0.09 0.16 0.25];

    powerSwitch = uiswitch(app.ControlTab, 'slider');
    powerSwitch.Items = {'Off', 'On'};
    powerSwitch.Value = 'Off';
    powerSwitch.ValueChangedFcn = @(~, ~) onPowerSwitchChanged();

    controlsHintLabel = uilabel(app.ControlTab);
    controlsHintLabel.FontSize = 10;
    controlsHintLabel.FontColor = [0.35 0.42 0.50];
    controlsHintLabel.Text = 'W/S: Fwd/Rev | A/D: Turn | Up/Down: Climb | Space: Bomb';

    % Leaderboard tab (persistent high scores sorted by Total Score & fastest time)
    leaderboardTab = uitab(app.TabGroup);
    leaderboardTab.Title = 'Leaderboard';
    leaderboardTab.BackgroundColor = [1 1 1];
    leaderboardTab.AutoResizeChildren = 'off';

    lbTitleLabel = uilabel(leaderboardTab);
    lbTitleLabel.Text = 'Mission Leaderboard';
    lbTitleLabel.FontSize = 16;
    lbTitleLabel.FontWeight = 'bold';
    lbTitleLabel.FontColor = [0.09 0.16 0.25];

    pilotNameLabel = uilabel(leaderboardTab);
    pilotNameLabel.Text = 'Pilot:';
    pilotNameLabel.FontWeight = 'bold';
    pilotNameLabel.FontColor = [0.24 0.32 0.42];

    pilotNameField = uieditfield(leaderboardTab, 'text');
    pilotNameField.Value = 'Pilot 1';

    saveRunButton = uibutton(leaderboardTab, 'push');
    saveRunButton.Text = 'Save Docked Run';
    saveRunButton.FontWeight = 'bold';
    saveRunButton.FontColor = [1 1 1];
    saveRunButton.BackgroundColor = [0.12 0.45 0.36];
    saveRunButton.Enable = 'off';
    saveRunButton.ButtonPushedFcn = @(~, ~) saveCurrentRun();

    refreshLbButton = uibutton(leaderboardTab, 'push');
    refreshLbButton.Text = 'Refresh';
    refreshLbButton.FontWeight = 'bold';
    refreshLbButton.FontColor = [1 1 1];
    refreshLbButton.BackgroundColor = [0.08 0.30 0.46];
    refreshLbButton.ButtonPushedFcn = @(~, ~) refreshLeaderboard();

    lbStatusLabel = uilabel(leaderboardTab);
    lbStatusLabel.FontSize = 11;
    lbStatusLabel.FontColor = [0.24 0.32 0.42];
    lbStatusLabel.Text = 'Complete a mission and land safely at BASE to record your score.';

    leaderboardTable = uitable(leaderboardTab);
    leaderboardTable.ColumnName = {'Rank'; 'Pilot'; 'Tanks'; 'Time Spent'; 'Bat Charged'; 'Bombs Used'; 'Time Bonus'; 'Total Score'; 'Date'};
    leaderboardTable.RowName = {};
    [~, initialLbRows] = leaderboardStore('load');
    leaderboardTable.Data = initialLbRows;

    % Position all UI elements responsively and support window resize / fullscreen.
    updateLayout();
    app.UIFigure.SizeChangedFcn = @(~, ~) updateLayout();

    % Attach keyboard callbacks, draw initial frame, and create the 20 Hz flight timer.
    app.UIFigure.WindowKeyPressFcn = @handleKey;
    app.UIFigure.WindowKeyReleaseFcn = @releaseKey;
    syncPowerState();
    drawDrone(state, true, altitude.Height, tanks, bombs, explosions);
    forceRedraw = false;
    [initW, initH] = currentViewHalfSize();
    refreshMiniMap(initW, initH);
    refreshIndicators();
    refreshTelemetry();
    refreshGameHUD();
    refreshBatteryWidgets();
    promptPilotName();

    flightTimer = timer('Name', 'Drone Flight', 'ExecutionMode', 'fixedSpacing', ...
        'Period', updatePeriod, 'TimerFcn', @(~, ~) advanceFlight());
    readFlightState = @getFlightState;

    function updateLayout()
        % Reposition all UI components so the map fills the entire left area
        % (nothing below it) and every indicator/control sits cleanly in the right column.
        if ~isvalid(app.UIFigure)
            return
        end
        figPos = app.UIFigure.InnerPosition;
        if numel(figPos) < 4 || figPos(3) < 100 || figPos(4) < 100
            figPos = app.UIFigure.Position;
        end
        figW = max(920, figPos(3));
        figH = max(600, figPos(4));

        % Top alarm banner
        app.AlarmindicationtextLabel.Position = [12, figH - 38, figW - 24, 28];

        % Main tab group
        tabW = figW - 24;
        tabH = max(546, figH - 54);
        app.TabGroup.Position = [12, 10, tabW, tabH];

        innerW = tabW - 8;
        innerH = max(512, tabH - 34);

        % AlarmLogsTab layout
        tableW = max(300, innerW - 32);
        tableH = max(120, floor((innerH - 92) / 2));
        app.ActiveAlarmsLabel.Position = [16, innerH - 30, tableW, 22];
        app.ActiveAlarmTable.Position = [16, innerH - 36 - tableH, tableW, tableH];
        app.ClearedAlarmsLabel.Position = [16, innerH - 66 - tableH, tableW, 22];
        app.ClearedAlarmTable.Position = [16, 16, tableW, tableH];

        % LeaderboardTab layout
        lbW = max(300, innerW - 32);
        lbTitleLabel.Position = [16, innerH - 36, 260, 26];
        pilotNameLabel.Position = [16, innerH - 70, 42, 22];
        pilotNameField.Position = [62, innerH - 70, 180, 24];
        saveRunButton.Position = [254, innerH - 71, 140, 26];
        refreshLbButton.Position = [404, innerH - 71, 95, 26];
        lbStatusLabel.Position = [16, innerH - 96, lbW, 20];
        leaderboardTable.Position = [16, 16, lbW, max(160, innerH - 120)];
        leaderboardTable.ColumnWidth = {50, max(110, floor(lbW * 0.18)), 78, 86, 90, 86, 92, 102, max(120, lbW - 720)};

        % ControlTab: map fills full height on left (nothing below); HUD column on right.
        hudW = 290;
        hudX = innerW - hudW - 10;
        mapW = max(400, hudX - 20);
        mapH = max(300, innerH - 20);
        app.FlightAxes.Position = [10, 10, mapW, mapH];

        barTrackW = hudW;
        batTrackW = 104;

        % Right column top: Mini-Map
        miniH = min(250, max(110, innerH - 375));
        y = innerH - 6 - miniH;
        miniMapAxes.Position = [hudX, y, hudW, miniH];

        % Game HUD
        y = y - 24;
        scoreLabel.Position = [hudX, y, hudW, 20];
        y = y - 19;
        bombsLabel.Position = [hudX, y, hudW, 18];
        y = y - 20;
        missionLabel.Position = [hudX, y, hudW, 18];

        % Telemetry (coordinates & return ETA)
        y = y - 20;
        locationLabel.Position = [hudX, y, hudW, 17];
        y = y - 18;
        returnTimeLabel.Position = [hudX, y, hudW, 17];

        % Speed indicator bar + numeric readout
        y = y - 22;
        speedTitleLabel.Position = [hudX, y, 120, 18];
        speedValueLabel.Position = [hudX + 120, y, hudW - 120, 18];
        y = y - 11;
        speedTrackPanel.Position = [hudX, y, barTrackW, 8];

        % Altitude indicator bar + numeric readout
        y = y - 21;
        altTitleLabel.Position = [hudX, y, 120, 18];
        altValueLabel.Position = [hudX + 120, y, hudW - 120, 18];
        y = y - 11;
        altTrackPanel.Position = [hudX, y, barTrackW, 8];

        % Total battery (number only) + status + 3 individual battery rows
        y = y - 34;
        app.TotalBatteryLevelGaugeLabel.Position = [hudX, y + 4, 150, 22];
        app.BatteryPercentageLabel.Position = [hudX + 150, y, hudW - 150, 30];
        y = y - 18;
        batteryStatusLabel.Position = [hudX, y, hudW, 18];

        for rowIdx = 1:numel(batteryCapacities)
            y = y - 20;
            batNameLabels(rowIdx).Position = [hudX, y, 122, 18];
            batTrackPanels(rowIdx).Position = [hudX + 124, y + 5, batTrackW, 8];
            batPercentLabels(rowIdx).Position = [hudX + 232, y, 58, 18];
        end

        % Bottom of right column: Back to Home / Restart Game, Power, Key Hint
        halfW = floor((hudW - 8) / 2);
        returnHomeButton.Position = [hudX, 48, halfW, 32];
        restartButton.Position = [hudX + halfW + 8, 48, hudW - halfW - 8, 32];

        powerLabel.Position = [hudX, 22, 50, 18];
        powerSwitch.Position = [hudX + 76, 23, 42, 18];
        controlsHintLabel.Position = [hudX, 3, hudW, 16];
    end

    function [viewHalfW, viewHalfH] = currentViewHalfSize()
        axPos = app.FlightAxes.Position;
        aspect = axPos(4) / max(1, axPos(3));
        viewHalfW = 55 + 0.75 * max(0, altitude.Height);
        viewHalfH = viewHalfW * aspect;
    end

    function onPowerSwitchChanged()
        syncPowerState();
        try
            focus(app.UIFigure);
        catch
        end
    end

    function syncPowerState()
        % Called when the Power switch is flipped (or after auto-landing at base).
        isPoweredOn = strcmp(powerSwitch.Value, 'On');
        if ~isPoweredOn
            cancelReturnHome();
            clearHeldKeys();
            climbControl = 50;
        end
        syncControlEnable();
    end

    function toggleReturnHome()
        % Start or cancel the autonomous Back-to-Home sequence.
        if hasCrashed || app.TotalBatteryLevelGauge.Value <= 0
            return
        end
        if isReturningHome
            cancelReturnHome();
            try
                focus(app.UIFigure);
            catch
            end
            return
        end

        distToBase = norm(state.Position - homePosition);
        if distToBase <= dockRadius && altitude.Height <= 0.01
            % Already docked and on the ground: power off so charging begins.
            powerSwitch.Value = 'Off';
            syncPowerState();
            try
                focus(app.UIFigure);
            catch
            end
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
        clearHeldKeys();

        % Pick the starting autopilot phase based on current position and height.
        if distToBase <= 0.5
            rthPhase = 'land';
        elseif altitude.Height < minTransitHeight
            rthPhase = 'climb';
        else
            rthPhase = 'transit';
        end
        syncControlEnable();
        try
            focus(app.UIFigure);
        catch
        end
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

    function restartGame()
        % Reset tanks, bombs, score, battery pack, position, and crash state.
        cancelReturnHome();
        clearHeldKeys();

        state = struct('Position', homePosition, 'Heading', 0, ...
            'ForwardSpeed', 0, 'Velocity', [0 0]);
        altitude = struct('Height', 0, 'VerticalSpeed', 0);
        climbControl = 50;
        horizontalVelocity = [0 0];
        horizontalAcceleration = 0;
        verticalAcceleration = 0;

        tanks = createTankMap(homePosition, 25);
        totalTanks = numel(tanks);
        destroyedCount = 0;
        securedScore = 0;
        missionStarted = false;
        missionElapsed = 0;
        bestTimeBonus = 0;
        bestTotalScore = 0;
        savedScoreMark = 0;
        bombsUsed = 0;
        batteryChargedWh = 0;
        bombsRemaining = maxBombs;
        bombs = struct('Position', {}, 'Height', {}, 'InitialHeight', {}, 'VerticalSpeed', {}, 'IsAtom', {});
        explosions = struct('Position', {}, 'Age', {}, 'Duration', {}, 'IsAtom', {});
        hasCrashed = false;
        missionWon = false;
        lbStatusLabel.Text = 'Complete a mission and land safely at BASE to record your score.';

        batteryEnergies = batteryCapacities;
        app.TotalBatteryLevelGauge.Value = 100;
        app.BatteryPercentageLabel.Text = '100%';

        setappdata(0, 'DroneSimulator_RequiredReturnPercent', 0);
        setappdata(0, 'DroneSimulator_HasCrashed', false);
        app.AlarmindicationtextLabel.Text = '  No active alarms';
        app.AlarmindicationtextLabel.BackgroundColor = [0.87 0.92 0.95];
        app.AlarmindicationtextLabel.FontColor = [0.13 0.28 0.37];

        powerSwitch.Value = 'Off';
        syncPowerState();

        forceRedraw = true;
        drawDrone(state, true, altitude.Height, tanks, bombs, explosions);
        lastDrawnCharging = true;
        forceRedraw = false;

        [vw, vh] = currentViewHalfSize();
        refreshMiniMap(vw, vh);
        refreshIndicators();
        refreshTelemetry();
        refreshGameHUD();
        refreshBatteryWidgets();
        try
            focus(app.UIFigure);
        catch
        end
    end

    function saveCurrentRun()
        % Save the safely docked mission score and time to the persistent leaderboard.
        isAtStationNow = norm(state.Position - homePosition) <= dockRadius;
        isLandedNow = altitude.Height <= 0.01;
        if hasCrashed || securedScore <= 0 || ~isAtStationNow || ~isLandedNow
            return
        end

        pilot = strtrim(char(pilotNameField.Value));
        if isempty(pilot)
            pilot = 'Pilot 1';
        elseif numel(pilot) > 40
            pilot = pilot(1:40);
        end

        [timeBonus, totalScore] = computeMissionScore(securedScore, totalTanks, missionElapsed);
        bestTimeBonus = timeBonus;
        bestTotalScore = totalScore;

        entry = struct( ...
            'Pilot', pilot, ...
            'TanksDestroyed', securedScore, ...
            'TotalTanks', totalTanks, ...
            'TimeSeconds', missionElapsed, ...
            'BatteryChargedPercent', round(100 * batteryChargedWh / sum(batteryCapacities), 1), ...
            'BombsUsed', bombsUsed, ...
            'TimeBonus', timeBonus, ...
            'TotalScore', totalScore, ...
            'RecordedAt', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')));

        [~, rows] = leaderboardStore('add', entry);
        leaderboardTable.Data = rows;
        savedScoreMark = securedScore;
        lbStatusLabel.Text = sprintf('Saved %s: %d / %d tanks in %s (%d pts)', ...
            pilot, securedScore, totalTanks, formatMissionTime(missionElapsed), totalScore);
        refreshGameHUD();
    end

    function refreshLeaderboard()
        % Fetch latest entries from Firebase (or local cache) and refresh table.
        [~, rows] = leaderboardStore('load');
        leaderboardTable.Data = rows;
        cfg = firebaseConfig();
        if ~isempty(strtrim(char(cfg.DatabaseUrl)))
            lbStatusLabel.Text = sprintf('Synced online leaderboard (%s).', ...
                char(datetime('now', 'Format', 'HH:mm:ss')));
        else
            lbStatusLabel.Text = sprintf('Refreshed local leaderboard (%s).', ...
                char(datetime('now', 'Format', 'HH:mm:ss')));
        end
    end

    function promptPilotName()
        % Prompt the player to enter their pilot callsign at startup.
        try
            answer = inputdlg({'Enter your pilot name:'}, ...
                'Drone Tank Hunter — Pilot Name', [1 40], {char(pilotNameField.Value)});
            if ~isempty(answer)
                entered = strtrim(char(answer{1}));
                if ~isempty(entered)
                    if numel(entered) > 40
                        entered = entered(1:40);
                    end
                    pilotNameField.Value = entered;
                end
            end
        catch
        end
        try
            focus(app.UIFigure);
        catch
        end
    end

    function clearHeldKeys()
        heldMoveKeys(:) = false;
        heldClimbKeys(:) = false;
        spaceHeld = false;
        bHeld = false;
        bPressTimes = [];
    end

    function canFly = syncControlEnable()
        % Enforce power, crash, and zero-battery safety rules on Back to Home button.
        hasBattery = app.TotalBatteryLevelGauge.Value > 0;
        canFly = isPoweredOn && hasBattery && ~hasCrashed;
        if ~hasBattery || hasCrashed
            cancelReturnHome();
            clearHeldKeys();
            climbControl = 0;
            if isvalid(returnHomeButton)
                returnHomeButton.Enable = 'off';
            end
        else
            if isvalid(returnHomeButton)
                returnHomeButton.Enable = 'on';
            end
        end
    end

    function handleKey(~, event)
        % Handle W/S (forward/reverse), A/D (turn), Up/Down (climb), and Space (bomb).
        if ~isPoweredOn || hasCrashed || app.TotalBatteryLevelGauge.Value <= 0 ...
                || app.TabGroup.SelectedTab ~= app.ControlTab
            return
        end

        key = lower(event.Key);

        isMove = strcmp(moveKeys, key);
        if any(isMove)
            if isReturningHome
                cancelReturnHome();
            end
            heldMoveKeys(isMove) = true;
            return
        end

        isClimb = strcmp(climbKeys, key);
        if any(isClimb)
            if isReturningHome
                cancelReturnHome();
            end
            heldClimbKeys(isClimb) = true;
            applyHeldClimb();
            return
        end

        if strcmp(key, 'space') && ~spaceHeld
            spaceHeld = true;
            if altitude.Height > 1 && bombsRemaining > 0
                bombsRemaining = bombsRemaining - 1;
                bombsUsed = bombsUsed + 1;
                bombs(end + 1) = struct( ...
                    'Position', state.Position, ...
                    'Height', altitude.Height, ...
                    'InitialHeight', altitude.Height, ...
                    'VerticalSpeed', 0, ...
                    'IsAtom', false);
                forceRedraw = true;
            end
            return
        end

        % Easter egg: triple-click 'b' within 1.2 s to drop an atom bomb.
        if strcmp(key, 'b') && ~bHeld
            bHeld = true;
            hasActiveAtom = ~isempty(bombs) && any([bombs.IsAtom]);
            if altitude.Height > 1 && ~hasActiveAtom
                tNow = posixtime(datetime('now'));
                bPressTimes = [bPressTimes(tNow - bPressTimes <= 1.2), tNow];
                if numel(bPressTimes) >= 3
                    bPressTimes = [];
                    bombsUsed = bombsUsed + 1;
                    bombs(end + 1) = struct( ...
                        'Position', state.Position, ...
                        'Height', altitude.Height, ...
                        'InitialHeight', altitude.Height, ...
                        'VerticalSpeed', 0, ...
                        'IsAtom', true);
                    forceRedraw = true;
                end
            end
        end
    end

    function releaseKey(~, event)
        % Release held keys and hold altitude whenever Up/Down are released.
        key = lower(event.Key);
        heldMoveKeys(strcmp(moveKeys, key)) = false;

        isClimb = strcmp(climbKeys, key);
        if any(isClimb)
            heldClimbKeys(isClimb) = false;
            if isPoweredOn && ~hasCrashed && app.TotalBatteryLevelGauge.Value > 0 && ~isReturningHome
                applyHeldClimb();
            end
        end

        if strcmp(key, 'space')
            spaceHeld = false;
        end
        if strcmp(key, 'b')
            bHeld = false;
        end
    end

    function applyHeldClimb()
        if heldClimbKeys(2) && ~heldClimbKeys(1)
            climbControl = 100;
        elseif heldClimbKeys(1) && ~heldClimbKeys(2)
            climbControl = 0;
        else
            climbControl = 50;
        end
    end

    function advanceFlight()
        % Main 20 Hz flight & game loop (runs every 0.05 s via flightTimer).
        if ~isvalid(app.UIFigure)
            return
        end

        wasAirborne = altitude.Height > 0.01;
        canFly = syncControlEnable();

        if isPoweredOn && ~hasCrashed && ~missionWon
            missionStarted = true;
        end
        if missionStarted && ~hasCrashed && ~missionWon
            missionElapsed = missionElapsed + updatePeriod;
        end

        if isReturningHome && canFly
            % Autonomous Back-to-Home state machine: climb -> transit -> land.
            toHome = homePosition - state.Position;
            distToBase = norm(toHome);
            switch rthPhase
                case 'climb'
                    throttle = 0;
                    turnInput = 0;
                    maxSpeedLimit = 0;
                    climbControl = 100;
                    if altitude.Height >= minTransitHeight
                        rthPhase = 'transit';
                    end
                case 'transit'
                    climbControl = 50;
                    if distToBase <= 0.5 && abs(state.ForwardSpeed) <= 3
                        throttle = 0;
                        turnInput = 0;
                        maxSpeedLimit = 0;
                        rthPhase = 'land';
                    else
                        desiredHeading = atan2d(-toHome(1), toHome(2));
                        angDiff = mod(desiredHeading - state.Heading + 180, 360) - 180;
                        turnInput = min(1, max(-1, angDiff / (120 * updatePeriod)));
                        if abs(angDiff) < 35
                            throttle = 1;
                            maxSpeedLimit = min(maxForwardSpeedMs, max(1.5, distToBase * 0.8));
                        else
                            throttle = 0;
                            maxSpeedLimit = maxForwardSpeedMs;
                        end
                    end
                case 'land'
                    throttle = 0;
                    turnInput = 0;
                    maxSpeedLimit = 0;
                    climbControl = 0;
                    if altitude.Height <= 0.01
                        cancelReturnHome();
                        climbControl = 50;
                        powerSwitch.Value = 'Off';
                        syncPowerState();
                    end
                otherwise
                    throttle = 0;
                    turnInput = 0;
                    maxSpeedLimit = 0;
                    climbControl = 50;
            end
        else
            % Manual flight: W/S forward/reverse, A/D turn left/right, Up/Down climb.
            if app.TabGroup.SelectedTab ~= app.ControlTab || ~canFly
                clearHeldKeys();
            end
            if canFly
                throttle = heldMoveKeys(4) - heldMoveKeys(3);  % W (+1) / S (-1)
                turnInput = heldMoveKeys(1) - heldMoveKeys(2); % A (+1 left) / D (-1 right)
                maxSpeedLimit = maxForwardSpeedMs;
                if ~any(heldClimbKeys)
                    climbControl = 50;
                end
            else
                throttle = 0;
                turnInput = 0;
                maxSpeedLimit = 0;
                if altitude.Height > 0
                    climbControl = 0;
                else
                    climbControl = 50;
                end
            end
        end

        % Advance horizontal physics with turning and forward/reverse throttle.
        nextState = updateDroneMotion(state, throttle, turnInput, ...
            updatePeriod, altitude.Height, maxSpeedLimit);
        horizontalAcceleration = norm(nextState.Velocity - horizontalVelocity) / updatePeriod;
        horizontalVelocity = nextState.Velocity;

        % Advance vertical physics.
        nextAltitude = updateDroneAltitude(altitude, climbControl, updatePeriod);
        verticalAcceleration = (nextAltitude.VerticalSpeed - altitude.VerticalSpeed) / updatePeriod;
        heightChanged = nextAltitude.Height ~= altitude.Height;
        altitude = nextAltitude;

        % Detect crash: hitting 0 m elevation while flying (outside base or too fast),
        % or running out of battery while airborne.
        isAtStation = norm(nextState.Position - homePosition) <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        hitGroundWhileFlying = wasAirborne && isLanded ...
            && (~isAtStation || abs(nextState.ForwardSpeed) > 3);
        batteryDepletedMidAir = app.TotalBatteryLevelGauge.Value <= 0 && ~isLanded;

        if ~hasCrashed && (hitGroundWhileFlying || batteryDepletedMidAir)
            hasCrashed = true;
            securedScore = 0;
            bestTimeBonus = 0;
            bestTotalScore = 0;
            cancelReturnHome();
            nextState.ForwardSpeed = 0;
            nextState.Velocity = [0 0];
            horizontalVelocity = [0 0];
            setappdata(0, 'DroneSimulator_HasCrashed', true);
            app.AlarmindicationtextLabel.Text = '  CRASH ERROR: Drone hit the ground — GAME OVER (Score: 0)';
            app.AlarmindicationtextLabel.BackgroundColor = [0.96 0.76 0.76];
            app.AlarmindicationtextLabel.FontColor = [0.55 0.06 0.06];
            syncControlEnable();
            forceRedraw = true;
        end

        % Advance falling bombs (normal and atom) and check tank impacts.
        hadActiveFX = ~isempty(bombs) || ~isempty(explosions);
        if ~isempty(bombs)
            keepBombs = false(1, numel(bombs));
            for bIdx = 1:numel(bombs)
                bombs(bIdx).VerticalSpeed = bombs(bIdx).VerticalSpeed + bombGravity * updatePeriod;
                bombs(bIdx).Height = bombs(bIdx).Height - bombs(bIdx).VerticalSpeed * updatePeriod;
                if bombs(bIdx).Height <= 0
                    impactPos = bombs(bIdx).Position;
                    if bombs(bIdx).IsAtom
                        for tIdx = 1:totalTanks
                            if tanks(tIdx).Alive
                                tanks(tIdx).Alive = false;
                                destroyedCount = destroyedCount + 1;
                            end
                        end
                        explosions(end + 1) = struct( ...
                            'Position', impactPos, 'Age', 0, 'Duration', 2.0, 'IsAtom', true);
                        if altitude.Height < 499.5 && ~hasCrashed
                            hasCrashed = true;
                            securedScore = 0;
                            bestTimeBonus = 0;
                            bestTotalScore = 0;
                            cancelReturnHome();
                            nextState.ForwardSpeed = 0;
                            nextState.Velocity = [0 0];
                            horizontalVelocity = [0 0];
                            setappdata(0, 'DroneSimulator_HasCrashed', true);
                            app.AlarmindicationtextLabel.Text = ...
                                '  CRASH ERROR: Destroyed by atom bomb blast (must be at 500 m) — GAME OVER (Score: 0)';
                            app.AlarmindicationtextLabel.BackgroundColor = [0.96 0.76 0.76];
                            app.AlarmindicationtextLabel.FontColor = [0.55 0.06 0.06];
                            syncControlEnable();
                        end
                    else
                        for tIdx = 1:totalTanks
                            if tanks(tIdx).Alive && norm(tanks(tIdx).Position - impactPos) <= hitRadius
                                tanks(tIdx).Alive = false;
                                destroyedCount = destroyedCount + 1;
                            end
                        end
                        explosions(end + 1) = struct( ...
                            'Position', impactPos, 'Age', 0, 'Duration', 0.6, 'IsAtom', false);
                    end
                    forceRedraw = true;
                else
                    keepBombs(bIdx) = true;
                end
            end
            bombs = bombs(keepBombs);
        end

        % Advance explosion ring animations.
        if ~isempty(explosions)
            keepExp = false(1, numel(explosions));
            for eIdx = 1:numel(explosions)
                explosions(eIdx).Age = explosions(eIdx).Age + updatePeriod;
                if explosions(eIdx).Age < explosions(eIdx).Duration
                    keepExp(eIdx) = true;
                end
            end
            explosions = explosions(keepExp);
            forceRedraw = true;
        end

        % Move any alive enemy tanks that are currently visible inside the camera view.
        [viewHalfW, viewHalfH] = currentViewHalfSize();
        tanksMoved = false;
        if ~hasCrashed
            for tIdx = 1:totalTanks
                if tanks(tIdx).Alive
                    rel = tanks(tIdx).Position - nextState.Position;
                    if abs(rel(1)) <= viewHalfW && abs(rel(2)) <= viewHalfH
                        tanks(tIdx).TurnTimer = tanks(tIdx).TurnTimer - updatePeriod;
                        if tanks(tIdx).TurnTimer <= 0
                            tanks(tIdx).TurnRate = (2 * rand() - 1) * 18;
                            tanks(tIdx).TurnTimer = 2 + 4 * rand();
                        end

                        fromHome = tanks(tIdx).Position - homePosition;
                        distHome = norm(fromHome);
                        if distHome < 55 || distHome > 600
                            if distHome < 55
                                targetDir = fromHome;
                            else
                                targetDir = -fromHome;
                            end
                            desiredTankHdg = atan2d(-targetDir(1), targetDir(2));
                            angDiff = mod(desiredTankHdg - tanks(tIdx).Heading + 180, 360) - 180;
                            maxTurn = 60 * updatePeriod;
                            tanks(tIdx).Heading = mod(tanks(tIdx).Heading + ...
                                min(maxTurn, max(-maxTurn, angDiff)), 360);
                        else
                            tanks(tIdx).Heading = mod(tanks(tIdx).Heading + ...
                                tanks(tIdx).TurnRate * updatePeriod, 360);
                        end

                        fwd = [-sind(tanks(tIdx).Heading), cosd(tanks(tIdx).Heading)];
                        tanks(tIdx).Position = tanks(tIdx).Position + ...
                            fwd * tanks(tIdx).Speed * updatePeriod;
                        tanksMoved = true;
                    end
                end
            end
        end

        % Check safe return scoring and charging condition.
        isCharging = isAtStation && isLanded && ~isPoweredOn && ~hasCrashed;

        if isAtStation && isLanded && ~hasCrashed
            if bombsRemaining < maxBombs
                bombsRemaining = maxBombs;
            end
            if destroyedCount > securedScore
                securedScore = destroyedCount;
                [bestTimeBonus, bestTotalScore] = computeMissionScore( ...
                    securedScore, totalTanks, missionElapsed);
            end
            if destroyedCount == totalTanks && ~missionWon
                missionWon = true;
                saveCurrentRun();
            end
        end

        % Redraw battlefield whenever drone, zoom, charging, FX, or visible tanks changed.
        if ~isequal(nextState, state) || heightChanged || isCharging ~= lastDrawnCharging ...
                || hadActiveFX || tanksMoved || forceRedraw
            state = nextState;
            drawDrone(state, isCharging, altitude.Height, tanks, bombs, explosions);
            lastDrawnCharging = isCharging;
            forceRedraw = false;
        else
            state = nextState;
        end

        refreshMiniMap(viewHalfW, viewHalfH);
        refreshIndicators();
        refreshTelemetry();
        refreshGameHUD();
        refreshBatteryWidgets();
    end

    function refreshMiniMap(viewHalfW, viewHalfH)
        % Keep the mini-map centered on the battlefield with BASE, drone, and camera box.
        if ~isvalid(app.UIFigure)
            return
        end
        rel = abs(state.Position - homePosition);
        mapHalf = max(650, max(rel) + 100);
        miniMapAxes.XLim = homePosition(1) + [-mapHalf, mapHalf];
        miniMapAxes.YLim = homePosition(2) + [-mapHalf, mapHalf];

        miniDronePlot.XData = state.Position(1);
        miniDronePlot.YData = state.Position(2);

        needleLen = 0.09 * mapHalf;
        tip = state.Position + needleLen * [-sind(state.Heading), cosd(state.Heading)];
        miniHeadingPlot.XData = [state.Position(1), tip(1)];
        miniHeadingPlot.YData = [state.Position(2), tip(2)];

        px = state.Position(1);
        py = state.Position(2);
        miniViewBoxPlot.XData = [px - viewHalfW, px + viewHalfW, px + viewHalfW, px - viewHalfW, px - viewHalfW];
        miniViewBoxPlot.YData = [py - viewHalfH, py - viewHalfH, py + viewHalfH, py + viewHalfH, py - viewHalfH];
    end

    function refreshIndicators()
        % Update right-column Speed (0..144 km/h) and Altitude (0..500 m) indicators.
        if ~isvalid(app.UIFigure)
            return
        end
        speedKmh = state.ForwardSpeed * 3.6;
        if speedKmh < -0.5
            speedValueLabel.Text = sprintf('%.1f km/h (REV)', speedKmh);
            speedFillPanel.BackgroundColor = [0.82 0.45 0.12];
        else
            speedValueLabel.Text = sprintf('%.1f km/h', abs(speedKmh));
            speedFillPanel.BackgroundColor = [0.12 0.48 0.72];
        end
        speedFillW = round(barTrackW * min(1, abs(speedKmh) / 200));
        if speedFillW < 1
            speedFillPanel.Visible = 'off';
        else
            speedFillPanel.Position = [1 1 speedFillW 8];
            speedFillPanel.Visible = 'on';
        end

        altValueLabel.Text = sprintf('%.1f m', altitude.Height);
        altFillW = round(barTrackW * min(1, max(0, altitude.Height / 500)));
        if altFillW < 1
            altFillPanel.Visible = 'off';
        else
            altFillPanel.Position = [1 1 altFillW 8];
            altFillPanel.Visible = 'on';
        end
    end

    function refreshTelemetry()
        % Update coordinates (relative to base = 0,0,0 m) and return-to-base ETA text.
        if ~isvalid(app.UIFigure)
            return
        end
        posMeters = state.Position - homePosition;
        locationLabel.Text = sprintf('Pos: X %.1f m | Y %.1f m | Z %.1f m', ...
            posMeters(1), posMeters(2), altitude.Height);

        [etaSeconds, distanceMeters, requiredReturnPercent] = calculateReturnTime( ...
            state.Position, homePosition, altitude.Height, 100, sum(batteryCapacities));
        setappdata(0, 'DroneSimulator_RequiredReturnPercent', requiredReturnPercent);
        isAtStation = distanceMeters <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        if isAtStation && isLanded
            returnTimeLabel.Text = 'Return: At docking station (0.0 m)';
        else
            returnTimeLabel.Text = sprintf('Return: %.1f s (%.0f m | %.1f%% bat)', ...
                etaSeconds, distanceMeters, requiredReturnPercent);
        end
    end

    function refreshGameHUD()
        % Update tank destruction tally, secured base-return score, bombs, and mission banner.
        if ~isvalid(app.UIFigure)
            return
        end
        if hasCrashed
            scoreLabel.Text = sprintf('Tanks: %d / %d  |  Score: 0', ...
                destroyedCount, totalTanks);
        else
            scoreLabel.Text = sprintf('Tanks: %d / %d  |  Score: %d', ...
                destroyedCount, totalTanks, bestTotalScore);
        end
        bombsLabel.Text = sprintf('Bombs: %d / %d  |  Time: %s', ...
            bombsRemaining, maxBombs, formatMissionTime(missionElapsed));

        if hasCrashed
            missionLabel.Text = 'GAME OVER: Crashed! Score: 0';
            missionLabel.FontColor = [0.78 0.16 0.16];
        elseif ~isempty(bombs) && any([bombs.IsAtom])
            missionLabel.Text = 'ATOM BOMB FALLING! CLIMB TO 500 m!';
            missionLabel.FontColor = [0.85 0.14 0.08];
        elseif missionWon
            missionLabel.Text = sprintf('VICTORY! %d pts in %s (Saved!)', ...
                bestTotalScore, formatMissionTime(missionElapsed));
            missionLabel.FontColor = [0.08 0.56 0.26];
        elseif ~isPoweredOn
            missionLabel.Text = 'Mission: Turn Power On to take off';
            missionLabel.FontColor = [0.24 0.32 0.42];
        elseif destroyedCount > securedScore
            missionLabel.Text = 'Return to BASE & land to bank score!';
            missionLabel.FontColor = [0.76 0.42 0.06];
        elseif bombsRemaining == 0
            missionLabel.Text = 'Out of bombs — Return to BASE!';
            missionLabel.FontColor = [0.76 0.42 0.06];
        else
            missionLabel.Text = 'Mission: Fly over tanks & press Space';
            missionLabel.FontColor = [0.12 0.45 0.36];
        end

        isDockedNow = norm(state.Position - homePosition) <= dockRadius && altitude.Height <= 0.01;
        if isDockedNow && ~hasCrashed && securedScore > savedScoreMark
            saveRunButton.Enable = 'on';
        else
            saveRunButton.Enable = 'off';
        end
    end

    function refreshBatteryWidgets()
        % Update each battery bar's width/color/percentage and the overall status line.
        if ~isvalid(app.UIFigure)
            return
        end
        isAtStation = norm(state.Position - homePosition) <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        isCharging = isAtStation && isLanded && ~isPoweredOn && ~hasCrashed;

        for idx = 1:numel(batteryCapacities)
            pct = 100 * batteryEnergies(idx) / batteryCapacities(idx);
            batPercentLabels(idx).Text = sprintf('%.1f%%', pct);
            fillWidth = round(batTrackW * pct / 100);
            % Hide the fill uipanel when width < 1 px because MATLAB rejects 0-width panels.
            if fillWidth < 1
                batFillPanels(idx).Visible = 'off';
            else
                batFillPanels(idx).Position = [1 1 fillWidth 8];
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

        if hasCrashed
            batteryStatusLabel.Text = 'Status: GAME OVER (Crashed)';
        elseif isCharging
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

    function applyBatteryUpdate(newEnergies, ~, ~)
        % Callback invoked by updateBatteryLevel.m after each 1 s battery calculation.
        deltaWh = sum(max(0, newEnergies - batteryEnergies));
        if missionStarted && ~hasCrashed && ~missionWon && deltaWh > 0
            batteryChargedWh = batteryChargedWh + deltaWh;
        end
        batteryEnergies = newEnergies;
        refreshBatteryWidgets();
    end

    function drone = getFlightState()
        % Snapshot of live flight & battery state passed to updateBatteryLevel every 1 s.
        isAtStation = norm(state.Position - homePosition) <= dockRadius;
        isLanded = altitude.Height <= 0.01;
        isCharging = isAtStation && isLanded && ~isPoweredOn && ~hasCrashed;
        [etaSeconds, distanceMeters, requiredReturnPercent] = calculateReturnTime( ...
            state.Position, homePosition, altitude.Height, 100, sum(batteryCapacities));
        setappdata(0, 'DroneSimulator_RequiredReturnPercent', requiredReturnPercent);

        drone = struct( ...
            'IsPoweredOn', isPoweredOn && ~hasCrashed, ...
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
            'RequiredReturnBatteryPercent', requiredReturnPercent, ...
            'Batteries', struct( ...
                'Capacities', batteryCapacities, ...
                'Energies', batteryEnergies, ...
                'ChargeRatePerBattery', chargeRatePerBattery), ...
            'ApplyBatteryUpdate', @applyBatteryUpdate);
    end
end

function [timeBonus, totalScore] = computeMissionScore(tanksSecured, totalTankCount, elapsedSec)
    % Combine tank destruction points with a speed-based time bonus.
    if tanksSecured <= 0
        timeBonus = 0;
        totalScore = 0;
        return
    end
    baseScore = tanksSecured * 1000;
    timeBonus = round((tanksSecured / max(1, totalTankCount)) * 10000 / (1 + max(0, elapsedSec) / 60));
    totalScore = baseScore + timeBonus;
end

function text = formatMissionTime(secondsVal)
    % Format elapsed mission seconds as MM:SS.d.
    mins = floor(max(0, secondsVal) / 60);
    secs = mod(max(0, secondsVal), 60);
    text = sprintf('%02d:%04.1f', mins, secs);
end
