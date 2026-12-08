function [entries, tableRows] = leaderboardStore(action, newEntry)
    % Load, append/sort, or clear mission leaderboard entries.
    % Uses Firebase Realtime Database when firebaseConfig().DatabaseUrl is set,
    % with automatic fallback to the local leaderboard.mat cache.
    %
    % Inputs:
    %   action    'load' | 'add' | 'clear'
    %   newEntry  struct with Pilot, TanksDestroyed, TotalTanks, TimeSeconds,
    %             TimeBonus, TotalScore, RecordedAt (and optional
    %             BatteryChargedPercent, BombsUsed) (required when action == 'add')
    % Returns:
    %   entries    sorted struct array of top 50 leaderboard records
    %   tableRows  Nx9 cell array formatted for uitable display
    if nargin < 1 || isempty(action)
        action = 'load';
    end

    filePath = fullfile(fileparts(mfilename('fullpath')), 'leaderboard.mat');
    [dbUrl, timeoutSec] = readFirebaseSettings();
    hasOnlineDb = ~isempty(dbUrl);
    endpoint = [dbUrl, '/leaderboard.json'];
    entries = emptyEntryStruct();

    switch lower(action)
        case 'load'
            if hasOnlineDb
                [entries, ok] = fetchFirebaseEntries(endpoint, timeoutSec);
                if ok
                    entries = sortAndTrim(entries);
                    saveLocalCache(filePath, entries);
                else
                    entries = sortAndTrim(loadEntries(filePath));
                end
            else
                entries = sortAndTrim(loadEntries(filePath));
            end

        case 'add'
            if nargin >= 2 && isstruct(newEntry)
                normalized = normalizeOne(newEntry);
                postedOnline = false;
                if hasOnlineDb
                    try
                        opts = weboptions('MediaType', 'application/json', 'Timeout', timeoutSec);
                        webwrite(endpoint, normalized, opts);
                        postedOnline = true;
                    catch
                        postedOnline = false;
                    end
                end

                if postedOnline
                    [entries, ok] = fetchFirebaseEntries(endpoint, timeoutSec);
                    if ok
                        entries = sortAndTrim(entries);
                        saveLocalCache(filePath, entries);
                    else
                        entries = loadEntries(filePath);
                        entries(end + 1) = normalized;
                        entries = sortAndTrim(entries);
                        saveLocalCache(filePath, entries);
                    end
                else
                    entries = loadEntries(filePath);
                    entries(end + 1) = normalized;
                    entries = sortAndTrim(entries);
                    saveLocalCache(filePath, entries);
                end
            else
                entries = sortAndTrim(loadEntries(filePath));
            end

        case 'clear'
            entries = emptyEntryStruct();
            if isfile(filePath)
                try
                    delete(filePath);
                catch
                end
            end
            if hasOnlineDb
                try
                    opts = weboptions('RequestMethod', 'delete', 'Timeout', timeoutSec);
                    webwrite(endpoint, [], opts);
                catch
                end
            end

        otherwise
            entries = sortAndTrim(loadEntries(filePath));
    end

    tableRows = formatRows(entries);
end

function [dbUrl, timeoutSec] = readFirebaseSettings()
    dbUrl = '';
    timeoutSec = 6;
    if exist('firebaseConfig', 'file') == 2
        try
            cfg = firebaseConfig();
            if isfield(cfg, 'DatabaseUrl')
                dbUrl = regexprep(strtrim(char(cfg.DatabaseUrl)), '/+$', '');
            end
            if isfield(cfg, 'TimeoutSeconds') && isnumeric(cfg.TimeoutSeconds)
                timeoutSec = max(1, double(cfg.TimeoutSeconds));
            end
        catch
            dbUrl = '';
        end
    end
end

function [entries, ok] = fetchFirebaseEntries(endpoint, timeoutSec)
    entries = emptyEntryStruct();
    ok = false;
    try
        raw = webread(endpoint, weboptions('Timeout', timeoutSec));
        ok = true;
        if isempty(raw)
            return
        end
        if isstruct(raw) && isscalar(raw) && ~isfield(raw, 'Pilot')
            keys = fieldnames(raw);
            for k = 1:numel(keys)
                item = raw.(keys{k});
                if isstruct(item) && isfield(item, 'Pilot')
                    entries(end + 1) = normalizeOne(item); %#ok<AGROW>
                end
            end
        elseif isstruct(raw)
            for k = 1:numel(raw)
                if isfield(raw(k), 'Pilot')
                    entries(end + 1) = normalizeOne(raw(k)); %#ok<AGROW>
                end
            end
        elseif iscell(raw)
            for k = 1:numel(raw)
                if isstruct(raw{k}) && isfield(raw{k}, 'Pilot')
                    entries(end + 1) = normalizeOne(raw{k}); %#ok<AGROW>
                end
            end
        end
    catch
        ok = false;
    end
