function makeRobotFiles(inFile, outDir)
%% makeRobotFiles.m
% Builds the two files for the robot from the stroke means of underwaterMeans.m:
%   stages_points.csv       – foot points 5, 6, 7 at every stage, relative to point 5
%                             (P1 = point 5 = origin, P2 = point 6, P3 = point 7), in m
%   velocity_data_full.xlsx – for every group and stage: Speed = mean |V7| (mm/s),
%                             Vel = mean swimming speed of the group (mm/s),
%                             Beta = 0, Vfac = 1, MoveType = Linear
% Groups: species (M = mandarin, N = Netta, P = pochard) x speed bin (S/M/F).
% The number of stages is the one set in underwaterMeans.m (nStages) – run that first.
%
% Usage:  makeRobotFiles                      (uses the files in this folder)
%         makeRobotFiles(inFile, outDir)      (other input .mat / output folder)

here = fileparts(mfilename('fullpath'));
if nargin < 1 || isempty(inFile), inFile = fullfile(here, 'underwater_strokeMeans.mat'); end
if nargin < 2 || isempty(outDir), outDir = here; end

% ---- foot models of the robot ----
% Distance point 5 - point 7 of each model (m).
%   stages_points.csv      – scaled to the models (for the robot)
%   stages_points_real.csv – real duck size, not scaled
% Set modelL57 to [] to write only the real size into stages_points.csv.
modelL57 = containers.Map({'mandarine', 'Netta', 'pochard'}, {0.106, 0.165, 0.110});
modelL56 = containers.Map({'mandarine', 'Netta', 'pochard'}, {0.100, 0.155, 0.110});   % point 5 - point 6
% How the scale (model / real) is chosen:
%   "species" – ONE scale per species = model length / mean point5-7 distance
%               over ALL the clips of that species (all speed bins, all frames
%               of the power phase). The whole foot of every group and stage is
%               multiplied by it, so the real changes of the foot are kept.
%   "stage"   – a separate scale at every stage, so that point 7 is always
%               exactly at the model length (only the direction is kept).
%   "unit"    – unit vectors: at every stage the direction point5->point7 is
%               multiplied by modelL57 and the direction point5->point6 by
%               modelL56, so BOTH points are exactly at the model distances.
scaleMode = "unit";
% the robot speed (Speed, Vel) is NOT scaled

S = load(inFile, 'Out', 'stageIdx');
Out = S.Out;  idx = S.stageIdx(:);  nSt = numel(idx);

% mean point5-7 distance of every species over all its clips (for "species")
spScale = containers.Map();
if ~isempty(modelL57) && scaleMode == "species"
    A = load(fullfile(fileparts(inFile), 'allDucks_underwater.mat'), 'D');  Dd = A.D;
    cf = containers.Map( ...
        {'HemiduckUnN_results.mat', 'HemiduckMandarin_results.mat', 'HemiduckPochard_results.mat'}, ...
        {'dat', 'A', 'A'});
    Lc = nan(numel(Dd), 1);
    for k = 1:numel(Dd)
        a = Dd(k).hemi.(cf(char(Dd(k).hemiSrc)));
        Lc(k) = mean(vecnorm(a(:, 13:15) - a(:, 19:21), 2, 2), 'omitnan');   % clip mean
    end
    fprintf('Scale model / real per species (all clips):\n');
    for sp = ["mandarine", "Netta", "pochard"]
        m = [Dd.species]' == sp;
        Lr = mean(Lc(m), 'omitnan');
        spScale(char(sp)) = modelL57(char(sp)) / Lr;
        fprintf('  %-10s %2d clips  real %.1f mm  model %.1f mm  scale %.3f\n', ...
                sp, nnz(m), Lr * 1000, modelL57(char(sp)) * 1000, spScale(char(sp)));
    end
end

spCode  = containers.Map({'mandarine', 'Netta', 'pochard'}, {'M', 'N', 'P'});
spName  = containers.Map({'mandarine', 'Netta', 'pochard'}, {'Mandarin', 'Netta', 'Pochard'});
binCode = containers.Map({'slow', 'medium', 'fast'}, {'S', 'M', 'F'});

% row order as in the original files: Mandarin, Netta, Pochard; S, M, F
spOrder = ["mandarine", "Netta", "pochard"];
nB = size(Out, 2);

