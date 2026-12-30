function simulink_motor(m, supply, stop, times)
% The DC motor built from standard Simulink blocks, with R and J as tunable variables.
new_system(m);
assignin('base', 'R', 2); assignin('base', 'J', 0.01);
b = @(lib, name, varargin) add_block(['simulink/' lib], [m '/' name], varargin{:});
if strcmp(supply, 'pulse')
    b('Sources/Pulse Generator', 'V', 'PulseType', 'Time based', 'Amplitude', '12', 'Period', '1', 'PulseWidth', '50', 'PhaseDelay', '0');
else
    b('Sources/Constant', 'V', 'Value', '12');
end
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
set_param(m, 'StopTime', stop, 'SolverType', 'Variable-step', 'Solver', 'ode45', 'RelTol', '1e-6', 'AbsTol', '1e-8', 'OutputOption', 'SpecifiedOutputTimes', 'OutputTimes', times, ...
    'SaveOutput', 'on', 'SaveFormat', 'Dataset', 'SaveTime', 'on', 'SignalLogging', 'off', 'ReturnWorkspaceOutputs', 'on', 'LimitDataPoints', 'off');
save_system(m);
end
