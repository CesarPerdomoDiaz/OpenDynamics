# Building models

## Machines, three-phase networks and vehicles

Wires have the colour of what they carry: dark for signals, **blue** for three-phase, **green** for shafts, orange for the DC bus, violet for circuits. Blue and green wires have no direction. Join as many terminals as you like.

- **Shaft:** parts on one green wire turn together, and their inertias add up. A **Gear** joins shafts of different speed.
- **Three-phase:** a network needs a **Three-Phase Grid** or an **Inverter**. At the far end of a line or transformer, a **Capacitor Bank** or a resistive load has to hold the voltage. The program tells you if it is missing.
- **Signs:** a machine counts power into itself, so a generator shows negative power. Driven faster than its field, an induction machine generates.
- **Motor control:** Inverter, machine and **Field-Oriented Controller** show currents and voltages. For minutes of driving, the **Electric Drive** block is one part with a loss formula and runs much faster. Choose the solver Rodas5P for models with a traction battery.

The blocks under *Electrical library* describe the phases one by one, with every pulse of an inverter. They have a [chapter of their own](electricalLibrary.md).

Start from an example under `machines` or `vehicle`. *Wind turbine with an induction generator*, *Electric car on the urban cycle* and *Full acceleration with a permanent-magnet motor* show most of it.

## Your own data

Select a **Data Profile**, **Load** or **Generator** and import a CSV with a time column and a value column. Lines starting with `#` describe it:

```
# unit: kW
# kind: power
# timezone: UTC
utc_timestamp,load
2026-01-01T00:00:00Z,1.2
```

`kind: cumulative` is for meter readings in kWh. Meter resets, repeated timestamps and missing values are reported, not repaired silently.

To cut a load profile out of the [Open Power System Data household package](https://data.open-power-system-data.org/household_data/2020-04-15/), download one of its CSV files yourself and run:

```powershell
.\bin\opendynamics.cmd opsd household_data_15min_singleindex.csv load.csv --column DE_KN_residential1_grid_import --from 2016-06-01 --days 7
```

The new file carries the attribution its licence asks for. Keep those lines if you share it.
