function drawDrone = createDroneView(flightArea, homePosition)
    % Build the 2D battlefield graphics once and return a @draw function handle.
    % Updating existing plot/patch handles (.XData/.YData) each frame keeps
    % rendering fast and smooth across fullscreen resize and altitude zoom.
    if nargin < 2
        homePosition = [60 30];
    end

    % Lock mouse zoom/pan on the flight map so keyboard controls work cleanly.
    disableDefaultInteractivity(flightArea);
    flightArea.Toolbar.Visible = 'off';
    flightArea.Color = [0.91 0.94 0.89];

    % Drone shape in local coordinates (centered at [0, 0], nose pointing up).
    frame = [-7 -4; 7 4; NaN NaN; -7 4; 7 -4];
    body = [-1.6 -3; 1.6 -3; 1.6 3; 0 5; -1.6 3];
    rotors = [-7 -4; -7 4; 7 -4; 7 4];

    % Enemy tank geometry in real world meters (6 m wide x 10 m long hull + turret + 7.5 m barrel).
    % Longer 10 m axis runs along local +Y so tanks drive lengthwise along their heading.
    tankHullLocal = [-3 -5; 3 -5; 3 5; -3 5];
    tankTurretLocal = [-1.8 -1.8; 1.8 -1.8; 1.8 1.8; -1.8 1.8; -1.8 -1.8; ...
        NaN NaN; 0 1.8; 0 7.5; NaN NaN];

    % Docking pad colors: muted mint when idle, bright green while charging.
    idlePadFace = [0.89 0.94 0.92];
    idlePadEdge = [0.16 0.48 0.36];
    chargingPadFace = [0.76 0.95 0.83];
    chargingPadEdge = [0.08 0.62 0.28];

    circleAngles = linspace(0, 2 * pi, 36);
    unitCircleX = cos(circleAngles);
    unitCircleY = sin(circleAngles);

    % Draw terrain layers from bottom to top: docking base, tanks, reticle, bombs, drone.
    hold(flightArea, 'on');
    padPatch = patch(flightArea, ...
        homePosition(1) + [-11 11 11 -11], ...
        homePosition(2) + [-11 -11 11 11], ...
        idlePadFace, 'EdgeColor', idlePadEdge, 'LineWidth', 1.5);
    plot(flightArea, homePosition(1) + 7.5 * unitCircleX, ...
        homePosition(2) + 7.5 * unitCircleY, '--', ...
        'Color', idlePadEdge, 'LineWidth', 1.2);
    text(flightArea, homePosition(1), homePosition(2), 'H', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontWeight', 'bold', 'FontSize', 11, 'Color', idlePadEdge);
    text(flightArea, homePosition(1), homePosition(2) - 14, 'BASE', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontWeight', 'bold', 'FontSize', 8, 'Color', idlePadEdge);

    % Enemy tank layers (vectorized single handles for fast 20 Hz updates).
    destroyedPatch = patch(flightArea, NaN, NaN, [0.35 0.35 0.35], ...
        'EdgeColor', [0.65 0.20 0.15], 'LineWidth', 1.2);
    aliveHullPatch = patch(flightArea, NaN, NaN, [0.33 0.42 0.26], ...
        'EdgeColor', [0.16 0.22 0.12], 'LineWidth', 1.2);
    aliveTurretPlot = plot(flightArea, NaN, NaN, 'LineWidth', 2.2, ...
        'Color', [0.14 0.20 0.10]);

    % Bombing reticle, falling bombs (normal + atom), and impact blast rings.
    bombPlot = scatter(flightArea, NaN, NaN, 14, 'o', ...
        'MarkerFaceColor', [0.95 0.38 0.10], 'MarkerEdgeColor', [0.20 0.10 0.05], ...
        'LineWidth', 1.2);
    atomBombPlot = scatter(flightArea, NaN, NaN, 40, 'p', ...
        'MarkerFaceColor', [1.00 0.92 0.15], 'MarkerEdgeColor', [0.85 0.10 0.05], ...
        'LineWidth', 1.6);
    explosionPlot = plot(flightArea, NaN, NaN, 'Color', [0.95 0.45 0.08], ...
        'LineWidth', 2.5);
    atomExplosionPlot = plot(flightArea, NaN, NaN, 'Color', [1.00 0.72 0.08], ...
        'LineWidth', 3.5);

    % Drone layers rendered above ground targets, with the bombing reticle on top.
    droneFrame = plot(flightArea, NaN, NaN, 'LineWidth', 2, 'Color', [0.09 0.16 0.25]);
    droneRotors = plot(flightArea, NaN, NaN, 'o', 'MarkerSize', 11, ...
        'LineWidth', 1.5, 'MarkerEdgeColor', [0.12 0.42 0.57], ...
        'MarkerFaceColor', [0.86 0.94 0.97]);
    droneBody = patch(flightArea, NaN, NaN, [0.08 0.30 0.46], 'EdgeColor', 'none');
    reticlePlot = plot(flightArea, NaN, NaN, '--', ...
        'Color', [0.85 0.24 0.14], 'LineWidth', 1.5);
    hold(flightArea, 'off');

    hadTanks = false;
    drawDrone = @draw;

    function draw(state, isCharging, altitudeHeight, tanks, bombs, explosions)
        % Redraw battlefield camera, tanks (apparent size scales with altitude),
        % reticle, bombs, explosions, and drone.
        if nargin < 2
            isCharging = false;
        end
        if nargin < 3
            altitudeHeight = 0;
        end
        if nargin < 4
            tanks = [];
        end
        if nargin < 5
            bombs = [];
        end
        if nargin < 6
            explosions = [];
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

        % Expand the visible world window as drone altitude increases (0..500 m)
        % so tanks appear large at low altitude and shrink naturally when climbing.
        axPos = flightArea.Position;
        aspect = axPos(4) / max(1, axPos(3));
        viewHalfW = 55 + 0.75 * max(0, altitudeHeight);
        viewHalfH = viewHalfW * aspect;
        flightArea.XLim = state.Position(1) + [-viewHalfW viewHalfW];
        flightArea.YLim = state.Position(2) + [-viewHalfH viewHalfH];

        if viewHalfW <= 90
            tickStep = 20;
        elseif viewHalfW <= 200
            tickStep = 50;
        else
            tickStep = 100;
        end
        flightArea.XTick = gridTicks(flightArea.XLim, tickStep);
        flightArea.YTick = gridTicks(flightArea.YLim, tickStep);

        % Update tank polygons every frame so moving visible tanks animate smoothly.
        if ~isempty(tanks)
            tankMask = [tanks.Alive];
            updateTankGraphics(tanks, tankMask);
            hadTanks = true;
        elseif hadTanks
            destroyedPatch.XData = NaN;
            destroyedPatch.YData = NaN;
            aliveHullPatch.XData = NaN;
            aliveHullPatch.YData = NaN;
            aliveTurretPlot.XData = NaN;
            aliveTurretPlot.YData = NaN;
            hadTanks = false;
        end

        % Draw 12 m blast-radius bombing reticle under the drone while airborne.
        if altitudeHeight > 1
            reticlePlot.XData = state.Position(1) + 12 * unitCircleX;
            reticlePlot.YData = state.Position(2) + 12 * unitCircleY;
        else
            reticlePlot.XData = NaN;
            reticlePlot.YData = NaN;
        end

        % Update falling normal and atom bomb markers (shrinking as they fall).
        if isempty(bombs)
            set(bombPlot, 'XData', NaN, 'YData', NaN, 'SizeData', 14);
            set(atomBombPlot, 'XData', NaN, 'YData', NaN, 'SizeData', 40);
        else
            bx = [];
            by = [];
            bs = [];
            ax = [];
            ay = [];
            as = [];
            for k = 1:numel(bombs)
                if isfield(bombs, 'InitialHeight') && bombs(k).InitialHeight > 0
                    dropH = bombs(k).InitialHeight;
                else
                    dropH = max(1, altitudeHeight);
                end
                heightRatio = min(1, max(0, bombs(k).Height / max(1, dropH)));
                isAtom = isfield(bombs, 'IsAtom') && bombs(k).IsAtom;
                if isAtom
                    ax(end + 1) = bombs(k).Position(1); %#ok<AGROW>
                    ay(end + 1) = bombs(k).Position(2); %#ok<AGROW>
                    as(end + 1) = 40 + 300 * heightRatio; %#ok<AGROW>
                else
                    bx(end + 1) = bombs(k).Position(1); %#ok<AGROW>
                    by(end + 1) = bombs(k).Position(2); %#ok<AGROW>
                    bs(end + 1) = 14 + 96 * heightRatio; %#ok<AGROW>
                end
            end
            if isempty(bx)
                set(bombPlot, 'XData', NaN, 'YData', NaN, 'SizeData', 14);
            else
                set(bombPlot, 'XData', bx, 'YData', by, 'SizeData', bs);
            end
            if isempty(ax)
                set(atomBombPlot, 'XData', NaN, 'YData', NaN, 'SizeData', 40);
            else
                set(atomBombPlot, 'XData', ax, 'YData', ay, 'SizeData', as);
            end
        end

        % Update expanding normal and nuclear blast rings.
        if isempty(explosions)
            explosionPlot.XData = NaN;
            explosionPlot.YData = NaN;
            atomExplosionPlot.XData = NaN;
            atomExplosionPlot.YData = NaN;
        else
            ptsPerRing = numel(unitCircleX) + 1;
            ex = [];
            ey = [];
            aex = [];
            aey = [];
            for k = 1:numel(explosions)
                progress = min(1, explosions(k).Age / max(eps, explosions(k).Duration));
                isAtom = isfield(explosions, 'IsAtom') && explosions(k).IsAtom;
                if isAtom
                    rOuter = 20 + 650 * progress;
                    rInner = 10 + 300 * progress;
                    aex = [aex, explosions(k).Position(1) + rOuter * unitCircleX, NaN, ...
                        explosions(k).Position(1) + rInner * unitCircleX, NaN]; %#ok<AGROW>
                    aey = [aey, explosions(k).Position(2) + rOuter * unitCircleY, NaN, ...
                        explosions(k).Position(2) + rInner * unitCircleY, NaN]; %#ok<AGROW>
                else
                    radius = 4 + 14 * progress;
                    ex = [ex, explosions(k).Position(1) + radius * unitCircleX, NaN]; %#ok<AGROW>
                    ey = [ey, explosions(k).Position(2) + radius * unitCircleY, NaN]; %#ok<AGROW>
                end
            end
            if isempty(ex)
                explosionPlot.XData = NaN;
                explosionPlot.YData = NaN;
            else
                explosionPlot.XData = ex;
                explosionPlot.YData = ey;
            end
            if isempty(aex)
                atomExplosionPlot.XData = NaN;
                atomExplosionPlot.YData = NaN;
            else
                atomExplosionPlot.XData = aex;
                atomExplosionPlot.YData = aey;
            end
        end

        % Scale drone symbol moderately with zoom while keeping the 12 m reticle visible.
        droneScale = max(0.85, viewHalfW / 95);
        c = cosd(state.Heading);
        s = sind(state.Heading);
        rotation = [c s; -s c];
        drawPart(droneFrame, frame * droneScale, rotation, state.Position);
        drawPart(droneRotors, rotors * droneScale, rotation, state.Position);
        drawPart(droneBody, body * droneScale, rotation, state.Position);
    end

    function updateTankGraphics(tanks, tankMask)
        aliveIdx = find(tankMask);
        deadIdx = find(~tankMask);

        if isempty(deadIdx)
            destroyedPatch.XData = NaN;
            destroyedPatch.YData = NaN;
        else
            deadX = zeros(4, numel(deadIdx));
            deadY = zeros(4, numel(deadIdx));
            for i = 1:numel(deadIdx)
                t = tanks(deadIdx(i));
                ct = cosd(t.Heading);
                st = sind(t.Heading);
                pts = tankHullLocal * [ct st; -st ct] + t.Position;
                deadX(:, i) = pts(:, 1);
                deadY(:, i) = pts(:, 2);
            end
            destroyedPatch.XData = deadX;
            destroyedPatch.YData = deadY;
        end

        if isempty(aliveIdx)
            aliveHullPatch.XData = NaN;
            aliveHullPatch.YData = NaN;
            aliveTurretPlot.XData = NaN;
            aliveTurretPlot.YData = NaN;
        else
            numAlive = numel(aliveIdx);
            aliveX = zeros(4, numAlive);
            aliveY = zeros(4, numAlive);
            ptsPerTurret = size(tankTurretLocal, 1);
            turretX = NaN(1, numAlive * ptsPerTurret);
            turretY = NaN(1, numAlive * ptsPerTurret);
            for i = 1:numAlive
                t = tanks(aliveIdx(i));
                ct = cosd(t.Heading);
                st = sind(t.Heading);
                rot = [ct st; -st ct];
                hullPts = tankHullLocal * rot + t.Position;
                aliveX(:, i) = hullPts(:, 1);
                aliveY(:, i) = hullPts(:, 2);

                turretPts = tankTurretLocal * rot + t.Position;
                sIdx = (i - 1) * ptsPerTurret + 1;
                eIdx = sIdx + ptsPerTurret - 1;
                turretX(sIdx:eIdx) = turretPts(:, 1);
                turretY(sIdx:eIdx) = turretPts(:, 2);
            end
            aliveHullPatch.XData = aliveX;
            aliveHullPatch.YData = aliveY;
            aliveTurretPlot.XData = turretX;
            aliveTurretPlot.YData = turretY;
        end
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
