function state = updateDroneMotion(state, direction, speedPercent, secondsPerStep, heightAboveGround)
    % Update horizontal [X, Y] position and heading angle for one simulation tick.
    % Inputs:
    %   state             struct with .Position ([x, y] in m) and .Heading (deg)
    %   direction         2-element vector [right, up] (negative = left/down)
    %   speedPercent      slider value from 0 to 100 (%)
    %   secondsPerStep    time elapsed since the last flight tick (s)
    %   heightAboveGround current drone altitude above ground (m)
    %
    % Direction uses [right, up]. Negative values point left or down.

    % STUDENT EXERCISE: Return the unchanged state when heightAboveGround
    % is zero. Test with Speed at 100 and an arrow key held, first at ground
    % level and again after climbing. Use the actual height in meters.
    % Stop immediately (no movement) if speed is 0, no direction key is held
    % (which also avoids dividing by zero below), or the drone is landed.
    if speedPercent == 0 || ~any(direction) || heightAboveGround == 0
        return
    end

    % Convert speed percentage into meters/second (1 grid unit = 1 meter).
    maxSpeed = 28; % Grid units per second at 100% speed.
    speed = maxSpeed * speedPercent / 100;

    % Normalize direction to length 1 so diagonal flight is not faster than straight flight.
    unitDirection = direction / norm(direction);

    % Move position forward by velocity * dt.
    state.Position = state.Position + unitDirection * speed * secondsPerStep;

    % Rotate the drone nose to face the travel direction.
    % A heading of zero points up. Negative angles turn clockwise.
    state.Heading = atan2d(-direction(1), direction(2));
end
