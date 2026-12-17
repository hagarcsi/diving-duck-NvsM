%% underwaterMeans.m
% All the means for UNDERWATER swimming, for every duck species in every
% speed bin, in one code:
%   PART A – angles alphaw, Betaw, Ampw (one value per stroke, from the Excel
%            sheet "for graph less data"): mean, SD and SE
%   PART B – motion along the power stroke:
%            1. speed of point 7 (|V7|) along the stroke, mean ± SD
%            2. paths of points 5, 6 and 7, mean ± SD
%               (point 8 is not used: in the pochard file it is not in the
%               same coordinates as the other points)
%
% Run loadAllDucks_underwater.m first: it creates allDucks_underwater.mat
% (all 70 clips, Excel + Hemiduck outputs, each clip with its speed bin).
%
% Averaging (both parts) is done in two steps:
%   1. mean of the clips of the same individual within the bin
%   2. mean across individuals (each individual counts once)
%   SD = between individuals, SE = SD / sqrt(number of individuals).
% Pochard has no individual IDs (only sex), so there each clip is its own unit.
% Set avgByIndividual = false for a plain mean over all clips.
%
% Part B details
%   - The saved arrays in all three Hemiduck outputs cover the power phase
%     (number of rows = power-phase frames + 1). Each stroke is resampled to
%     0–100% of the power phase, so strokes of different durations can be
%     averaged. The main Excel, the figures and the .mat file use the full
%     curves (every 1%). A separate Excel gets only nStages equally spaced
%     stages (default 7: 0, 16.7, 33.3, 50, 66.7, 83.3, 100 %).
%   - Point paths are in the world (water) frame: the origin is point 3 at the
%     start of the power phase, so all clips start from the same place.
%     X = swimming direction, Z = up. (pathFrame = "body" -> relative to point 3)
%
% Output (in dataDir)
%   underwater_results.xlsx – all the results, one sheet each:
%       "angles_means"    – numbers: mean, SD, SE of each angle, n, mean speed
%       "angles_mean_SD"  – "mean ± SD" text, ready for a table
%       "angles_mean_SE"  – "mean ± SE" text, ready for a table
%       "angles_per_clip" – the value of every clip, with its bin
%       "V7"              – |V7| every 1% of the stroke (mean and SD per species × bin)
%       "paths"           – X, Y, Z of points 5, 6, 7 every 1% (mean and SD)
%   underwater_stages.xlsx  – simple file to share: the stages only
%       "README"                     – what every column means
%       "angles"                     – alphaw, Betaw, Ampw per species × bin (mean, SD, SE)
%       "Netta", "mandarine", "pochard" – one row per speed bin × stage:
%                                      V7 (mm/s) and positions of points 5, 6, 7 (m), mean and SD
%   underwater_strokeMeans.mat – struct Out (species × bin) with all the curves
%   5 figures: angles ± SD, angles ± SE, V7 along the stroke,
%              3D point paths, 3D foot triangles (points 5-6-7) at each stage

clear; clc;

%% ======================= settings =======================
dataDir = 'C:\Users\hagar\OneDrive\Desktop\for Phd!\question2\diving';
inFile  = fullfile(dataDir, 'allDucks_underwater.mat');
outXls  = fullfile(dataDir, 'underwater_results.xlsx');        % all results (for you)
outStages = fullfile(dataDir, 'underwater_stages.xlsx');      % stages only (to share)
outMat  = fullfile(dataDir, 'underwater_strokeMeans.mat');

avgByIndividual = true;         % false = plain mean over all clips

% order of the species in the figures and tables
speciesOrder = ["mandarine", "Netta", "pochard"];

% --- part A: angles ---
vars  = ["alphaw", "Betaw", "Ampw"];      % Excel columns to average
units = ["deg",    "deg",   "deg"];

% --- part B: motion along the stroke ---
% number of stages along the power phase given in the Excel (equally spaced,
% first = 0% = start of the power phase, last = 100% = end).
% 7 stages -> 0, 16.7, 33.3, 50, 66.7, 83.3, 100 %
% 101 stages -> every 1% (0, 1, 2, ... 100 %)
nStages = 101;

% which field in each saved struct holds the xyz of the points (3 columns per point)
coordField = containers.Map( ...
    {'HemiduckUnN_results.mat', 'HemiduckMandarin_results.mat', 'HemiduckPochard_results.mat'}, ...
    {'dat',                     'A',                            'A'});

