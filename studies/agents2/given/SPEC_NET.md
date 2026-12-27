# DC network: specification

A small 380 V DC network with five buses, a rectifier, a battery, a photovoltaic plant and three converters with constant power. All quantities are in SI units.

## Buses, j = 1 … 5

C_j·dv_j/dt = sum of all currents into the bus. C = 2.0, 1.5, 1.2, 1.5, 1.0 mF. All buses start at 380 V.

## Cables

L·di/dt = v_from − v_to − R·i, i starts at 0.

| cable | from bus | to bus | R (Ω) | L (H) |
|---|---|---|---|---|
| 1 | 1 | 2 | 0.04 | 60e-6 |
| 2 | 2 | 3 | 0.05 | 80e-6 |
| 3 | 3 | 4 | 0.06 | 90e-6 |
| 4 | 2 | 5 | 0.05 | 70e-6 |

## Sources: the rectifier feeds bus 1, the battery feeds bus 4

Each is a controlled voltage E behind a filter with resistance Rs and inductance Ls. i is the current delivered to the bus and starts at 0. The voltage follows a droop characteristic with a lag; E starts at V0.

- tau·dE/dt = V0 − Rd·i − E
- Ls·di/dt = E − v_bus − Rs·i

| source | bus | V0 (V) | Rd (Ω) | tau (s) | Rs (Ω) | Ls (H) |
|---|---|---|---|---|---|---|
| rectifier | 1 | 385 | 0.10 | 0.002 | 0.02 | 50e-6 |
| battery | 4 | 385 | 0.20 | 0.004 | 0.03 | 60e-6 |

## Loads and photovoltaics

- Constant-power loads draw the current P/v from their bus whatever its voltage v is. Bus 2: 8 kW, from t = 0.10 s on 16 kW. Bus 4: 6 kW. Bus 5: 5 kW, from t = 0.20 s on 12 kW.
- Bus 3 has a resistor of 60 Ω to the return conductor.
- The photovoltaic plant injects the current Ppv/v into bus 3. Ppv follows its command with a lag of 3 ms (0.003·dPpv/dt = command − Ppv) and starts at 9 kW. The command is 9 kW and from t = 0.30 s on 2 kW.

The run lasts 0.4 s.
