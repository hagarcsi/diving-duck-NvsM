%% loadAllDucks_underwater.m
% Loads into one place everything needed for the underwater-swimming analysis:
%   1. The Excel results table (sheet "for graph less data") – one row per clip,
%      including alphaw / Betaw / Ampw.
%   2. The saved outputs (.mat) of the three Hemiduck codes.
% The .mat files have no clip-name field, so each saved entry is linked to its
% Excel row by ORDER, within its own species (entry j = j-th row of that
% species). As a safety net the swimming speeds are compared: if they don't
% agree, the code warns and links by speed instead.
% Then every clip gets its speed bin.
%
% Output: struct array D (one element per clip) in the workspace and in
% allDucks_underwater.mat. speedBinMeans_underwater.m and
% strokeMeans_underwater.m start from that file.
%
%   D(k).species   'Netta' / 'mandarine' / 'pochard'
%   D(k).file      clip name as written in Excel
%   D(k).indiv     individual (for pochard: sex)
%   D(k).hasID     false for groups without individual identity (pochard)
%   D(k).Vswim     swimming speed (m/s)
%   D(k).bin       1/2/3 = slow/medium/fast
%   D(k).binName
%   D(k).alphaw, Betaw, Ampw
%   D(k).xls       all the Excel columns of this row
%   D(k).hemi      the matching entry from the saved Hemiduck output (V, V7, ...)
%   D(k).hemiSrc   which .mat file it came from
%   D(k).hemiIndex its position inside that saved struct

clear; clc;

%% ======================= settings =======================
dataDir  = 'C:\Users\hagar\OneDrive\Desktop\for Phd!\question2\diving';
xlsFile  = fullfile(dataDir, 'סטטיסטיקה למנדרינים נטות וצוללים.xlsx');
xlsSheet = 'for graph less data';

% speed bins for UNDERWATER swimming (m/s) – fixed
% open at both ends, so every clip falls into a bin:
%   slow < 0.95 | medium 0.95-1.15 | fast >= 1.15
edges    = [0 0.95 1.15 Inf];
binNames = ["slow", "medium", "fast"];

noIDGroups = "pochard";      % groups where "different duck" is sex, not an individual

% Saved Hemiduck outputs – one row per .mat file
%   matFile : file name inside dataDir
%   varName : name of the results struct inside the file
%   species : species name exactly as in the Excel "duck" column
matList = {
%   matFile                         varName    species
    'HemiduckUnN_results.mat',      'ResUnN',  'Netta'
    'HemiduckMandarin_results.mat', 'Res1',    'mandarine'
    'HemiduckPochard_results.mat',  'Res',     'pochard'
};
speedTol = 1e-3;             % max allowed |Vswim(Excel) - Vswim(.mat)| for a match (m/s)
FR       = 250;              % filming rate (fps), to turn "power phase (sec)" into frames
% field in each saved struct with the xyz of the points (one row per frame)
coordOf  = containers.Map( ...
    {'HemiduckUnN_results.mat', 'HemiduckMandarin_results.mat', 'HemiduckPochard_results.mat'}, ...
    {'dat',                     'A',                            'A'});

outFile = fullfile(dataDir, 'allDucks_underwater.mat');

%% ======================= 1. read Excel =======================
C = readcell(xlsFile, 'Sheet', xlsSheet);

% header row = the row containing "Exel file name"
isHdr = cellfun(@(x) isText(x) && strtrim(string(x)) == "Exel file name", C);
[hr, hc] = find(isHdr, 1);
if isempty(hr)
    error('Header "Exel file name" not found in sheet "%s".', xlsSheet);
end

% the table = contiguous block of headers around that column
c1 = hc;  while c1 > 1         && ~isBlank(C{hr, c1-1}), c1 = c1 - 1; end
c2 = hc;  while c2 < size(C,2) && ~isBlank(C{hr, c2+1}), c2 = c2 + 1; end
cols    = c1:c2;
headers = strtrim(string(C(hr, cols)));
vNames  = matlab.lang.makeUniqueStrings(matlab.lang.makeValidName(headers));

