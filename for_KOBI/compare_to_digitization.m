%% compare_to_digitization.m
% How different is the foot sent to the robot (stages_points.csv = the averaged
% foot of every species x speed bin, scaled to the model) from the feet that
% were actually digitized in each clip?
%
% The robot foot has a fixed size, so the comparison is about the DIRECTION and
% the SHAPE of the foot, at each of the 101 stages of the power phase:
%   1. dir_dev_deg  – angle between the direction point5->point7 of the robot foot
%                     and that of each clip (median / 90th percentile over clips and stages)
%   2. tip_dev_mm   – the same deviation as a distance of the tip (point 7) on the
%                     MODEL foot (each clip foot scaled to the model length too)
%   3. sweep_deg    – total angle the foot direction turns during the power phase:
%                     robot foot vs each clip (averaging can flatten the motion)
%   4. P6           – direction of point5->point6 (angle) and the ratio |5-6| / |5-7|
%   5. clip_spread  – how far the clips are from EACH OTHER (median angle between a
%                     clip and the mean direction of the clips), i.e. how much the
%                     ducks themselves differ – the deviation of the robot foot
%                     should be compared with this.
% Run loadAllDucks_underwater.m, underwaterMeans.m and makeRobotFiles.m first.
%
% Output: compare_to_digitization.xlsx + figure (also PNG)

clear; clc; close all;
dataDir = fileparts(mfilename('fullpath'));
load(fullfile(dataDir, 'allDucks_underwater.mat'), 'D');
M = load(fullfile(dataDir, 'underwater_strokeMeans.mat'), 'Out', 'tN', 'stageIdx');
R = readtable(fullfile(dataDir, 'stages_points.csv'));        % the robot file

coordField = containers.Map( ...
    {'HemiduckUnN_results.mat', 'HemiduckMandarin_results.mat', 'HemiduckPochard_results.mat'}, ...
    {'dat',                     'A',                            'A'});
flipYSpecies = "Netta";                    % as in underwaterMeans.m
spCode  = containers.Map({'mandarine', 'Netta', 'pochard'}, {'M', 'N', 'P'});
binCode = containers.Map({'slow', 'medium', 'fast'}, {'S', 'M', 'F'});
modelL  = containers.Map({'mandarine', 'Netta', 'pochard'}, {106, 165, 110});   % mm
pct = M.tN(M.stageIdx);  nSt = numel(pct);
ang = @(a, b) acosd(max(-1, min(1, sum(a .* b, 2) ./ (vecnorm(a, 2, 2) .* vecnorm(b, 2, 2)))));

% ---- every clip: vectors 5->6 and 5->7 at the 101 stages ----
nC = numel(D);
r6c = nan(nSt, 3, nC);  r7c = nan(nSt, 3, nC);
for k = 1:nC
    a = D(k).hemi.(coordField(char(D(k).hemiSrc)));
    n = size(a, 1);  t = linspace(0, 100, n)';
    sY = 1 - 2 * any(strcmpi(D(k).species, flipYSpecies));
    v6 = a(:, 16:18) - a(:, 13:15);  v7 = a(:, 19:21) - a(:, 13:15);
    v6(:, 2) = sY * v6(:, 2);  v7(:, 2) = sY * v7(:, 2);
    r6c(:, :, k) = interp1(t, v6, pct);
    r7c(:, :, k) = interp1(t, v7, pct);
