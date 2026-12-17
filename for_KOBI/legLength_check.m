%% legLength_check.m
% How constant is the "leg length" = 3D distance between point 5 and point 7
% during the power phase? Uses the same clips, frames and speed bins as
% underwaterMeans.m (run loadAllDucks_underwater.m + underwaterMeans.m first).
%
% It answers four questions:
%   1. Within one stroke: how much does L5-7 change along the power phase?
%      (per clip: mean, SD, CV, min, max, range as % of the mean)
%   2. Between strokes of the same individual (CV of the clip means)
%   3. Between individuals of the same species (CV of the individual means)
%   4. Between species (mean of the individual means)
%   + Variance split: which part of the total variation is within the stroke,
%     between clips of one individual, and between individuals.
%   + Effect of averaging: L5-7 of the AVERAGED foot (underwater_strokeMeans.mat,
%     the base of stages_points.csv) vs the mean of the per-clip L5-7 at each stage.
%     Averaging point positions over clips shortens the distance between them.
%
% Output (in this folder): legLength_check.xlsx + 3 figures (also saved as PNG)

clear; clc; close all;

%% ======================= settings =======================
dataDir = fileparts(mfilename('fullpath'));
inFile  = fullfile(dataDir, 'allDucks_underwater.mat');
meanFile = fullfile(dataDir, 'underwater_strokeMeans.mat');
outXls  = fullfile(dataDir, 'legLength_check.xlsx');
ptA = 5;  ptB = 7;
coordField = containers.Map( ...
    {'HemiduckUnN_results.mat', 'HemiduckMandarin_results.mat', 'HemiduckPochard_results.mat'}, ...
    {'dat',                     'A',                            'A'});
speciesOrder = ["mandarine", "Netta", "pochard"];
tN = (0:100)';                       % % of the power phase

