function o = closedForm(p)
%CLOSEDFORM  Closed-form results, which do not depend on N.
ZL = p.ZL; Zs = p.Zs;
o.m = mns.metrics(p.QL, p.QC, ZL, Zs);
o.opt = mns.zopt(ZL, Zs, p.QL, p.QC);
o.ceil = mns.ceilingScan(ZL, Zs, p.QL, p.QC);
o.conj = mns.exact(ZL(1), ZL(2), Zs(1), -Zs(2), p.QL, p.QC);
ar = ZL(1) + Zs(1); ai = ZL(2) + Zs(2);
o.direct = 4*ZL(1)*Zs(1)/(ar*ar + ai*ai);
end