end
species = [D.species]';  bins = [D.binName]';  files = erase([D.file]', "'");

% ---- compare, per species x bin ----
rows = {};  clipRows = {};  devCurve = struct();
for s = 1:size(M.Out, 1)
    for b = 1:size(M.Out, 2)
        o = M.Out(s, b);  sp = char(o.species);
        tag = [spCode(sp) binCode(char(o.bin))];
        Rg = R(startsWith(R.Name, tag) & ~isnan(str2double(extractAfter(R.Name, 2))), :);
        u7 = Rg{:, 8:10};  u6 = Rg{:, 5:7};                         % robot foot (model size, m)
        sel = find(species == o.species & bins == o.bin);
        nS = numel(sel);
        dev7 = nan(nSt, nS);  dev6 = nan(nSt, nS);  ratio = nan(nSt, nS);  sweepC = nan(nS, 1);
        for j = 1:nS
            c7 = r7c(:, :, sel(j));  c6 = r6c(:, :, sel(j));
            dev7(:, j)  = ang(c7, u7);
            dev6(:, j)  = ang(c6, u6);
            ratio(:, j) = vecnorm(c6, 2, 2) ./ vecnorm(c7, 2, 2);
            sweepC(j)   = sum(ang(c7(1:end-1, :), c7(2:end, :)), 'omitnan');
            clipRows(end+1, :) = {o.species, o.bin, files(sel(j)), D(sel(j)).indiv, ...
                median(dev7(:, j), 'omitnan'), max(dev7(:, j)), ...
                modelL(sp) * 2 * sind(median(dev7(:, j), 'omitnan') / 2), sweepC(j)}; %#ok<SAGROW>
        end
        % spread of the clips around their own mean direction (unit vectors)
        uC = r7c(:, :, sel) ./ vecnorm(r7c(:, :, sel), 2, 2);
        mC = mean(uC, 3, 'omitnan');
        spread = nan(nSt, nS);
        for j = 1:nS, spread(:, j) = ang(uC(:, :, j), mC); end
        sweepR = sum(ang(u7(1:end-1, :), u7(2:end, :)));
        ratioR = median(vecnorm(u6, 2, 2) ./ vecnorm(u7, 2, 2));
        tipmm  = @(d) modelL(sp) * 2 * sind(d / 2);           % chord on the model foot
        rows(end+1, :) = {o.species, o.bin, nS, ...
            median(dev7, 'all', 'omitnan'), prctile(dev7(:), 90), tipmm(median(dev7, 'all', 'omitnan')), tipmm(prctile(dev7(:), 90)), ...
            median(spread, 'all', 'omitnan'), ...
            median(ang(u7, mC)), ...
            sweepR, median(sweepC), ang(u7(1, :), u7(end, :)), median(ang(squeeze(r7c(1, :, sel))', squeeze(r7c(end, :, sel))')), ...
            median(dev6, 'all', 'omitnan'), ratioR, median(ratio, 'all', 'omitnan')}; %#ok<SAGROW>
        devCurve(s, b).median = median(dev7, 2, 'omitnan');
        devCurve(s, b).spread = median(spread, 2, 'omitnan');
        devCurve(s, b).name = sprintf('%s - %s (%d clips)', o.species, o.bin, nS);
    end
end
T = cell2table(rows, 'VariableNames', {'Species', 'SpeedBin', 'nClips', ...
    'dir_dev_median_deg', 'dir_dev_p90_deg', 'tip_dev_median_mm_model', 'tip_dev_p90_mm_model', ...
    'clip_spread_median_deg', 'robot_vs_meanClipDir_deg', ...
    'path_robot_deg', 'path_clips_median_deg', 'start_to_end_robot_deg', 'start_to_end_clips_median_deg', ...
    'P6_dir_dev_median_deg', 'ratio56_57_robot', 'ratio56_57_clips_median'});
CT = cell2table(clipRows, 'VariableNames', {'Species', 'SpeedBin', 'File', 'Indiv', ...
    'dir_dev_median_deg', 'dir_dev_max_deg', 'tip_dev_median_mm_model', 'path_clip_deg'});
disp(T);
CT = sortrows(CT, 'dir_dev_median_deg', 'descend');
disp('clips farthest from the robot foot:'); disp(CT(1:10, :));

outXls = fullfile(dataDir, 'compare_to_digitization.xlsx');
wm = {'WriteMode', 'overwritesheet'};
writetable(T,  outXls, 'Sheet', 'groups', wm{:});
writetable(CT, outXls, 'Sheet', 'clips',  wm{:});
fprintf('Saved: %s\n', outXls);

% ---- figure: deviation along the stroke ----
f = figure('Color', 'w', 'Position', [100 100 1200 700]);
tl = tiledlayout(size(M.Out, 1), size(M.Out, 2), 'TileSpacing', 'compact');
for s = 1:size(M.Out, 1)
    for b = 1:size(M.Out, 2)
        nexttile; hold on
        plot(pct, devCurve(s, b).median, 'r', 'LineWidth', 2);
        plot(pct, devCurve(s, b).spread, 'k--', 'LineWidth', 1.5);
        title(devCurve(s, b).name, 'Interpreter', 'none');  ylim([0 60]);  grid on; box off
        if s == 1 && b == 1, legend('robot foot vs clips', 'clips vs their own mean', 'Location', 'best'); end
        if b == 1, ylabel('angle (deg)'); end
        if s == size(M.Out, 1), xlabel('power phase (%)'); end
    end
end
title(tl, 'Direction of point 5 \rightarrow 7: robot foot vs digitized clips (median over clips)');
exportgraphics(f, fullfile(dataDir, 'compare_to_digitization.png'), 'Resolution', 200);