names = strings(0, 1);  pts = zeros(0, 9);  ptsM = zeros(0, 9);  scl = zeros(0, 1);
vel = {};
for sp = spOrder
    s = find([Out(:, 1).species] == sp);
    for b = 1:nB
        o = Out(s, b);
        sc = spCode(char(sp));  bc = binCode(char(o.bin));
        P5 = o.P5_mean(idx, :);  P6 = o.P6_mean(idx, :);  P7 = o.P7_mean(idx, :);
        for k = 1:nSt
            names(end+1, 1) = sprintf('%s%s%d', sc, bc, k);                     %#ok<AGROW>
            r6 = P6(k,:) - P5(k,:);  r7 = P7(k,:) - P5(k,:);
            pts(end+1, :)   = [0 0 0, r6, r7];                                   %#ok<AGROW>
            if ~isempty(modelL57)
                if scaleMode == "unit"                                           % unit vectors
                    f = modelL57(char(sp)) / norm(r7);
                    ptsM(end+1, :) = [0 0 0, modelL56(char(sp)) * r6 / norm(r6), f * r7]; %#ok<AGROW>
                else
                    if scaleMode == "species", f = spScale(char(sp));            % one scale per species
                    else,                      f = modelL57(char(sp)) / norm(r7);% scale of this stage
                    end
                    ptsM(end+1, :) = [0 0 0, f * r6, f * r7];                    %#ok<AGROW>
                end
                scl(end+1, 1)  = f;                                              %#ok<AGROW>
            end
            vel(end+1, :)   = {sprintf('%s %s', spName(char(sp)), bc), k, 'Linear', ...
                               o.V7_mean(idx(k)) * 1000, round(o.Vswim * 1000, 1), 0, 1}; %#ok<AGROW>
        end
    end
end

% ---- stages_points.csv ----
vn = {'P1x','P1y','P1z','P2x','P2y','P2z','P3x','P3y','P3z'};
T = addvars(array2table(pts, 'VariableNames', vn), names, 'Before', 1, 'NewVariableNames', 'Name');
csvFile = fullfile(outDir, 'stages_points.csv');
if isempty(modelL57)
    writetable(T, csvFile);
else
    writetable(T, fullfile(outDir, 'stages_points_real.csv'));
    TM = addvars(array2table(ptsM, 'VariableNames', vn), names, 'Before', 1, 'NewVariableNames', 'Name');
    writetable(TM, csvFile);
    % plain unit vectors (length 1) of point5->point6 and point5->point7,
    % to be multiplied by any size
    U = pts;
    U(:, 4:6) = pts(:, 4:6) ./ vecnorm(pts(:, 4:6), 2, 2);
    U(:, 7:9) = pts(:, 7:9) ./ vecnorm(pts(:, 7:9), 2, 2);
    TU = addvars(array2table(U, 'VariableNames', vn), names, 'Before', 1, 'NewVariableNames', 'Name');
    writetable(TU, fullfile(outDir, 'stages_points_unit.csv'));
    % resulting point5-7 distance in the robot file, per group, vs the model
    g = extractBefore(names, 3);
    [G, gn] = findgroups(g);
    L = vecnorm(ptsM(:, 7:9), 2, 2) * 1000;
    mL = containers.Map({'M', 'N', 'P'}, {modelL57('mandarine'), modelL57('Netta'), modelL57('pochard')});
    fprintf('Point 5-7 distance in stages_points.csv (mm): mean, min-max over the stages, vs model\n');
    for i = 1:numel(gn)
        Li = L(G == i);  m = mL(extractBefore(gn(i), 2)) * 1000;
        fprintf('  %s  %6.1f  (%6.1f-%6.1f)   model %5.1f   mean %+5.1f%%\n', ...
                gn(i), mean(Li), min(Li), max(Li), m, 100 * (mean(Li) - m) / m);
    end
    L56 = vecnorm(ptsM(:, 4:6), 2, 2) * 1000;
    L67 = vecnorm(ptsM(:, 7:9) - ptsM(:, 4:6), 2, 2) * 1000;
    fprintf('Point 5-6 and point 6-7 distances in stages_points.csv (mm): mean (min-max)\n');
    for i = 1:numel(gn)
        a = L56(G == i);  c = L67(G == i);
        fprintf('  %s  5-6 %6.1f (%6.1f-%6.1f)   6-7 %5.1f (%5.1f-%5.1f)\n', ...
                gn(i), mean(a), min(a), max(a), mean(c), min(c), max(c));
    end
end

% ---- velocity_data_full.xlsx ----
xlsFile = fullfile(outDir, 'velocity_data_full.xlsx');
head = {
    sprintf('Velocity / speed data for the addV template - all 9 groups, %d stages each', nSt), '', '', '', '', '', '';
    sprintf(['Built by makeRobotFiles.m from %s. Speed = mean speed of point 7 at the stage (mm/s); ' ...
             'Vel = mean swimming speed of the group (mm/s). Stages are equally spaced along the power phase ' ...
             '(stage 1 = 0%%, stage %d = 100%%).'], 'underwater_strokeMeans.mat', nSt), '', '', '', '', '', '';
    '', '', '', '', '', '', '';
    'Group', 'PointNumber', 'MoveType', 'Speed', 'Vel', 'Beta', 'Vfac'};
writecell([head; vel], xlsFile, 'Sheet', 'Velocities', 'WriteMode', 'overwritesheet');

fprintf('Saved (%d groups x %d stages):\n  %s\n  %s\n', numel(spOrder) * nB, nSt, csvFile, xlsFile);
end
