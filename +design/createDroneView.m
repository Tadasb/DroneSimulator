function drawDrone = createDroneView(flightArea, homePosition)
    % Build the 2D graphics objects once and return a @draw function handle.
    % Updating existing plot handles (.XData/.YData) each frame is much faster
    % and smoother than clearing and re-plotting the axes every tick.
    if nargin < 2
        homePosition = [60 30];
    end

    % Lock mouse zoom/pan on the flight map so arrow keys and camera follow work cleanly.
    disableDefaultInteractivity(flightArea);
    flightArea.Toolbar.Visible = 'off';

    % Drone shape in local coordinates (centered at [0, 0], nose pointing up).
    % Each row is an [x, y] point; NaN separates the two diagonal arms.
    frame = [-7 -4; 7 4; NaN NaN; -7 4; 7 -4];
    body = [-1.6 -3; 1.6 -3; 1.6 3; 0 5; -1.6 3];
    rotors = [-7 -4; -7 4; 7 -4; 7 4];

    % Docking pad colors: muted mint when idle, bright green while charging.
    idlePadFace = [0.89 0.94 0.92];
    idlePadEdge = [0.16 0.48 0.36];
    chargingPadFace = [0.76 0.95 0.83];
    chargingPadEdge = [0.08 0.62 0.28];

    % Draw the docking station layers first so the drone always renders on top.
    hold(flightArea, 'on');
    padPatch = patch(flightArea, ...
        homePosition(1) + [-11 11 11 -11], ...
        homePosition(2) + [-11 -11 11 11], ...
        idlePadFace, 'EdgeColor', idlePadEdge, 'LineWidth', 1.5);
    theta = linspace(0, 2 * pi, 40);
    plot(flightArea, homePosition(1) + 7.5 * cos(theta), ...
        homePosition(2) + 7.5 * sin(theta), '--', ...
        'Color', idlePadEdge, 'LineWidth', 1.2);
    text(flightArea, homePosition(1), homePosition(2), 'H', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontWeight', 'bold', 'FontSize', 11, 'Color', idlePadEdge);
    text(flightArea, homePosition(1), homePosition(2) - 14, 'BASE', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontWeight', 'bold', 'FontSize', 8, 'Color', idlePadEdge);

    % Create empty drone layers (filled with real coordinates on the first draw call).
    droneFrame = plot(flightArea, NaN, NaN, 'LineWidth', 2, 'Color', [0.09 0.16 0.25]);
    droneRotors = plot(flightArea, NaN, NaN, 'o', 'MarkerSize', 11, ...
        'LineWidth', 1.5, 'MarkerEdgeColor', [0.12 0.42 0.57], ...
        'MarkerFaceColor', [0.86 0.94 0.97]);
    droneBody = patch(flightArea, NaN, NaN, [0.08 0.30 0.46], 'EdgeColor', 'none');
    hold(flightArea, 'off');
    drawDrone = @draw;

    function draw(state, isCharging)
        % Redraw the drone at its current position/heading and update pad highlight.
        if nargin < 2
            isCharging = false;
        end

        if isCharging
            padPatch.FaceColor = chargingPadFace;
            padPatch.EdgeColor = chargingPadEdge;
            padPatch.LineWidth = 2.2;
        else
            padPatch.FaceColor = idlePadFace;
            padPatch.EdgeColor = idlePadEdge;
            padPatch.LineWidth = 1.5;
        end

        % Follow the drone while the grid stays aligned to world coordinates.
        % Centering XLim/YLim on state.Position creates the scrolling-map camera effect.
        flightArea.XLim = state.Position(1) + [-60 60];
        flightArea.YLim = state.Position(2) + [-30 30];
        flightArea.XTick = gridTicks(flightArea.XLim, 20);
        flightArea.YTick = gridTicks(flightArea.YLim, 10);

        % Build a 2D rotation matrix for Heading (degrees) and move each part.
        c = cosd(state.Heading);
        s = sind(state.Heading);
        rotation = [c s; -s c];
        drawPart(droneFrame, frame, rotation, state.Position);
        drawPart(droneRotors, rotors, rotation, state.Position);
        drawPart(droneBody, body, rotation, state.Position);
    end
end

function drawPart(part, points, rotation, position)
    % Rotate local drone points around [0, 0] and shift to world position.
    points = points * rotation + position;
    part.XData = points(:, 1);
    part.YData = points(:, 2);
end

function ticks = gridTicks(limits, spacing)
    % Compute world-aligned grid line coordinates inside the visible camera window.
    firstLine = ceil(limits(1) / spacing) * spacing;
    ticks = firstLine:spacing:limits(2);
end
