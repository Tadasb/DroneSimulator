function tanks = createTankMap(homePosition, numTanks)
    % Generate non-overlapping enemy tanks around the home base in three range bands.
    % Inputs:
    %   homePosition  [x, y] coordinates of the docking station (m)
    %   numTanks      total number of enemy tanks to place (default 25)
    % Returns:
    %   tanks         struct array with .Position, .Heading, and .Alive
    if nargin < 1
        homePosition = [60 30];
    end
    if nargin < 2
        numTanks = 25;
    end

    minSpacing = 45; % Minimum distance (m) between any two tanks
    bands = [
        75,  160, min(6, numTanks);
        160, 340, min(10, max(0, numTanks - 6));
        340, 560, max(0, numTanks - 16)
    ];

    positions = zeros(numTanks, 2);
    headings = zeros(numTanks, 1);
    placed = 0;

    for b = 1:size(bands, 1)
        rMin = bands(b, 1);
        rMax = bands(b, 2);
        count = bands(b, 3);
        for k = 1:count
            placed = placed + 1;
            candidate = homePosition + [rMin, 0];
            for attempt = 1:80
                angle = 2 * pi * rand();
                radius = rMin + (rMax - rMin) * sqrt(rand());
                candidate = homePosition + radius * [cos(angle), sin(angle)];
                if placed == 1
                    break
                end
                dists = vecnorm(positions(1:placed - 1, :) - candidate, 2, 2);
                if all(dists >= minSpacing)
                    break
                end
            end
            positions(placed, :) = candidate;
            headings(placed) = 360 * rand();
        end
    end

    tanks = repmat(struct('Position', [0 0], 'Heading', 0, 'Alive', true, ...
        'Speed', 5, 'TurnRate', 0, 'TurnTimer', 3), 1, numTanks);
    for idx = 1:numTanks
        tanks(idx).Position = positions(idx, :);
        tanks(idx).Heading = headings(idx);
        tanks(idx).Alive = true;
        tanks(idx).Speed = 4 + 2.5 * rand();
        tanks(idx).TurnRate = (2 * rand() - 1) * 18;
        tanks(idx).TurnTimer = 2 + 4 * rand();
    end
end
