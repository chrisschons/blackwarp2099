import proto, functools, math, numpy as np

def root3(rng, steps=90, kink_p=0.10, wander=0.03, wander_grow=1.2, persist=0.75, bias=0.08,
          kink=(0.12,0.35), dive=0.7, reach=(1100, 2000)):
    """Kinkier grown root; near the play layer the xy step shrinks (`dive`), so the tube turns
    toward the camera and its rings stack."""
    end_depth, knob = proto.end_depth_for(rng)
    a0 = rng.uniform(0, math.tau)
    start = np.array([math.cos(a0), math.sin(a0)]) * rng.uniform(60, 250)
    heading = a0 + rng.gauss(0, 0.25)
    reach = rng.uniform(*reach); step = reach/steps
    dv = dive * rng.uniform(0.3, 1.0)
    xy = start.copy(); turn = 0.0; pts2=[xy.copy()]
    for i in range(steps):
        t=i/steps
        turn = turn*persist + rng.gauss(0, wander*(1+wander_grow*t))
        if rng.random() < kink_p*(0.5+t):
            turn += rng.choice([-1,1])*rng.uniform(*kink)
        heading += turn
        out = math.atan2(xy[1], xy[0]); diff=(out-heading+math.pi)%math.tau-math.pi
        heading += diff*bias
        sm = max(0.0, (t-0.7)/0.3); sm = sm*sm*(3-2*sm)
        xy = xy + np.array([math.cos(heading), math.sin(heading)])*step*(1-dv*sm); pts2.append(xy.copy())
    for _ in range(2):
        q=[pts2[0]]
        for p,r in zip(pts2[:-1],pts2[1:]): q+=[p*.75+r*.25,p*.25+r*.75]
        q.append(pts2[-1]); pts2=q
    n=len(pts2)
    pts=[np.array([p[0],p[1],proto.depth_sched(i/(n-1),end_depth)]) for i,p in enumerate(pts2)]
    rf=rng.uniform(60,140)
    return dict(pts=pts,r0=rf*0.25,r1=rf,knob=knob,anchor=proto.anchor_for(rng),hue=rng.random(),wobble=0.2)

if __name__ == "__main__":
    surfs=[]
    for seed in (3,11):
        for name,var in [("blobs: mild (0.05 -> 0.35)",(0.05,0.35)),("blobs: strong (0.1 -> 0.75)",(0.10,0.75))]:
            surfs.append(proto.render(root3, seed, spacing=30, shape_var=var, label=f"{name}  seed {seed}"))
    proto.sheet(surfs,2,"out/shapes.png")
