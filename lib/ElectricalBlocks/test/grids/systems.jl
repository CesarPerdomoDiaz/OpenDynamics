# Two public test systems, with their published solutions. Everything is in per unit on 100 MVA.

# The system with 14 buses of the IEEE, part of the American grid in 1962. Data and solution from
# the Power Systems Test Case Archive of the University of Washington, a public source, as they
# stand in the file case14.m of the open program MATPOWER. The archive says that its solution was
# never checked with a load flow. It is not exact: at bus 4 it prints 1.019 where its own data
# give 1.0177. So there is a second solution of the same data, `solved`, with all digits, from the
# file test/converter/ppc_testgrids/case14.json of the open program pandapower (BSD licence).
const FOURTEEN = (;
    lines = [1 2 0.01938 0.05917 0.0528 1 0; 1 5 0.05403 0.22304 0.0492 1 0
             2 3 0.04699 0.19797 0.0438 1 0; 2 4 0.05811 0.17632 0.034 1 0
             2 5 0.05695 0.17388 0.0346 1 0; 3 4 0.06701 0.17103 0.0128 1 0
             4 5 0.01335 0.04211 0 1 0; 4 7 0 0.20912 0 0.978 0
             4 9 0 0.55618 0 0.969 0; 5 6 0 0.25202 0 0.932 0
             6 11 0.09498 0.1989 0 1 0; 6 12 0.12291 0.25581 0 1 0
             6 13 0.06615 0.13027 0 1 0; 7 8 0 0.17615 0 1 0
             7 9 0 0.11001 0 1 0; 9 10 0.03181 0.0845 0 1 0
             9 14 0.12711 0.27038 0 1 0; 10 11 0.08205 0.19207 0 1 0
             12 13 0.22092 0.19988 0 1 0; 13 14 0.17093 0.34802 0 1 0],
    loads = [2 0.217 0.127; 3 0.942 0.19; 4 0.478 -0.039; 5 0.076 0.016; 6 0.112 0.075
             9 0.295 0.166; 10 0.09 0.058; 11 0.035 0.018; 12 0.061 0.016
             13 0.135 0.058; 14 0.149 0.05],
    shunts = [9 0 0.19],
    generators = [1 0 1.06 -Inf Inf; 2 0.4 1.045 -0.4 0.5; 3 0 1.01 0 0.4
                  6 0 1.07 -0.06 0.24; 8 0 1.09 -0.06 0.24],
    voltage = [
        1.06, 1.045, 1.01, 1.019, 1.02, 1.07, 1.062, 1.09, 1.056, 1.051, 1.057, 1.055,
        1.05, 1.036],
    angle = [
        0, -4.98, -12.72, -10.33, -8.78, -14.22, -13.37, -13.36, -14.94, -15.1, -14.79,
        -15.07, -15.16, -16.04],
    power = [2.324, 0.4, 0, 0, 0], reactive = [-0.169, 0.424, 0.234, 0.122, 0.174],
    solved = (;
        voltage = [1.06, 1.045, 1.01, 1.0176708536972445, 1.0195138598224718, 1.07,
            1.0615195324936584, 1.09, 1.0559317206396504, 1.0509846250020818,
            1.056906518541522, 1.0551885631973956, 1.050381713629174, 1.0355299458557001],
        angle = [0.0, -4.982589141866732, -12.725099938025291, -10.312901092220422,
            -8.773853898144827, -14.220946463441642, -13.359627365148645, -13.359627365143664,
            -14.938521295007591, -15.097288462840773, -14.790622031074788, -15.07558452016237,
            -15.156276335963279, -16.033644528961993],
        power = [2.3239327235325828, 0.4, 0, 0, 0],
        reactive = [-0.16549300542088282, 0.4355710013352781, 0.25075348495409457,
            0.1273094440460163, 0.1762345136639938]))

# The system with 9 buses and 3 machines, known from P. M. Anderson, A. A. Fouad, Power System
# Control and Stability. Data and solution from the file "WSCC 9 bus.raw" in the tests of the open
# program PowerSimulationsDynamics.jl (BSD licence). The solution has five and four digits.
const NINE = (;
    lines = [5 4 0.01 0.068 0.176 1 0; 6 4 0.017 0.092 0.158 1 0; 7 5 0.032 0.161 0.306 1 0
             9 6 0.039 0.1738 0.358 1 0; 7 8 0.0085 0.0576 0.149 1 0
             8 9 0.0119 0.1008 0.209 1 0; 4 1 0 0.0576 0 1 0; 2 7 0 0.0625 0 1 0
             9 3 0 0.0586 0 1 0],
    loads = [5 1.25 0.5; 6 0.9 0.3; 8 1.0 0.35],
    generators = [1 0.71627 1.04; 2 1.63 1.025; 3 0.85 1.025],
    voltage = [1.04, 1.025, 1.025, 1.02531, 0.99972, 1.01225, 1.02683, 1.01727, 1.03269],
    angle = [0, 9.3507, 5.142, -2.2174, -3.6802, -3.5666, 3.7961, 1.3373, 2.4448],
    power = [0.71627, 1.63, 0.85], reactive = [0.27915, 0.04903, -0.11449])
