function simulink_rapid(root)
% Rapid Accelerator at its best: one build, then runs without the up-to-date check, with prepared parameter sets.
% Adds its results to simulink.json and simulink-long.json, so run the other two scripts first.
%   matlab -batch "addpath('benchmarks'); simulink_rapid(pwd)"
% If the build says a .bat file is not recognised, the variable NoDefaultCurrentDirectoryInExePath is set.
out = fullfile(root, 'benchmarks', 'results'); c = readmatrix(fullfile(out, 'sweep-cases.csv'));
work = tempname; mkdir(work); old = cd(work); done = onCleanup(@() cd(old));
Simulink.fileGenControl('set', 'CacheFolder', work, 'CodeGenFolder', work); load_system('simulink');
% ---- the sweep
m = 'motorbench'; simulink_motor(m, 'constant', '5', '0:0.01:5'); set_param(m, 'SimulationMode', 'rapid', 'DefaultParameterBehavior', 'Tunable');
t0 = tic; p = Simulink.BlockDiagram.buildRapidAcceleratorTarget(m); s = struct('buildSeconds', toc(t0)); n = 60; s.raw = zeros(1, n); worst = 0;
args = {'SimulationMode', 'rapid', 'RapidAcceleratorUpToDateCheck', 'off'};
sim(m, args{:}, 'RapidAcceleratorParameterSets', p);
for k = 1:n
    pk = Simulink.BlockDiagram.modifyTunableParameters(p, 'R', c(k,1), 'J', c(k,2));
    t0 = tic; o = sim(m, args{:}, 'RapidAcceleratorParameterSets', pk); s.raw(k) = toc(t0);
    A = [-c(k,1)/0.1, -1; 0.1/c(k,2), -0.01/c(k,2)]; xs = -(A \ [120; 0]); E = expm(0.01*A); z = -xs; y = zeros(501, 2);
    for i = 1:501, y(i, :) = (z + xs)'; z = E*z; end
    v = [o.yout{1}.Values.Data, o.yout{2}.Values.Data]; worst = max(worst, max(max(abs(v - y)) ./ max(abs(y))));
end
q = sort(s.raw); s.runs = n; s.largestRelativeError = worst; s.medianSecondsPerRun = median(q); s.p95SecondsPerRun = q(ceil(0.95*n));
put(fullfile(out, 'simulink.json'), {'rapid_fastrestart_on', 'rapid_fastrestart_off'}, 'rapid_no_check', s); disp(rmfield(s, 'raw'));
% ---- the long run
m = 'motorlong'; simulink_motor(m, 'pulse', '2000', '0:0.1:2000');
t0 = tic; p = Simulink.BlockDiagram.buildRapidAcceleratorTarget(m); s = struct('buildSeconds', toc(t0)); s.raw = zeros(1, 30);
sim(m, args{:}, 'RapidAcceleratorParameterSets', p);
for k = 1:30, t0 = tic; o = sim(m, args{:}, 'RapidAcceleratorParameterSets', p); s.raw(k) = toc(t0); end
assert(numel(o.yout{1}.Values.Data) == 20001); q = sort(s.raw); s.medianSeconds = median(q); s.p95Seconds = q(29);
put(fullfile(out, 'simulink-long.json'), {}, 'rapid_no_check', s); disp(rmfield(s, 'raw'));
end

function put(file, drop, name, s)
r = jsondecode(fileread(file)); drop = drop(isfield(r, drop)); r = rmfield(r, drop); r.(name) = s;
f = fopen(file, 'w'); fwrite(f, jsonencode(r, 'PrettyPrint', true)); fclose(f);
end
