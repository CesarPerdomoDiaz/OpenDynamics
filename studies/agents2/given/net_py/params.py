"""Parameters of the DC network, SI units. See SPEC.md."""
import copy

DEFAULT = {
    "bus1": dict(C=2.0e-3, v0=380.0),
    "bus2": dict(C=1.5e-3, v0=380.0),
    "bus3": dict(C=1.2e-3, v0=380.0),
    "bus4": dict(C=1.5e-3, v0=380.0),
    "bus5": dict(C=1.0e-3, v0=380.0),
    "cable1": dict(a="bus1", b="bus2", R=0.04, L=60e-6),
    "cable2": dict(a="bus2", b="bus3", R=0.05, L=80e-6),
    "cable3": dict(a="bus3", b="bus4", R=0.06, L=90e-6),
    "cable4": dict(a="bus2", b="bus5", R=0.05, L=70e-6),
    "rectifier": dict(bus="bus1", V0=385.0, Rd=0.10, tau=2e-3, Rs=0.02, Ls=50e-6),
    "battery": dict(bus="bus4", V0=385.0, Rd=0.20, tau=4e-3, Rs=0.03, Ls=60e-6),
    "load2": dict(bus="bus2", before=8e3, after=16e3, time=0.10),
    "load4": dict(bus="bus4", before=6e3, after=6e3, time=0.0),
    "load5": dict(bus="bus5", before=5e3, after=12e3, time=0.20),
    "heater": dict(bus="bus3", R=60.0),
    "pv": dict(bus="bus3", before=9e3, after=2e3, time=0.30, tau=3e-3),
    "run": dict(stop=0.4, step=1e-5, every=5),
}


def default():
    """A fresh copy of all parameters."""
    return copy.deepcopy(DEFAULT)
