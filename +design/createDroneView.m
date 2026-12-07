function drawDrone = createDroneView(flightArea)
    % Build the graphics once and return a function that updates the view.
    disableDefaultInteractivity(flightArea);
    flightArea.Toolbar.Visible = 'off';

    % Each row is an x/y point on the drone, initially facing up.
    frame = [-7 -4; 7 4; NaN NaN; -7 4; 7 -4];
    body = [-1.6 -3; 1.6 -3; 1.6 3; 0 5; -1.6 3];
    rotors = [-7 -4; -7 4; 7 -4; 7 4];

    hold(flightArea, 'on');
    droneFrame = plot(flightArea, NaN, NaN, 'LineWidth', 2, 'Color', [0.09 0.16 0.25]);
    droneRotors = plot(flightArea, NaN, NaN, 'o', 'MarkerSize', 11, ...
        'LineWidth', 1.5, 'MarkerEdgeColor', [0.12 0.42 0.57], ...
        'MarkerFaceColor', [0.86 0.94 0.97]);
    droneBody = patch(flightArea, NaN, NaN, [0.08 0.30 0.46], 'EdgeColor', 'none');
    hold(flightArea, 'off');
    drawDrone = @draw;

    function draw(state)
        % Follow the drone while the grid stays aligned to world coordinates.
        flightArea.XLim = state.Position(1) + [-60 60];
        flightArea.YLim = state.Position(2) + [-30 30];
        flightArea.XTick = gridTicks(flightArea.XLim, 20);
        flightArea.YTick = gridTicks(flightArea.YLim, 10);

        c = cosd(state.Heading);
        s = sind(state.Heading);
        rotation = [c s; -s c];
        drawPart(droneFrame, frame, rotation, state.Position);
        drawPart(droneRotors, rotors, rotation, state.Position);
        drawPart(droneBody, body, rotation, state.Position);
    end
end

function drawPart(part, points, rotation, position)
    points = points * rotation + position;
    part.XData = points(:, 1);
    part.YData = points(:, 2);
end

function ticks = gridTicks(limits, spacing)
    firstLine = ceil(limits(1) / spacing) * spacing;
    ticks = firstLine:spacing:limits(2);
end
