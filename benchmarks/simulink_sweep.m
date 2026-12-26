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
t0 = tic; build('motorbench'); r.buildModelSeconds = toc(t0);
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
% without Fast Restart every run initialises the model again, so fewer runs are timed and the count is recorded
if strcmp(fast, 'off'), n = 50; end
in = repmat(Simulink.SimulationInput(m), 1, n);
for k = 1:n
    in(k) = in(k).setVariable('R', c(k,1)).setVariable('J', c(k,2)).setModelParameter('SimulationMode', mode);
end
t0 = tic; o = sim(in(1)); s.firstRunSeconds = toc(t0);                       % includes the build of an accelerated target
if strcmp(fast, 'on'), set_param(m, 'FastRestart', 'on'); t0 = tic; sim(in(1)); s.fastRestartSetupSeconds = toc(t0); end
worst = 0; steps = zeros(1, n);
for k = 1:n
    o = sim(in(k)); y = [o.yout{1}.Values.Data, o.yout{2}.Values.Data];
    assert(size(y, 1) == 501, 'unexpected number of samples');
    worst = max(worst, max(max(abs(y - truth{k})) ./ max(abs(truth{k}))));
end
s.largestRelativeError = worst; s.runsPerBatch = n;
reps = 5; s.raw = zeros(1, reps);
for i = 1:reps
    t0 = tic; for k = 1:n, o = sim(in(k)); end; s.raw(i) = toc(t0); %#ok<NASGU>
end
s.medianSeconds = median(s.raw); s.secondsPerRun = s.medianSeconds / n;
set_param(m, 'FastRestart', 'off');
end

function build(m)
new_system(m); w = get_param(m, 'ModelWorkspace'); %#ok<NASGU>
assignin('base', 'R', 2); assignin('base', 'J', 0.01);
b = @(lib, name, varargin) add_block(['simulink/' lib], [m '/' name], varargin{:});
b('Sources/Constant', 'V', 'Value', '12');
b('Math Operations/Sum', 'S1', 'Inputs', '+--');
b('Math Operations/Gain', 'invL', 'Gain', '1/0.1');
b('Continuous/Integrator', 'i');
b('Math Operations/Gain', 'Ri', 'Gain', 'R');
b('Math Operations/Gain', 'ke', 'Gain', '0.1');
b('Math Operations/Gain', 'kt', 'Gain', '0.1');
b('Math Operations/Sum', 'S2', 'Inputs', '+-');
b('Math Operations/Gain', 'invJ', 'Gain', '1/J');
b('Continuous/Integrator', 'w');
b('Math Operations/Gain', 'bw', 'Gain', '0.01');
b('Sinks/Out1', 'iout'); b('Sinks/Out1', 'wout');
wires = {'V/1','S1/1'; 'Ri/1','S1/2'; 'ke/1','S1/3'; 'S1/1','invL/1'; 'invL/1','i/1'; 'i/1','Ri/1'; 'i/1','kt/1'; 'kt/1','S2/1'; 'bw/1','S2/2'; 'S2/1','invJ/1'; 'invJ/1','w/1'; 'w/1','ke/1'; 'w/1','bw/1'; 'i/1','iout/1'; 'w/1','wout/1'};
for k = 1:size(wires, 1), add_line(m, wires{k, 1}, wires{k, 2}); end
set_param(m, 'StopTime', '5', 'SolverType', 'Variable-step', 'Solver', 'ode45', 'RelTol', '1e-6', 'AbsTol', '1e-8', 'OutputOption', 'SpecifiedOutputTimes', 'OutputTimes', '0:0.01:5', ...
    'SaveOutput', 'on', 'SaveFormat', 'Dataset', 'SaveTime', 'on', 'SignalLogging', 'off', 'ReturnWorkspaceOutputs', 'on', 'LimitDataPoints', 'off');
save_system(m);
end
