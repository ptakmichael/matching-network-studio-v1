function f = fieldAt(p, gx, gy)
%FIELDAT  Efficiencies at one reflection coefficient, for a termination Z_in
%   there. Empty outside the chart. p has ZL, Zs, QL, QC, Z0.
f = [];
if hypot(gx, gy) >= 1, return; end
z = mns.gamma2z(gx, gy, p.Z0);
ar = z(1) + p.Zs(1); ai = z(2) + p.Zs(2);
em = 4*z(1)*p.Zs(1)/(ar*ar + ai*ai);
el = mns.exact(p.ZL(1), p.ZL(2), z(1), z(2), p.QL, p.QC);
if el <= 1e-9, el = NaN; end
if el > 1, el = 1; end
f = struct('z', z, 'eta_loss', el, 'eta_match', em, 'eta_tot', el*em);
end
