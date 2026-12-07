function state = updateDroneMotion(state, direction, speedPercent, secondsPerStep, heightAboveGround)
    % Direction uses [right, up]. Negative values point left or down.

    % STUDENT EXERCISE: Return the unchanged state when heightAboveGround
    % is zero. Test with Speed at 100 and an arrow key held, first at ground
    % level and again after climbing. Use the actual height in meters.
    if speedPercent == 0 || ~any(direction) || heightAboveGround == 0
        return
    end

    maxSpeed = 28; % Grid units per second at 100% speed.
    speed = maxSpeed * speedPercent / 100;
    unitDirection = direction / norm(direction);
    state.Position = state.Position + unitDirection * speed * secondsPerStep;

    % A heading of zero points up. Negative angles turn clockwise.
    state.Heading = atan2d(-direction(1), direction(2));
end
