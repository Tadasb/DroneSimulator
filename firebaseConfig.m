function config = firebaseConfig()
    % Firebase Realtime Database configuration for the MATLAB leaderboard.
    % Paste your Firebase Realtime Database URL below (without a trailing slash), e.g.:
    %   DatabaseUrl = 'https://matlab-drone-default-rtdb.europe-west1.firebasedatabase.app'
    % Leave empty ('') to use the local leaderboard.mat file only.
    config = struct( ...
        'DatabaseUrl', 'https://matlab-drone-default-rtdb.europe-west1.firebasedatabase.app',
        'TimeoutSeconds', 6);
end