end

function normalized = normalizeOne(raw)
    batCharged = 0;
    if isfield(raw, 'BatteryChargedPercent') && ~isempty(raw.BatteryChargedPercent)
        val = double(raw.BatteryChargedPercent);
        if isfinite(val) && val >= 0
            batCharged = val;
        end
    end

    bombsUsedVal = 0;
    if isfield(raw, 'BombsUsed') && ~isempty(raw.BombsUsed)
        val = double(raw.BombsUsed);
        if isfinite(val) && val >= 0
            bombsUsedVal = round(val);
        end
    end

    normalized = struct( ...
        'Pilot', char(raw.Pilot), ...
        'TanksDestroyed', double(raw.TanksDestroyed), ...
        'TotalTanks', double(raw.TotalTanks), ...
        'TimeSeconds', double(raw.TimeSeconds), ...
        'BatteryChargedPercent', batCharged, ...
        'BombsUsed', bombsUsedVal, ...
        'TimeBonus', double(raw.TimeBonus), ...
        'TotalScore', double(raw.TotalScore), ...
        'RecordedAt', char(raw.RecordedAt));
end

function entries = sortAndTrim(entries)
    if numel(entries) > 1
        totalScores = [entries.TotalScore];
        timeSecs = [entries.TimeSeconds];
        [~, order] = sortrows([-totalScores(:), timeSecs(:)]);
        entries = entries(order);
    end
    if numel(entries) > 50
        entries = entries(1:50);
    end
end

function saveLocalCache(filePath, entries)
    try
        save(filePath, 'entries');
    catch
    end
end

function entries = emptyEntryStruct()
    entries = struct( ...
        'Pilot', {}, ...
        'TanksDestroyed', {}, ...
        'TotalTanks', {}, ...
        'TimeSeconds', {}, ...
        'BatteryChargedPercent', {}, ...
        'BombsUsed', {}, ...
        'TimeBonus', {}, ...
        'TotalScore', {}, ...
        'RecordedAt', {});
end

function entries = loadEntries(filePath)
    entries = emptyEntryStruct();
    if ~isfile(filePath)
        return
    end
    try
        data = load(filePath, 'entries');
        if isfield(data, 'entries') && isstruct(data.entries)
            rawEntries = data.entries;
            for k = 1:numel(rawEntries)
                entries(end + 1) = normalizeOne(rawEntries(k)); %#ok<AGROW>
            end
        end
    catch
        entries = emptyEntryStruct();
    end
end

function rows = formatRows(entries)
    if isempty(entries)
        rows = cell(0, 9);
        return
    end

    numRows = numel(entries);
    rows = cell(numRows, 9);
    for idx = 1:numRows
        e = entries(idx);
        batCharged = 0;
        if isfield(e, 'BatteryChargedPercent') && ~isempty(e.BatteryChargedPercent)
            batCharged = double(e.BatteryChargedPercent);
        end
        bombsUsedVal = 0;
        if isfield(e, 'BombsUsed') && ~isempty(e.BombsUsed)
            bombsUsedVal = double(e.BombsUsed);
        end

        rows{idx, 1} = idx;
        rows{idx, 2} = e.Pilot;
        rows{idx, 3} = sprintf('%d / %d', e.TanksDestroyed, e.TotalTanks);
        rows{idx, 4} = formatTime(e.TimeSeconds);
        rows{idx, 5} = sprintf('%.1f%%', batCharged);
        rows{idx, 6} = bombsUsedVal;
        rows{idx, 7} = e.TimeBonus;
        rows{idx, 8} = e.TotalScore;
        rows{idx, 9} = e.RecordedAt;
    end
end

function text = formatTime(secondsVal)
    mins = floor(max(0, secondsVal) / 60);
    secs = mod(max(0, secondsVal), 60);
    text = sprintf('%02d:%04.1f', mins, secs);
end
