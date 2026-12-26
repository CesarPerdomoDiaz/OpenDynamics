function simulink_sweep(root)
% The 1,000 motor runs of engine.jl in Simulink: same equations, cases, tolerances and output times.
%   matlab -batch "addpath('benchmarks'); simulink_sweep(pwd)"
% Needs Simulink. Models are built in a temporary folder; nothing is saved in the project but the results.
out = fullfile(root, 'benchmarks', 'results');
c = readmatrix(fullfile(out, 'sweep-cases.csv'));
work = tempname; mkdir(work); old = cd(work); done = onCleanup(@() leave(old, work));
Simulink.fileGenControl('set', 'CacheFolder', work, 'CodeGenFolder', work);
r = struct('matlab', version, 'release', version('-release'), 'runs', size(c, 1), 'samples', 501);
t0 = tic; load_system('simulink'); r.loadSimulinkSeconds = toc(t0);
t0 = tic; simulink_motor('motorbench', 'constant', '5', '0:0.01:5'); r.buildModelSeconds = toc(t0);
T = (0:0.01:5)'; truth = cell(size(c, 1), 1);
for k = 1:size(c, 1)
    A = [-c(k,1)/0.1, -0.1/0.1; 0.1/c(k,2), -0.01/c(k,2)]; xs = -(A \ [12/0.1; 0]); E = expm(0.01*A); z = -xs; y = zeros(501, 2);
    for i = 1:501, y(i, :) = (z + xs)'; z = E*z; end
    truth{k} = y;
end
modes = {'normal', 'accelerator', 'rapid'};
for q = 1:3
    for fast = {'on', 'off'}
        name = [modes{q} '_fastrestart_' fast{1}];
        try
            r.(name) = measure('motorbench', modes{q}, fast{1}, c, truth);
        catch e
            r.(name) = struct('failed', true, 'message', e.message);
        end
        fprintf('%s %s\n', name, jsonencode(rmfield2(r.(name))));
        f = fopen(fullfile(out, 'simulink.json'), 'w'); fwrite(f, jsonencode(r, 'PrettyPrint', true)); fclose(f);
    end
end
end

function s = rmfield2(s)
if isfield(s, 'raw'), s = rmfield(s, 'raw'); end
end

function leave(old, work)
bdclose('all'); cd(old); clear mex %#ok<CLMEX>
try, Simulink.fileGenControl('reset'); rmdir(work, 's'); catch, end
end

function s = measure(m, mode, fast, c, truth)
set_param(m, 'FastRestart', 'off', 'SimulationMode', mode);
n = size(c, 1);
% Every run is timed by itself. Without Fast Restart each one initialises the model again, so fewer are taken.
if strcmp(fast, 'on'), n = 300; else, n = 30; end
in = repmat(Simulink.SimulationInput(m), 1, n);
for k = 1:n
    in(k) = in(k).setVariable('R', c(k,1)).setVariable('J', c(k,2)).setModelParameter('SimulationMode', mode);
end
t0 = tic; sim(in(1)); s.firstRunSeconds = toc(t0);                       % includes the build of an accelerated target
if strcmp(fast, 'on'), set_param(m, 'FastRestart', 'on'); t0 = tic; sim(in(1)); s.fastRestartSetupSeconds = toc(t0); end
for k = 1:3, sim(in(k)); end
worst = 0; s.raw = zeros(1, n);
for k = 1:n
    t0 = tic; o = sim(in(k)); s.raw(k) = toc(t0);
    y = [o.yout{1}.Values.Data, o.yout{2}.Values.Data];
    assert(size(y, 1) == 501, 'unexpected number of samples');
    worst = max(worst, max(max(abs(y - truth{k})) ./ max(abs(truth{k}))));
end
q = sort(s.raw);
s.largestRelativeError = worst; s.runs = n; s.medianSecondsPerRun = median(q); s.p95SecondsPerRun = q(ceil(0.95*n)); s.meanSecondsPerRun = mean(q);
set_param(m, 'FastRestart', 'off');
% one call for the whole set, as MathWorks recommends for many runs
in2 = in(1:min(n, 200));
if strcmp(fast, 'on'), opt = {'UseFastRestart', 'on'}; else, opt = {}; end
r3 = zeros(1, 3);
for i = 1:3, t0 = tic; o = sim(in2, opt{:}, 'ShowProgress', 'off'); r3(i) = toc(t0); assert(isempty(o(end).ErrorMessage), o(end).ErrorMessage); end
s.batchCallRuns = numel(in2); s.batchCallSecondsPerRun = median(r3) / numel(in2);
set_param(m, 'FastRestart', 'off');
end