col = @(h) cols(find(headers == h, 1));
cSp = col("duck");  cFile = col("Exel file name");  cInd = col("different duck");
cV  = col("Vswim (m/sec)");

% data rows: from below the header until the species cell is empty
r2 = hr;
while r2 < size(C,1) && ~isBlank(C{r2+1, cSp}), r2 = r2 + 1; end
rows = hr+1 : r2;
fprintf('Excel: %d clips read (rows %d-%d, columns %s-%s)\n', numel(rows), ...
        rows(1), rows(end), colLetter(c1), colLetter(c2));

angNames = ["alphaw","Betaw","Ampw"];

D = struct([]);
for k = 1:numel(rows)
    r = rows(k);
    D(k).species = strtrim(string(C{r, cSp}));
    D(k).file    = strtrim(string(C{r, cFile}));
    D(k).indiv   = strtrim(string(C{r, cInd}));
    D(k).hasID   = ~any(strcmpi(D(k).species, noIDGroups));
    D(k).Vswim   = toNum(C{r, cV});
    for a = angNames
        D(k).(a) = toNum(C{r, col(a)});
    end
    for c = 1:numel(cols)
        v = C{r, cols(c)};
        if isBlank(v), v = NaN; end
        D(k).xls.(vNames(c)) = v;
    end
    D(k).hemi      = [];
    D(k).hemiSrc   = "";
    D(k).hemiIndex = NaN;
end

%% ======================= 2. speed bins =======================
b = discretize([D.Vswim], edges);
for k = 1:numel(D)
    D(k).bin     = b(k);
    D(k).binName = binNames(b(k));
end

%% ======================= 3. load Hemiduck outputs and link =======================
allSp = [D.species];
allV  = [D.Vswim];
% power-phase duration (sec) of every clip, if the Excel has that column
cPP = cols(find(headers == "power phase (sec)", 1));
allPP = nan(1, numel(D));
if ~isempty(cPP)
    for k = 1:numel(D), allPP(k) = toNum(C{rows(k), cPP}); end
end
unmatched = strings(0);

