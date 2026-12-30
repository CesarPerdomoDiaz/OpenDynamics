"""Parameters of the coating line, SI units. See SPEC.md."""
import copy

DEFAULT = {
    "drive1": dict(r=0.10, J=0.15, b=0.05, k=1.2, R=0.8, L=0.008),
    "drive2": dict(r=0.12, J=0.30, b=0.06, k=1.2, R=0.8, L=0.008),
    "drive3": dict(r=0.15, J=0.60, b=0.10, k=1.5, R=0.6, L=0.006),
    "drive4": dict(r=0.12, J=0.30, b=0.06, k=1.2, R=0.8, L=0.008),
    "drive5": dict(r=0.10, J=0.15, b=0.05, k=1.2, R=0.8, L=0.008),
    "speed1": dict(Kp=4.0, Ki=40.0, Ts=0.005, limit=60.0),
    "speed2": dict(Kp=6.0, Ki=50.0, Ts=0.005, limit=60.0),
    "speed3": dict(Kp=8.0, Ki=60.0, Ts=0.005, limit=60.0),
    "speed4": dict(Kp=6.0, Ki=50.0, Ts=0.005, limit=60.0),
    "speed5": dict(Kp=4.0, Ki=40.0, Ts=0.005, limit=60.0),
    "span1": dict(length=1.5, EA=30000.0, sensor=0.05),
    "span2": dict(length=4.0, EA=30000.0, sensor=0.05),
    "span3": dict(length=3.0, EA=30000.0, sensor=0.05),
    "span4": dict(length=1.5, EA=30000.0, sensor=0.05),
    "tension1": dict(setpoint=100.0, Kp=4e-4, Ki=8e-4, Ts=0.02, limit=0.05),
    "tension2": dict(setpoint=60.0, Kp=8e-4, Ki=1.2e-3, Ts=0.02, limit=0.05),
    "tension3": dict(setpoint=90.0, Kp=6e-4, Ki=1.0e-3, Ts=0.02, limit=0.05),
    "tension4": dict(setpoint=120.0, Kp=4e-4, Ki=8e-4, Ts=0.02, limit=0.05),
    "unwinder": dict(tension=80.0),
    "winder": dict(before=110.0, after=140.0, time=9.0),
    "line": dict(speed=2.0, ramp_start=1.0, ramp_end=5.0),
    "run": dict(stop=14.0, step=0.001),
}


def default():
    """A fresh copy of all parameters."""
    return copy.deepcopy(DEFAULT)
