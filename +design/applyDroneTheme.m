function theme = applyDroneTheme(app)
    % Styles applied when the app starts. Component placement is in Design View.
    ink = [0.09 0.16 0.25];
    app.UIFigure.Color = [0.94 0.96 0.98];
    app.ControlTab.BackgroundColor = [1 1 1];
    app.AlarmLogsTab.BackgroundColor = [1 1 1];

    app.DRONESIMULATIONLabel.FontSize = 26;
    app.DRONESIMULATIONLabel.FontWeight = 'bold';
    app.DRONESIMULATIONLabel.FontColor = ink;
    app.BatteryPercentageLabel.FontSize = 48;
    app.BatteryPercentageLabel.FontWeight = 'bold';
    app.BatteryPercentageLabel.FontColor = ink;
    app.TotalBatteryLevelGaugeLabel.FontSize = 15;
    app.TotalBatteryLevelGaugeLabel.FontColor = [0.24 0.32 0.42];

    app.Button.FontWeight = 'bold';
    app.Button.FontColor = [1 1 1];
    app.Button.BackgroundColor = [0.08 0.30 0.46];
    app.ActiveAlarmsLabel.FontSize = 14;
    app.ActiveAlarmsLabel.FontWeight = 'bold';
    app.ClearedAlarmsLabel.FontSize = 14;
    app.ClearedAlarmsLabel.FontWeight = 'bold';
    app.AlarmindicationtextLabel.FontWeight = 'bold';

    theme.Normal = struct('Background', [0.87 0.92 0.95], ...
        'Text', [0.13 0.28 0.37]);
    theme.Alarm = struct('Background', [1 0.90 0.68], ...
        'Text', [0.32 0.19 0.04]);
end