for m = 1:size(matList, 1)
    f  = fullfile(dataDir, matList{m, 1});
    vn = matList{m, 2};
    sp = string(matList{m, 3});
    if ~isfile(f)
        warning('File not found, skipped: %s', f);  continue
    end
    S = load(f, vn);
    R = S.(vn);

    inSp = find(strcmpi(allSp, sp));       % Excel rows of this species
    vMat = arrayfun(@hemiSpeed, R);        % speed of every saved entry

    % 1. link by ORDER: entry j in the .mat = j-th Excel row of this species
    %    (both are sorted by clip name).
    %    Safety net: the power-phase length must agree. The saved arrays have
    %    (power-phase frames + 1) rows; the Excel gives the power phase in sec.
    %    The speeds are NOT used for this check: Vswim in the .mat can differ
    %    from the Excel when the Hemiduck code was re-run with a different
    %    body-centre calculation (as for Netta), while the clips are the same.
    nOk = numel(R) == numel(inSp);
    frmOK = false;
    if nOk && ~isempty(cPP)
        fX = round(allPP(inSp) * FR);                                       % frames, Excel
        fM = arrayfun(@(r) size(r.(coordOf(matList{m,1})), 1) - 1, R);    % frames, .mat
        frmOK = all(fX(:) == fM(:));
        if ~frmOK
            bad = find(fX(:) ~= fM(:))';
            fprintf('%s: power-phase frames differ from the Excel in entries %s\n', ...
                    matList{m,1}, mat2str(bad));
        end
    end
    spdOK = nOk && all(abs(allV(inSp) - vMat(:)') <= speedTol);
    if frmOK || spdOK                      % either check is enough
        p = 1:numel(R);
        if frmOK && spdOK, how = 'by order (frames and speeds checked)';
        elseif frmOK,      how = 'by order (power-phase frames checked)';
        else,              how = 'by order (speeds checked)';
        end
        if ~spdOK
            dv = abs(allV(inSp) - vMat(:)');
            fprintf(['%s: Vswim in the .mat differs from the Excel (max %.3f m/s).\n' ...
                     '   Speed bins use the Excel Vswim.\n'], matList{m,1}, max(dv));
        end
    else
        % 2. fallback: link each entry to the Excel row with the same speed
        warning(['%s: the order of the entries does not match the Excel rows of %s.\n' ...
                 'Linking by swimming speed instead – check the order in the Excel.'], ...
                 matList{m,1}, sp);
        p = nan(1, numel(R));
        used = false(size(inSp));
        for j = 1:numel(R)
            d = abs(allV(inSp) - vMat(j));
            d(used) = Inf;                 % each Excel row can be linked only once
            [dmin, pj] = min(d);
            if isempty(dmin) || dmin > speedTol
                unmatched(end+1) = sprintf('%s  entry %d  (Vswim = %.4f)', matList{m,1}, j, vMat(j)); %#ok<SAGROW>
                continue
            end
            used(pj) = true;  p(j) = pj;
        end
        how = 'by speed';
    end

    nOK = 0;  maxDiff = 0;
    for j = find(~isnan(p))
        idx = inSp(p(j));
        D(idx).hemi      = R(j);
        D(idx).hemiSrc   = string(matList{m, 1});
        D(idx).hemiIndex = j;
        nOK = nOK + 1;  maxDiff = max(maxDiff, abs(allV(idx) - vMat(j)));
    end
    fprintf('%s: %d of %d entries linked to %s rows %s (max speed difference %.1e m/s)\n', ...
            matList{m,1}, nOK, numel(R), sp, how, maxDiff);
end

%% ======================= 4. summary =======================
fprintf('\n--- clips per species and speed bin ---\n');
sps = unique([D.species], 'stable');
fprintf('%-12s', 'species'); fprintf('%10s', binNames); fprintf('\n');
for s = sps
    fprintf('%-12s', s);
    for bb = binNames
        fprintf('%10d', sum([D.species] == s & [D.binName] == bb));
    end
    fprintf('\n');
end

noHemi = find(arrayfun(@(x) isempty(x.hemi), D));
if ~isempty(noHemi)
    fprintf('\nExcel clips with no Hemiduck data (%d):\n', numel(noHemi));
    for k = noHemi, fprintf('   %-10s %s\n', D(k).species, D(k).file); end
end
if ~isempty(unmatched)
    fprintf('\nHemiduck entries with no Excel row (%d):\n', numel(unmatched));
    fprintf('   %s\n', unmatched);
end

save(outFile, 'D', 'edges', 'binNames');
fprintf('\nSaved: %s\n', outFile);

%% ======================= helper functions =======================
function tf = isText(x)
tf = ischar(x) || isstring(x);
end

function tf = isBlank(x)
tf = isempty(x) || isa(x, 'missing') || ...
     (isText(x) && strlength(strtrim(string(x))) == 0) || ...
     (isnumeric(x) && isscalar(x) && isnan(x));
end

function v = toNum(x)
if isnumeric(x) && ~isempty(x), v = double(x);
elseif isText(x),               v = str2double(x);
else,                           v = NaN;
end
end

function v = hemiSpeed(r)
% swimming speed of one saved entry: the Vswim field if it exists,
% otherwise the magnitude of the mean body velocity, mean(V(:,1:3))
% (this is how Vswim is computed in the Hemiduck codes)
if isfield(r, 'Vswim') && isscalar(r.Vswim) && ~isnan(r.Vswim)
    v = double(r.Vswim);
else
    v = norm(mean(r.V(:, 1:3), 1, 'omitnan'));
end
end

function s = colLetter(n)
s = '';
while n > 0
    r = mod(n-1, 26);  s = [char(65 + r) s];  n = floor((n-1) / 26);
end
end