%% ======================= per clip =======================
load(inFile, 'D', 'binNames');
nC = numel(D);
Lt = nan(numel(tN), nC);              % L5-7 along the stroke, resampled to 0..100 %
clipRows = cell(nC, 13);
for k = 1:nC
    h = D(k).hemi;
    a = h.(coordField(char(D(k).hemiSrc)));
    L = vecnorm(a(:, 3*ptA-2:3*ptA) - a(:, 3*ptB-2:3*ptB), 2, 2);    % m, every frame
    n = numel(L);
    ok = ~isnan(L);
    if nnz(ok) >= 2
        Lt(:, k) = interp1(linspace(0, 100, n)', L, tN);
    end
    Lm = mean(L, 'omitnan');
    unit = D(k).indiv;  if ~D(k).hasID, unit = "clip" + k; end
    clipRows(k, :) = {D(k).species, erase(D(k).file, "'"), D(k).indiv, unit, D(k).binName, ...
        D(k).Vswim, nnz(ok), n, Lm * 1000, std(L, 'omitnan') * 1000, ...
        100 * std(L, 'omitnan') / Lm, min(L) * 1000, max(L) * 1000};
end
C = cell2table(clipRows, 'VariableNames', {'Species','File','Indiv','Unit','SpeedBin','Vswim', ...
    'nFramesOK','nFrames','L_mean_mm','L_SD_mm','L_CV_pct','L_min_mm','L_max_mm'});
C.L_range_pct = 100 * (C.L_max_mm - C.L_min_mm) ./ C.L_mean_mm;      % within-stroke range
C.L_start_mm  = Lt(1, :)' * 1000;
C.L_mid_mm    = Lt(51, :)' * 1000;
C.L_end_mm    = Lt(end, :)' * 1000;

%% ======================= per species =======================
spRows = {};  indRows = {};
for sp = speciesOrder
    Cs = C(C.Species == sp, :);
    % individual means (pochard: no IDs -> each clip is its own unit; also give sex)
    [g, ids] = findgroups(Cs.Indiv);
    indMean = splitapply(@mean, Cs.L_mean_mm, g);
    indSD   = splitapply(@std,  Cs.L_mean_mm, g);
    indN    = splitapply(@numel, Cs.L_mean_mm, g);
    for i = 1:numel(ids)
        indRows(end+1, :) = {sp, ids(i), indN(i), indMean(i), indSD(i), 100 * indSD(i) / indMean(i)}; %#ok<SAGROW>
    end
    hasID = ~strcmpi(sp, "pochard");

    % variance split (frames within clip / clips within individual / individuals)
    Ls = Lt(:, C.Species == sp) * 1000;
    vWithin   = mean(var(Ls, 0, 1, 'omitnan'), 'omitnan');                 % along the stroke
    if hasID
        vClip = mean(splitapply(@(x) var(x), Cs.L_mean_mm, g), 'omitnan');  % clips of one individual
        vInd  = var(indMean);                                                % between individuals
    else
        vClip = var(Cs.L_mean_mm);  vInd = NaN;
    end
    vTot = sum([vWithin vClip vInd], 'omitnan');

    spRows(end+1, :) = {sp, height(Cs), numel(ids), mean(indMean), std(indMean), ...
        100 * std(indMean) / mean(indMean), ...
        median(Cs.L_CV_pct), max(Cs.L_CV_pct), median(Cs.L_range_pct), max(Cs.L_range_pct), ...
        mean(Cs.L_start_mm, 'omitnan'), mean(Cs.L_mid_mm, 'omitnan'), mean(Cs.L_end_mm, 'omitnan'), ...
        100 * vWithin / vTot, 100 * vClip / vTot, 100 * vInd / vTot}; %#ok<SAGROW>
end
S = cell2table(spRows, 'VariableNames', {'Species','nClips','nUnits', ...
    'L_mean_of_units_mm','L_SD_between_units_mm','CV_between_units_pct', ...
    'withinStroke_CV_median_pct','withinStroke_CV_max_pct', ...
    'withinStroke_range_median_pct','withinStroke_range_max_pct', ...
    'L_start_mm','L_mid_mm','L_end_mm', ...
    'var_withinStroke_pct','var_betweenClips_pct','var_betweenIndiv_pct'});
I = cell2table(indRows, 'VariableNames', {'Species','Indiv','nClips','L_mean_mm','L_SD_between_clips_mm','CV_between_clips_pct'});

%% ======================= averaged foot vs real foot =======================
M = load(meanFile, 'Out', 'tN', 'stageIdx');
avgRows = {};
for s = 1:size(M.Out, 1)
    for b = 1:size(M.Out, 2)
        o = M.Out(s, b);
        Lavg = vecnorm(o.P5_mean(M.stageIdx, :) - o.P7_mean(M.stageIdx, :), 2, 2) * 1000;  % averaged foot
        sel = C.Species == o.species & C.SpeedBin == o.bin;
        Lreal = mean(Lt(:, sel), 2, 'omitnan') * 1000;                                       % mean of real feet
        pct = M.tN(M.stageIdx);
        Lreal = interp1(tN, Lreal, pct);
        short = 100 * (Lavg - Lreal) ./ Lreal;
        avgRows(end+1, :) = {o.species, o.bin, nnz(sel), mean(Lreal), mean(Lavg), ...
            mean(short), min(short), max(Lavg) - min(Lavg), 100 * (max(Lavg) - min(Lavg)) / mean(Lavg)}; %#ok<SAGROW>
    end
end
A = cell2table(avgRows, 'VariableNames', {'Species','SpeedBin','nClips', ...
    'L_realFeet_mean_mm','L_averagedFoot_mean_mm','averagedShorter_mean_pct', ...
    'averagedShorter_worst_pct','averagedFoot_range_mm','averagedFoot_range_pct'});

%% ======================= show + save =======================
disp('=== per species ===');  disp(S)
disp('=== per individual (CV between clips) ==='); disp(I)
disp('=== averaged foot (stages_points) vs real feet ==='); disp(A)

wm = {'WriteMode', 'overwritesheet'};
writetable(S, outXls, 'Sheet', 'species', wm{:});
writetable(I, outXls, 'Sheet', 'individuals', wm{:});
writetable(C, outXls, 'Sheet', 'clips', wm{:});
writetable(A, outXls, 'Sheet', 'averaged_vs_real', wm{:});
T = array2table([tN, Lt * 1000], 'VariableNames', ['pct'; cellstr(C.Species + "_" + C.File)]);
writetable(T, outXls, 'Sheet', 'L_along_stroke', wm{:});
fprintf('\nSaved: %s\n', outXls);

%% ======================= figures =======================
cols = lines(numel(speciesOrder));

% 1. L5-7 along the stroke, every clip (thin) + species mean (thick)
f1 = figure('Color', 'w', 'Position', [100 100 1200 380]);
tl = tiledlayout(1, numel(speciesOrder), 'TileSpacing', 'compact');
for s = 1:numel(speciesOrder)
    nexttile; hold on
    sel = C.Species == speciesOrder(s);
    plot(tN, Lt(:, sel) * 1000, 'Color', [cols(s,:) 0.3]);
    plot(tN, mean(Lt(:, sel), 2, 'omitnan') * 1000, 'Color', cols(s,:), 'LineWidth', 2.5);
    title(sprintf('%s (%d clips)', speciesOrder(s), nnz(sel)));
    xlabel('power phase (%)'); if s == 1, ylabel('L_{5-7} (mm)'); end
    grid on; box off
end
linkaxes(findall(f1, 'Type', 'axes'), 'y');
title(tl, 'Distance point 5 - point 7 along the power phase (thin = clip, thick = mean)');
exportgraphics(f1, fullfile(dataDir, 'legLength_alongStroke.png'), 'Resolution', 200);

% 2. clip means by individual (box = individual), within-stroke range as error bar
f2 = figure('Color', 'w', 'Position', [100 100 1200 420]);
tl = tiledlayout(1, numel(speciesOrder), 'TileSpacing', 'compact');
for s = 1:numel(speciesOrder)
    nexttile; hold on
    Cs = C(C.Species == speciesOrder(s), :);
    [g, ids] = findgroups(Cs.Indiv);
    for i = 1:numel(ids)
        r = find(g == i);
        x = i + linspace(-0.2, 0.2, numel(r))';
        errorbar(x, Cs.L_mean_mm(r), Cs.L_mean_mm(r) - Cs.L_min_mm(r), Cs.L_max_mm(r) - Cs.L_mean_mm(r), ...
            'o', 'Color', cols(s,:), 'MarkerFaceColor', cols(s,:), 'CapSize', 3);
        plot([i-0.3 i+0.3], mean(Cs.L_mean_mm(r)) * [1 1], 'k-', 'LineWidth', 2);
    end
    set(gca, 'XTick', 1:numel(ids), 'XTickLabel', ids, 'XLim', [0.4 numel(ids)+0.6]);
    title(speciesOrder(s)); if s == 1, ylabel('L_{5-7} (mm)'); end
    grid on; box off
end
linkaxes(findall(f2, 'Type', 'axes'), 'y');
title(tl, 'Mean L_{5-7} of every clip (dot), min-max within the stroke (bar), individual mean (black line)');
exportgraphics(f2, fullfile(dataDir, 'legLength_individuals.png'), 'Resolution', 200);

% 3. averaged foot vs real feet, per species x bin
f3 = figure('Color', 'w', 'Position', [100 100 1200 700]);
tl = tiledlayout(size(M.Out, 1), size(M.Out, 2), 'TileSpacing', 'compact');
for s = 1:size(M.Out, 1)
    for b = 1:size(M.Out, 2)
        nexttile; hold on
        o = M.Out(s, b);
        sel = C.Species == o.species & C.SpeedBin == o.bin;
        Lavg = vecnorm(o.P5_mean - o.P7_mean, 2, 2) * 1000;
        plot(tN, mean(Lt(:, sel), 2, 'omitnan') * 1000, 'k', 'LineWidth', 2);
        plot(M.tN, Lavg, 'r--', 'LineWidth', 2);
        title(sprintf('%s - %s (%d clips)', o.species, o.bin, nnz(sel)));
        if s == 1 && b == 1, legend('mean of real feet', 'averaged foot (stages\_points)', 'Location', 'best'); end
        if b == 1, ylabel('L_{5-7} (mm)'); end
        if s == size(M.Out, 1), xlabel('power phase (%)'); end
        grid on; box off
    end
end
title(tl, 'L_{5-7}: mean of the real feet vs the averaged foot sent to the robot');
exportgraphics(f3, fullfile(dataDir, 'legLength_averaged_vs_real.png'), 'Resolution', 200);
