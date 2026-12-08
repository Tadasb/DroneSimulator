function theme = applyDroneTheme(app)
    % Styles and layout adjustments applied once when app1 starts (in startupFcn).
    % Note: In MATLAB UI figures, Position is [left, bottom, width, height] in pixels
    % measured from the bottom-left corner of the parent container.
    % Repositioning widgets here avoids having to modify the binary app1.mlapp file.
    % Reset shared return-energy threshold on app startup.
    setappdata(0, 'DroneSimulator_RequiredReturnPercent', 0);

    ink = [0.09 0.16 0.25];
    app.UIFigure.Color = [0.94 0.96 0.98];
    app.UIFigure.Position = [100 60 820 620];
    app.ControlTab.BackgroundColor = [1 1 1];
    app.AlarmLogsTab.BackgroundColor = [1 1 1];

    % Top header and alarm banner spanning the full window width.
    app.DRONESIMULATIONLabel.Position = [24 566 772 34];
    app.DRONESIMULATIONLabel.FontSize = 26;
    app.DRONESIMULATIONLabel.FontWeight = 'bold';
    app.DRONESIMULATIONLabel.FontColor = ink;

    app.AlarmindicationtextLabel.Position = [24 514 772 36];
    app.AlarmindicationtextLabel.FontWeight = 'bold';

    % Main tab container holding ControlTab and AlarmLogsTab.
    app.TabGroup.Position = [24 24 772 470];

    % ControlTab component placement: flight map + sliders on the left,
    % total battery gauge + recharge/return/power controls on the right.
    app.FlightAxes.Position = [16 212 380 212];
    app.AltitudeGauge.Position = [417 254 52 152];
    app.AltitudeValueLabel.Position = [407 221 72 24];
    app.SpeedLabel.Position = [21 106 90 22];
    app.SpeedSlider.Position = [112 117 355 3];
    app.AltitudeControlLabel.Position = [21 48 88 22];
    app.AltitudeSlider.Position = [112 59 355 3];

    app.TotalBatteryLevelGaugeLabel.Position = [505 404 245 22];
    app.TotalBatteryLevelGaugeLabel.FontSize = 15;
    app.TotalBatteryLevelGaugeLabel.FontColor = [0.24 0.32 0.42];
    app.BatteryPercentageLabel.Position = [505 344 245 58];
    app.BatteryPercentageLabel.FontSize = 44;
    app.BatteryPercentageLabel.FontWeight = 'bold';
    app.BatteryPercentageLabel.FontColor = ink;
    app.TotalBatteryLevelGauge.Position = [505 288 245 52];

    % Remove the starter "Recharge +10%" button; batteries now charge at the docking station.
    if isvalid(app.Button)
        delete(app.Button);
    end

    % AlarmLogsTab component placement (active alarms table above cleared history).
    app.ActiveAlarmsLabel.Position = [20 401 730 22];
    app.ActiveAlarmsLabel.FontSize = 14;
    app.ActiveAlarmsLabel.FontWeight = 'bold';
    app.ActiveAlarmTable.Position = [20 237 730 157];
    app.ClearedAlarmsLabel.Position = [20 205 730 22];
    app.ClearedAlarmsLabel.FontSize = 14;
    app.ClearedAlarmsLabel.FontWeight = 'bold';
    app.ClearedAlarmTable.Position = [20 20 730 178];

    % Color palettes returned to app1 for the top alarm banner (RGB 0..1).
    theme.Normal = struct('Background', [0.87 0.92 0.95], ...
        'Text', [0.13 0.28 0.37]);
    theme.Alarm = struct('Background', [1 0.90 0.68], ...
        'Text', [0.32 0.19 0.04]);
end
