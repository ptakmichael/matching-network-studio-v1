function o = exactOpt(ZL, Zs, QL, QC)
%EXACTOPT  Best termination and best eta_tot for any ladder, by search
%   (port of mn_exact_opt). The closed form mns.zopt supersedes it; it is
%   kept as an independent check.
f = @(p) -totAt(ZL, Zs, QL, QC, exp(p(1)), exp(p(1))*tan(p(2)));
l0 = -atan(QC)*0.999; l1 = atan(QL)*0.999;
best = -Inf; p0 = [];
for i = 0:40
    u = log(Zs(1)) - 2.5 + 5*i/40;
    for j = 0:40
        th = l0 + (l1 - l0)*j/40;
        v = -f([u th]);
        if v > best, best = v; p0 = [u th]; end
    end
end
starts = {p0, [log(ZL(1)), atan(ZL(2)/ZL(1))], [log(Zs(1)), atan(-Zs(2)/Zs(1))]};
Zopt = ZL; eta_tot = totAt(ZL, Zs, QL, QC, ZL(1), ZL(2));
for s = 1:3
    [x, fx] = mns.nm(f, starts{s}, 1e-9, 1e-12, 4000, 4000);
    if -fx > eta_tot
        eta_tot = -fx; R = exp(x(1)); Zopt = [R, R*tan(x(2))];
    end
end
[el, cs] = mns.exact(ZL(1), ZL(2), Zopt(1), Zopt(2), QL, QC);
ar = Zopt(1) + Zs(1); ai = Zopt(2) + Zs(2);
o = struct('eta_tot', eta_tot, 'Zin', Zopt, 'eta_loss', el, ...
    'eta_match', 4*Zopt(1)*Zs(1)/(ar*ar + ai*ai), 'case', cs);
end
function v = totAt(ZL, Zs, QL, QC, r, x)
ar = r + Zs(1); ai = x + Zs(2);
v = mns.exact(ZL(1), ZL(2), r, x, QL, QC)*4*r*Zs(1)/(ar*ar + ai*ai);
end
