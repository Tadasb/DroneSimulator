function theme = applyDroneTheme(app)
    % Styles and startup window configuration applied once when app1 starts.
    % Detailed responsive positioning is handled by updateLayout() in bindDroneControls.m
    % so the app supports fullscreen and arbitrary window resizing cleanly.

    % Reset shared alarm flags on app startup.
    setappdata(0, 'DroneSimulator_RequiredReturnPercent', 0);
    setappdata(0, 'DroneSimulator_HasCrashed', false);

    ink = [0.09 0.16 0.25];
    app.UIFigure.Color = [0.94 0.96 0.98];
    app.UIFigure.Resize = 'on';
    app.UIFigure.AutoResizeChildren = 'off';
    app.ControlTab.AutoResizeChildren = 'off';
    app.AlarmLogsTab.AutoResizeChildren = 'off';

    % Open at a generous, screen-safe size so the tactical map dominates the view.
    screen = get(0, 'ScreenSize');
    winW = min(1320, max(980, screen(3) - 80));
    winH = min(800, max(640, screen(4) - 100));
    winX = max(20, round((screen(3) - winW) / 2));
    winY = max(40, round((screen(4) - winH) / 2));
    app.UIFigure.Position = [winX winY winW winH];

    app.ControlTab.BackgroundColor = [1 1 1];
    app.AlarmLogsTab.BackgroundColor = [1 1 1];

    % Remove unused starter title, recharge button, speed slider, and climb/altitude widgets.
    unusedWidgets = { ...
        app.DRONESIMULATIONLabel, ...
        app.Button, ...
        app.SpeedSlider, ...
        app.SpeedLabel, ...
        app.AltitudeGauge, ...
        app.AltitudeValueLabel, ...
        app.AltitudeSlider, ...
        app.AltitudeControlLabel};
    for idx = 1:numel(unusedWidgets)
        if isvalid(unusedWidgets{idx})
            delete(unusedWidgets{idx});
        end
    end

    % Keep TotalBatteryLevelGauge alive (app1.mlapp writes .Value every 1 s)
    % but hide it so Total Battery is shown as a clean number only.
    app.TotalBatteryLevelGauge.Visible = 'off';
    app.TotalBatteryLevelGauge.Position = [1 1 10 10];

    % Style remaining built-in labels and controls.
    app.AlarmindicationtextLabel.FontWeight = 'bold';

    app.TotalBatteryLevelGaugeLabel.Text = 'Total battery';
    app.TotalBatteryLevelGaugeLabel.FontSize = 12;
    app.TotalBatteryLevelGaugeLabel.FontWeight = 'bold';
    app.TotalBatteryLevelGaugeLabel.FontColor = [0.24 0.32 0.42];

    app.BatteryPercentageLabel.FontSize = 26;
    app.BatteryPercentageLabel.FontWeight = 'bold';
    app.BatteryPercentageLabel.HorizontalAlignment = 'right';
    app.BatteryPercentageLabel.FontColor = ink;

    app.ActiveAlarmsLabel.FontSize = 14;
    app.ActiveAlarmsLabel.FontWeight = 'bold';
    app.ClearedAlarmsLabel.FontSize = 14;
    app.ClearedAlarmsLabel.FontWeight = 'bold';

    % Color palettes returned to app1 for the top alarm banner (RGB 0..1).
    theme.Normal = struct('Background', [0.87 0.92 0.95], ...
        'Text', [0.13 0.28 0.37]);
    theme.Alarm = struct('Background', [1 0.90 0.68], ...
        'Text', [0.32 0.19 0.04]);
end