% plausibility check: a foot point farther than this from point 7 (median over
% the stroke) is a digitizing error and is left out of the averages
maxSegLen = 0.15;               % m

% Netta was digitized in a LEFT-handed coordinate system, Mandarin and pochard
% in a right-handed one. In all three X = forward and Z = up, so the difference
% is in Y: for these species Y is multiplied by -1. |V7| is not affected.
flipYSpecies = "Netta";

% frame of the point paths:
%   "world" – relative to the water: origin = point refPoint at the start of
%             the power phase (the duck's own forward motion is included)
%   "body"  – relative to point refPoint in every frame
pathFrame = "world";
% reference point on the body. Point 3 is used because point 2 is missing
% in 25 of the 70 clips, while point 3 is present in all of them.
refPoint  = 3;

% 3D figures of the foot: starting view angle [azimuth elevation]
% (all panels rotate together – use the Rotate 3D button in the figure)
%   [0 0] = side view (X–Z),  [0 90] = top view (X–Y),  [-35 20] = oblique
viewAngle = [-35 20];

%% ======================= load (common to both parts) =======================
load(inFile, 'D', 'edges', 'binNames');
nC = numel(D);  nB = numel(binNames);

species = [D.species]';
indiv   = [D.indiv]';
hasID   = [D.hasID]';
bin     = [D.bin]';
Vswim   = [D.Vswim]';

% unit of averaging: the individual (pochard / avgByIndividual = false: the clip)
unitID = species + "_" + indiv;
noID   = ~hasID | ~avgByIndividual;
unitID(noID) = "clip_" + string(find(noID));

% species order in all figures and tables (names as in the Excel "duck" column);
% a species not listed here is added at the end
spList = speciesOrder(ismember(speciesOrder, species));
spList = [spList, setdiff(unique(species, 'stable')', spList, 'stable')]';
nS = numel(spList);

% bin labels, e.g. "<0.95", "0.95-1.15", ">=1.15"
rangeStr = strings(1, nB);
for b = 1:nB
    if edges(b) <= 0,             rangeStr(b) = sprintf('<%.2f', edges(b+1));
    elseif isinf(edges(b+1)),     rangeStr(b) = sprintf('>=%.2f', edges(b));
    else,                         rangeStr(b) = sprintf('%.2f-%.2f', edges(b), edges(b+1));
    end
end
binLabels = cellstr(binNames + " (" + rangeStr + ")");

%% ======================= PART A: angles =======================
nV = numel(vars);

% value of each angle in each clip – straight from the Excel columns, as read
% by loadAllDucks_underwater.m (D(k).alphaw = the "alphaw" cell of that clip's row)
X = nan(nC, nV);
for v = 1:nV
    X(:, v) = [D.(vars(v))]';
    if all(isnan(X(:, v)))
        warning('"%s" was not found in any clip.', vars(v));
    end
end

angM = nan(nS, nB, nV);  angSD = nan(nS, nB, nV);  angSE = nan(nS, nB, nV);
rows = {};
for s = 1:nS
    for b = 1:nB
        sel    = species == spList(s) & bin == b;
        nClips = sum(sel);
        units_ = unique(unitID(sel), 'stable');
        nU     = numel(units_);

        uX = nan(nU, nV);  uV = nan(nU, 1);
        for u = 1:nU                                   % step 1: per individual
            s2 = sel & unitID == units_(u);
            uX(u, :) = mean(X(s2, :), 1, 'omitnan');
            uV(u)    = mean(Vswim(s2), 'omitnan');
        end
        m   = mean(uX, 1, 'omitnan');                  % step 2: across individuals
        sd  = std(uX, 0, 1, 'omitnan');
        nOK = sum(~isnan(uX), 1);                      % units with a value
        sd(nOK < 2) = NaN;                             % no SD from a single unit
        se  = sd ./ sqrt(nOK);                         % standard error

        angM(s, b, :) = m;   angSD(s, b, :) = sd;   angSE(s, b, :) = se;
        rows(end+1, :) = [{spList(s), binNames(b), rangeStr(b), nClips, nU, ...
                           mean(uV, 'omitnan'), min(Vswim(sel)), max(Vswim(sel))}, ...
                           num2cell(m), num2cell(sd), num2cell(se)]; %#ok<SAGROW>
    end
end

base = {'Species','SpeedBin','Range_ms','nClips','nUnits','Vswim_mean','Vswim_min','Vswim_max'};
Res  = cell2table(rows, 'VariableNames', [base, cellstr(vars + "_mean"), ...
                                          cellstr(vars + "_SD"), cellstr(vars + "_SE")]);
txtSD = meanPlusMinus(Res, base, vars, units, "_SD");     % "mean ± SD" text
txtSE = meanPlusMinus(Res, base, vars, units, "_SE");     % "mean ± SE" text

perClip = table(species, [D.file]', indiv, Vswim, bin, [D.binName]', ...
    'VariableNames', {'Species','File','Indiv','Vswim','Bin','BinName'});
for v = 1:nV, perClip.(vars(v)) = X(:, v); end

disp(txtSD)

%% ======================= PART B: motion along the stroke =======================
% Every stroke is resampled to a fine time axis (every 1% of the power phase,
% plus the stage points), so the figures are smooth. The Excel gets only the
% stage points; the .mat file keeps the full curves.
stagePct = linspace(0, 100, nStages)';
tN = unique(round([linspace(0, 100, 101)'; stagePct], 8));
nT = numel(tN);
stageIdx = arrayfun(@(p) find(abs(tN - p) < 1e-6, 1), stagePct);   % rows of the stages
V7 = nan(nT, nC);
P  = nan(nT, 3, 3, nC);         % points 5,6,7 (world or body frame, see pathFrame)
okP5 = true(nC, 1);  okP6 = true(nC, 1);

for k = 1:nC
    h = D(k).hemi;
    if isempty(h), warning('%s: no Hemiduck data', D(k).file); continue, end
    a = h.(coordField(char(D(k).hemiSrc)));
    n = size(a, 1);
    t = linspace(0, 100, n)';

    % reference point on the body (point refPoint), gaps filled by interpolation
    C = a(:, 3*refPoint-2 : 3*refPoint);
    C = fillmissing(C, 'linear', 1, 'EndValues', 'nearest');
    if any(isnan(C(:)))
        warning('%s %s: point %d is missing – clip left out of the paths', ...
                D(k).species, D(k).file, refPoint);
    end
    if pathFrame == "world"
        % world (water) frame: subtract only the reference-point position at
        % the start of the power phase, so every clip starts from the same
        % origin and the duck's forward motion during the stroke stays in the path
        C = repmat(C(1, :), n, 1);
    end

    sY = 1 - 2 * any(strcmpi(D(k).species, flipYSpecies));   % -1 = mirror Y
    for q = 1:3                               % q = 1..3  ->  points 5..7
        pt  = q + 4;
        xyz = a(:, 3*pt-2 : 3*pt) - C;
        xyz(:, 2) = sY * xyz(:, 2);
        P(:, :, q, k) = interp1(t, xyz, tN);
    end
    V7(:, k) = interp1(t, h.V7(:, 4), tN);    % column 4 = |V7|

    % plausibility: distance of points 5 and 6 from point 7
    nm = ["point 5", "point 6"];
    L  = [median(vecnorm(P(:,:,1,k) - P(:,:,3,k), 2, 2), 'omitnan'), ...
          median(vecnorm(P(:,:,2,k) - P(:,:,3,k), 2, 2), 'omitnan')];
    bad = L > maxSegLen;
    okP5(k) = ~bad(1);  okP6(k) = ~bad(2);
    for i = find(bad)
        fprintf('  left out: %-10s %-22s %s (%.2f m from point 7)\n', ...
                D(k).species, D(k).file, nm(i), L(i));
    end
end

OutC = cell(nS, nB);
for s = 1:nS
    for b = 1:nB
        sel = species == spList(s) & bin == b;
        o = struct();
        o.species = spList(s);  o.bin = binNames(b);
        o.nClips  = sum(sel);
        o.Vswim   = mean([D(sel).Vswim]);

        [o.V7_mean, o.V7_SD, o.nUnits] = unitMean(V7, sel, unitID, true(nC,1));
        [o.P5_mean, o.P5_SD] = unitMean(squeeze(P(:,:,1,:)), sel, unitID, okP5);
        [o.P6_mean, o.P6_SD] = unitMean(squeeze(P(:,:,2,:)), sel, unitID, okP6);
        [o.P7_mean, o.P7_SD] = unitMean(squeeze(P(:,:,3,:)), sel, unitID, true(nC,1));
        o.nClipsP5 = sum(sel & okP5);
        o.nClipsP6 = sum(sel & okP6);
        o.nClipsP7 = sum(sel);
        OutC{s, b} = o;
    end
end
Out = cell2mat(OutC);           % nS x nB struct array

% short summary in the Command Window
fprintf('\n%-10s %-7s %7s %7s %7s %10s\n', 'species', 'bin', 'nClips', 'nUnits', 'Vswim', 'mean|V7|');
for s = 1:nS
    for b = 1:nB
        o = Out(s, b);
        fprintf('%-10s %-7s %7d %7d %7.2f %10.2f\n', o.species, o.bin, o.nClips, ...
                o.nUnits, o.Vswim, mean(o.V7_mean, 'omitnan'));
    end
end

% tables for the main Excel: full curves, one row per 1% of the power phase,
% one column per species × bin
r  = find(abs(tN - round(tN)) < 1e-9);           % rows at 0, 1, 2, ... 100 %
hV = {'stroke_pct'};  dV = tN(r);
hS = {'stroke_pct'};  dS = tN(r);
ax = 'XYZ';
for s = 1:nS
    for b = 1:nB
        o = Out(s, b);  tag = o.species + "_" + o.bin;
        hV = [hV, {char(tag + "_mean"), char(tag + "_SD")}];          %#ok<AGROW>
        dV = [dV, o.V7_mean(r), o.V7_SD(r)];                            %#ok<AGROW>
        for pt = ["P5", "P6", "P7"]
            mP = o.(pt + "_mean");  sP = o.(pt + "_SD");
            for i = 1:3
                hS = [hS, {char(tag + "_" + pt + ax(i) + "_mean"), ...
                           char(tag + "_" + pt + ax(i) + "_SD")}];  %#ok<AGROW>
                dS = [dS, mP(r, i), sP(r, i)];                     %#ok<AGROW>
            end
        end
    end
end

%% ======================= save everything =======================
% 'overwritesheet' = clear the sheet before writing it again
wm = {'WriteMode', 'overwritesheet'};
checkWritable(outXls);                 % stops with a clear message if the file is open
writetable(Res,     outXls, 'Sheet', 'angles_means',    wm{:});
writetable(txtSD,   outXls, 'Sheet', 'angles_mean_SD',  wm{:});
writetable(txtSE,   outXls, 'Sheet', 'angles_mean_SE',  wm{:});
writetable(perClip, outXls, 'Sheet', 'angles_per_clip', wm{:});
writetable(array2table(dV, 'VariableNames', hV), outXls, 'Sheet', 'V7',    wm{:});
writetable(array2table(dS, 'VariableNames', hS), outXls, 'Sheet', 'paths', wm{:});
save(outMat, 'Out', 'tN', 'stagePct', 'stageIdx', 'binNames', 'Res');

% ---- separate, simple Excel with the stages only (to share) ----
% one sheet per species; one row per speed bin × stage; clear column names
% (each sheet is cleared and written again; the file itself is not deleted,
%  because OneDrive may lock a file for a moment right after it is deleted)
checkWritable(outStages);
% all SPEEDS in this file are in mm/s (positions stay in m)
mmps = 1000;                                       % m/s -> mm/s
rangeMM = strings(1, nB);
for b = 1:nB
    if edges(b) <= 0,         rangeMM(b) = sprintf('<%g', edges(b+1) * mmps);
    elseif isinf(edges(b+1)), rangeMM(b) = sprintf('>=%g', edges(b) * mmps);
    else,                     rangeMM(b) = sprintf('%g-%g', edges(b) * mmps, edges(b+1) * mmps);
    end
end
readme = {
 'What is in this file'
 'Underwater swimming of three duck species: mean foot motion during the power phase (the propulsive part of the stroke).'
 'Sheet "angles": one row per species x speed bin. The kick angles alphaw, Betaw, Ampw have ONE value per stroke'
 '                (not per stage), in degrees: mean, SD and SE (SE = SD / sqrt(n_individuals)).'
 'Sheets "Netta", "mandarine", "pochard": the motion along the stroke. Each row = one speed bin x one stage.'
 ''
 'Columns of the species sheets'
 'ALL SPEEDS ARE IN mm/s. Positions are in m.'
 ''
 'speed_bin, speed_range_mm_s : the swimming-speed group (slow / medium / fast) and its range in mm/s'
 'mean_swim_speed_mm_s        : mean swimming speed of the duck in that group (mm/s)'
 'n_clips                    : number of video clips averaged in that group'
 sprintf('stage                      : 1 to %d, equally spaced along the power phase', nStages)
 'percent_of_power_phase     : 0 = start of the power phase, 100 = end'
 'V7_mean_mm_s, V7_SD_mm_s   : speed of point 7 (tip of the foot) relative to the water, mean and SD (mm/s)'
 'P5_X_mean_m ... P7_Z_mean_m: position of points 5, 6, 7 on the foot (m), mean; the _SD_m columns are the SD'
 ''
 'Coordinate system (same for all species, right-handed)'
 'X = swimming direction (forward), Z = up, Y = sideways.'
 'Origin = a point on the body (point 3) at the start of the power phase; positions are relative to the water (world frame),'
 'so the forward motion of the duck during the stroke is included.'
 ''
 'Averaging'
 'Clips of the same individual were averaged first, then individuals were averaged; SD is between individuals.'
 };
writecell(readme, outStages, 'Sheet', 'README', wm{:});

% angles: one value per stroke -> one row per species × speed bin
A = table();
for s = 1:nS
    for b = 1:nB
        o = Out(s, b);
        Ab = table();
        Ab.species             = spList(s);
        Ab.speed_bin           = binNames(b);
        Ab.speed_range_mm_s     = rangeMM(b);
        Ab.mean_swim_speed_mm_s = round(o.Vswim * mmps, 1);
        Ab.n_clips             = o.nClips;
        Ab.n_individuals       = o.nUnits;
        for v = 1:nV
            Ab.(vars(v) + "_mean_deg") = angM(s, b, v);
            Ab.(vars(v) + "_SD_deg")   = angSD(s, b, v);
            Ab.(vars(v) + "_SE_deg")   = angSE(s, b, v);
        end
        A = [A; Ab]; %#ok<AGROW>
    end
end
writetable(A, outStages, 'Sheet', 'angles', wm{:});

for s = 1:nS
    T = table();
    for b = 1:nB
        o = Out(s, b);  r = stageIdx;
        Tb = table();
        Tb.speed_bin          = repmat(binNames(b),  nStages, 1);
        Tb.speed_range_mm_s     = repmat(rangeMM(b), nStages, 1);
        Tb.mean_swim_speed_mm_s = repmat(round(o.Vswim * mmps, 1), nStages, 1);
        Tb.n_clips            = repmat(o.nClips,     nStages, 1);
        Tb.stage              = (1:nStages)';
        Tb.percent_of_power_phase = round(tN(r), 1);
        Tb.V7_mean_mm_s       = o.V7_mean(r) * mmps;
        Tb.V7_SD_mm_s         = o.V7_SD(r)   * mmps;
        for pt = ["P5", "P6", "P7"]
            mP = o.(pt + "_mean");
            for i = 1:3
                Tb.(pt + "_" + ax(i) + "_mean_m") = mP(r, i);
            end
        end
        for pt = ["P5", "P6", "P7"]
            sP = o.(pt + "_SD");
            for i = 1:3
                Tb.(pt + "_" + ax(i) + "_SD_m") = sP(r, i);
            end
        end
        T = [T; Tb]; %#ok<AGROW>
    end
    writetable(T, outStages, 'Sheet', char(spList(s)), wm{:});
end
fprintf('\nSaved:\n  %s\n  %s\n  %s\n', outXls, outStages, outMat);

%% ======================= figures =======================
plotBins(angM, angSD, vars, units, spList, binLabels, 'SD');   % figure 1: angles ± SD
plotBins(angM, angSE, vars, units, spList, binLabels, 'SE');   % figure 2: angles ± SE

% figure 3: V7 along the stroke
cols = lines(nS);
figure('Color', 'w', 'Name', 'Point 7 speed along the stroke');
tl = tiledlayout(1, nB, 'TileSpacing', 'compact');
for b = 1:nB
    nexttile; hold on
    hl = gobjects(nS, 1);
    for s = 1:nS
        o = Out(s, b);
        m = o.V7_mean;  sd = o.V7_SD;  sd(isnan(sd)) = 0;
        fill([tN; flipud(tN)], [m - sd; flipud(m + sd)], cols(s,:), ...
             'FaceAlpha', 0.15, 'EdgeColor', 'none');
        hl(s) = plot(tN, m, 'Color', cols(s,:), 'LineWidth', 1.5);
        plot(tN(stageIdx), m(stageIdx), 'o', 'MarkerSize', 5, ...      % the stages
             'MarkerFaceColor', cols(s,:), 'MarkerEdgeColor', 'none');
    end
    set(gca, 'XTick', round(stagePct, 1));
    title(binLabels{b});  xlabel('power phase (%)  –  dots = stages');  box off
    if b == 1, ylabel('|V7| (m/s)'); end
    % legend of this panel: species and number of clips in this speed bin
    legend(hl, spList + " (" + string(arrayfun(@(o) o.nClips, Out(:, b))) + " clips)", ...
           'Location', 'best', 'Box', 'off');
end
title(tl, 'Speed of point 7 along the power phase (mean ± SD)');

% figure 4: paths of points 5, 6, 7
plotPaths(Out, ["P5", "P6", "P7"], viewAngle, stageIdx, binNames, pathFrame);

% figure 5: the foot at each stage, as a triangle of points 5-6-7
plotTriangles(Out, viewAngle, stageIdx, binNames, pathFrame);

%% ======================= helper functions =======================
function [m, sd, nU] = unitMean(Y, sel, unitID, ok)
% Y: nT x nC  or  nT x 3 x nC.  Mean per unit, then mean and SD across units.
sel = sel & ok;
isVec = ndims(Y) == 3;
if isVec, sz = [size(Y,1) 3]; else, sz = [size(Y,1) 1]; end
units = unique(unitID(sel), 'stable');
nU = numel(units);
U = nan([sz nU]);
for u = 1:nU
    s2 = find(sel & unitID == units(u));
    if isVec, U(:,:,u) = mean(Y(:,:,s2), 3, 'omitnan');
    else,     U(:,1,u) = mean(Y(:,s2),   2, 'omitnan');
    end
end
m  = mean(U, 3, 'omitnan');
sd = std(U, 0, 3, 'omitnan');
if nU < 2, sd(:) = NaN; end
end

function txt = meanPlusMinus(Res, base, vars, units, suffix)
% table of "mean ± SD" (suffix "_SD") or "mean ± SE" (suffix "_SE") text
txt = Res(:, base);
txt.Vswim_mean = compose('%.2f', Res.Vswim_mean);
txt.Vswim_min  = compose('%.2f', Res.Vswim_min);
txt.Vswim_max  = compose('%.2f', Res.Vswim_max);
for v = 1:numel(vars)
    mm = Res.(vars(v) + "_mean");  ee = Res.(vars(v) + suffix);
    t = compose('%.1f ± %.1f', mm, ee);
    t(isnan(ee)) = compose('%.1f', mm(isnan(ee)));     % single unit: mean only
    t(isnan(mm)) = {''};
    txt.(vars(v) + " (" + units(v) + ")") = t;
end
end

function plotBins(M, E, vars, units, spList, binLabels, eName)
% one panel per angle; x = speed bin, one line per species, error bars = E
[nS, nB, nV] = size(M);
cols = lines(nS);
off  = linspace(-0.12, 0.12, nS);              % small x-shift so error bars don't overlap
figure('Color', 'w', 'Name', "Underwater – mean ± " + eName + " by speed bin");
tl = tiledlayout(1, nV, 'TileSpacing', 'compact');
for v = 1:nV
    nexttile; hold on
    for s = 1:nS
        errorbar((1:nB) + off(s), M(s, :, v), E(s, :, v), '-o', ...
            'Color', cols(s, :), 'MarkerFaceColor', cols(s, :), ...
            'LineWidth', 1.2, 'CapSize', 4);
    end
    % one label per tick (a line break inside a label splits it into two labels)
    set(gca, 'XTick', 1:nB, 'XTickLabel', binLabels, 'XLim', [0.5 nB+0.5]);
    xlabel('speed bin (m/s)');
    title(vars(v), 'Interpreter', 'none');  ylabel(units(v));  box off
end
legend(spList, 'Location', 'best');
title(tl, "Underwater – mean ± " + eName + " of each species in each speed bin");
end

function plotPaths(Out, pts, viewAngle, stageIdx, binNames, frame)
% 3D mean path of each point, one color per point.
%   - big filled marker with black edge = start of the power phase (stage 1)
%   - small dots = the other stages
%   - thin crosses at every stage = ± SD on X, Y and Z
% Rows = species, columns = speed bins. Panel title = bin and number of clips.
[nS, nB] = size(Out);
[pc, mk] = pointStyle();                       % fixed colour + marker per point
idx  = stageIdx(:)';                           % where to draw the stages
figure('Color', 'w', 'Name', "Paths of points " + join(erase(pts, "P"), ", "));
tl = tiledlayout(nS, nB, 'TileSpacing', 'compact');
axs = gobjects(nS, nB);
for s = 1:nS
    for b = 1:nB
        o = Out(s, b);
        axs(s, b) = nexttile; hold on
        hl = gobjects(numel(pts), 1);
        for p = 1:numel(pts)
            M  = o.(pts(p) + "_mean");
            SD = o.(pts(p) + "_SD");  SD(isnan(SD)) = 0;   % single unit: no SD
            for j = idx                                     % ± SD crosses (3 arms)
                for d = 1:3
                    e = zeros(1, 3);  e(d) = SD(j, d);
                    A = M(j, :) - e;  B = M(j, :) + e;
                    plot3([A(1) B(1)], [A(2) B(2)], [A(3) B(3)], '-', ...
                          'Color', [pc(p,:) 0.4], 'LineWidth', 0.7);
                end
            end
            hl(p) = plot3(M(:,1), M(:,2), M(:,3), '-', 'Color', pc(p,:), 'LineWidth', 1.5, ...
                          'Marker', mk{p}, 'MarkerIndices', [], 'MarkerFaceColor', pc(p,:));  % (marker shows in legend)
            plot3(M(idx(2:end),1), M(idx(2:end),2), M(idx(2:end),3), mk{p}, 'MarkerSize', 5, ...
                  'MarkerFaceColor', pc(p,:), 'MarkerEdgeColor', 'none');     % stages 2..end
            plot3(M(idx(1),1), M(idx(1),2), M(idx(1),3), mk{p}, 'MarkerSize', 9, ...
                  'MarkerFaceColor', pc(p,:), 'MarkerEdgeColor', 'k', 'LineWidth', 1.2);  % stage 1
        end
        title(sprintf('%s – %s (%d clips)', o.species, binNames(b), o.nClips), 'Interpreter', 'none');
        if s == 1 && b == 1
            legend(hl, "point " + erase(pts, "P"), 'Location', 'best', 'Box', 'off');
        end
    end
end
setup3D(axs, Out, ["P5", "P6", "P7"], viewAngle);
if frame == "world", fr = "world frame (origin = point 3 at stroke start)";
else,                fr = "relative to point 3";
end
title(tl, "Paths of points " + join(erase(pts, "P"), ", ") + " – " + fr + ...
          ", mean ± SD at each stage; big marker with black edge = start of power phase");
end

function plotTriangles(Out, viewAngle, stageIdx, binNames, frame)
% The foot in 3D at every stage of the power phase, drawn as a triangle that
% connects the mean positions of points 5, 6 and 7.
%   - triangles go from light (stage 1) to dark (last stage)
%   - stage 1 (start of the power phase) has a thick black outline
%   - the number of the stage is written next to point 7
%   - every corner has the fixed colour + marker of its point (see pointStyle),
%     the same as in the paths figure; stage 1 markers are bigger, black edge
%   - thin lines in the point colours = the paths of points 5, 6, 7
% Rows = species, columns = speed bins. Panel title = bin and number of clips.
[nS, nB] = size(Out);
nSt  = numel(stageIdx);
base = [0.00 0.35 0.70];                               % triangle colour (blue)
shade = @(i) 1 - (1 - base) * (0.25 + 0.75 * (i-1) / max(nSt-1, 1));   % light -> dark
[pc, mk] = pointStyle();                               % fixed colour + marker per point
figure('Color', 'w', 'Name', 'Foot triangles (points 5-6-7) at each stage');
tl = tiledlayout(nS, nB, 'TileSpacing', 'compact');
axs = gobjects(nS, nB);
for s = 1:nS
    for b = 1:nB
        o = Out(s, b);
        axs(s, b) = nexttile; hold on
        P5 = o.P5_mean;  P6 = o.P6_mean;  P7 = o.P7_mean;
        PP = {P5, P6, P7};
        % paths between the stages (thin, light version of each point colour)
        for p = 1:3
            plot3(PP{p}(:,1), PP{p}(:,2), PP{p}(:,3), '-', 'Color', [pc(p,:) 0.35]);
        end
        % one triangle per stage
        for i = 1:nSt
            j  = stageIdx(i);
            T  = [P5(j,:); P6(j,:); P7(j,:)];          % 3 corners x (X Y Z)
            c  = shade(i);
            if i == 1, ec = 'k'; lw = 2; else, ec = c; lw = 1; end
            patch(T(:,1), T(:,2), T(:,3), c, 'FaceAlpha', 0.35, 'EdgeColor', ec, 'LineWidth', lw);
            text(P7(j,1), P7(j,2), P7(j,3), "   " + i, 'FontSize', 8, 'Color', c * 0.8);
            % the corners: fixed marker + colour of each point
            for p = 1:3
                if i == 1, ms = 8; mec = 'k'; else, ms = 5; mec = 'none'; end
                plot3(PP{p}(j,1), PP{p}(j,2), PP{p}(j,3), mk{p}, 'MarkerSize', ms, ...
                      'MarkerFaceColor', pc(p,:), 'MarkerEdgeColor', mec);
            end
        end
        title(sprintf('%s – %s (%d clips)', o.species, binNames(b), o.nClips), 'Interpreter', 'none');
        if s == 1 && b == 1                                % legend of the point markers
            hl = gobjects(3, 1);
            for p = 1:3
                hl(p) = plot3(NaN, NaN, NaN, mk{p}, 'MarkerSize', 6, ...
                              'MarkerFaceColor', pc(p,:), 'MarkerEdgeColor', 'none');
            end
            legend(hl, ["point 5", "point 6", "point 7"], 'Location', 'best', 'Box', 'off');
        end
    end
end
setup3D(axs, Out, ["P5", "P6", "P7"], viewAngle);
if frame == "world", fr = "world frame (origin = point 3 at stroke start)";
else,                fr = "relative to point 3";
end
title(tl, "Foot at each stage (triangle = points 5, 6, 7) – " + fr + ...
          "; stage 1 = black outline, numbers = stage");
end

function setup3D(axs, Out, pts, viewAngle)
% same 3D look in all panels: equal axes, same limits, grid, labels, and
% all panels rotate together when one of them is rotated
allP = [];
for k = 1:numel(Out)
    for p = pts
        allP = [allP; Out(k).(p + "_mean")]; %#ok<AGROW>
    end
end
lo = min(allP, [], 1, 'omitnan');  hi = max(allP, [], 1, 'omitnan');
pad = 0.1 * max(hi - lo);
for a = axs(:)'
    axis(a, 'equal');  grid(a, 'on');  box(a, 'off');
    xlim(a, [lo(1)-pad hi(1)+pad]);  ylim(a, [lo(2)-pad hi(2)+pad]);  zlim(a, [lo(3)-pad hi(3)+pad]);
    xlabel(a, 'X (m)');  ylabel(a, 'Y (m)');  zlabel(a, 'Z (m)');
    view(a, viewAngle);
end
fig = ancestor(axs(1), 'figure');
setappdata(fig, 'viewLink', linkprop(axs(:), {'View'}));   % rotate together
rotate3d(fig, 'on');
end

function checkWritable(f)
% Checks that MATLAB can write to file f before writing to it.
% If the file is open in Excel (or locked for a moment by OneDrive), it tries
% again a few times, then stops with a clear message.
if ~isfile(f), return, end
for attempt = 1:5
    fid = fopen(f, 'a');
    if fid ~= -1, fclose(fid); return, end
    pause(1);                                          % wait a second and try again
end
error(['Cannot write to:\n  %s\n' ...
       'The file is probably open in Excel. Close it and run the code again.\n' ...
       '(If it is not open: wait a few seconds for OneDrive to finish syncing.)'], f);
end

function [pc, mk] = pointStyle()
% fixed colour and marker of points 5, 6, 7 – the same in every figure
pc = [0.85 0.33 0.10     % point 5: orange, circle
      0.10 0.60 0.20     % point 6: green,  square
      0.55 0.15 0.65];   % point 7: purple, diamond
mk = {'o', 's', 'd'};
end