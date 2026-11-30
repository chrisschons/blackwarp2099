import proto, math
orig_profile = proto.radius_profile
def profile_knots(t, s_list, total, rng, knob, r0, r1, wobble):
    rs = orig_profile(t, s_list, total, rng, knob, r0, r1, wobble)
    nz = proto.Noise1(rng)
    knots = []
    s = rng.uniform(100, 300)
    while s < total:
        u = s/total
        knots.append((s, rng.uniform(40, 110), rng.uniform(0.15, 0.55) * (0.4 + u)))
        s += rng.uniform(150, 420) * (1.3 - 0.6*u)
    n = len(s_list)
    for i, si in enumerate(s_list):
        m = 1.0 + 0.25 * nz(si/120.0)
        for (ks, kw, ka) in knots:
            m += ka * math.exp(-((si-ks)/kw)**2)
        rs[i] *= m
    return rs
proto.radius_profile = profile_knots
