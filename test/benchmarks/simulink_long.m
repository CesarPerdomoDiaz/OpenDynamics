function simulink_long(root)
% One long run: the motor of engine.jl under a square-wave voltage for 2,000 s, 4,000 switches, 20,001 samples.
% Here integration dominates rather than the overhead of each sim call.
%   matlab -batch "addpath('benchmarks'); simulink_long(pwd)"
out = fullfile(root, 'benchmarks', 'results');
work = tempname; mkdir(work); old = cd(work); done = onCleanup(@() cd(old));
Simulink.fileGenControl('set', 'CacheFolder', work, 'CodeGenFolder', work);
load_system('simulink'); m = 'motorlong'; simulink_motor(m, 'pulse', '2000', '0:0.1:2000');
A = [-2/0.1, -0.1/0.1; 0.1/0.01, -0.01/0.01]; xs = -(A \ [12/0.1; 0]); E = expm(0.1*A); z = [0; 0]; y = zeros(20001, 2);
for i = 1:20000
    s = xs * (mod(i-1, 10) < 5); z = E*(z - s) + s; y(i+1, :) = z';
end
r = struct('release', version('-release'), 'simulatedSeconds', 2000, 'samples', 20001);
for mode = {'normal', 'accelerator', 'rapid'}
    try
        in = Simulink.SimulationInput(m); in = in.setModelParameter('SimulationMode', mode{1});
        t0 = tic; o = sim(in); q = struct('firstRunSeconds', toc(t0));
        v = [o.yout{1}.Values.Data, o.yout{2}.Values.Data];
        q.largestRelativeError = max(max(abs(v - y)) ./ max(abs(y)));
        if ~strcmp(mode{1}, 'rapid'), set_param(m, 'SimulationMode', mode{1}, 'FastRestart', 'on'); sim(in); end
        q.fastRestart = ~strcmp(mode{1}, 'rapid');
        q.raw = zeros(1, 30);
        for k = 1:30, t0 = tic; o = sim(in); q.raw(k) = toc(t0); end %#ok<NASGU>
        q.medianSeconds = median(q.raw); s = sort(q.raw); q.p95Seconds = s(29);
        set_param(m, 'FastRestart', 'off');
    catch e
        q = struct('failed', true, 'message', e.message, 'causes', {causes(e)});
        try, set_param(m, 'FastRestart', 'off'); catch, end
    end
    r.(mode{1}) = q;
    disp(mode{1}); disp(q);
    if isfield(q, 'causes'), fprintf('  cause: %s\n', q.causes{:}); end
end
f = fopen(fullfile(out, 'simulink-long.json'), 'w'); fwrite(f, jsonencode(r, 'PrettyPrint', true)); fclose(f);
end

function c = causes(e)
c = {};
for k = 1:numel(e.cause), c = [c, {regexprep(e.cause{k}.message, '<[^>]*>', '')}, causes(e.cause{k})]; end %#ok<AGROW>
end
