"""Sampled PI controller with output limit and conditional integration."""


class SampledPI:
    def __init__(self, Kp, Ki, Ts, limit, **_):
        self.Kp, self.Ki, self.Ts, self.limit = Kp, Ki, Ts, limit
        self.integral = 0.0
        self.output = 0.0

    def update(self, reference, measurement):
        e = reference - measurement
        v = self.Kp * e + self.integral
        self.output = min(max(v, -self.limit), self.limit)
        if not ((v > self.limit and e > 0) or (v < -self.limit and e < 0)):
            self.integral += self.Ki * self.Ts * e
        return self.output
