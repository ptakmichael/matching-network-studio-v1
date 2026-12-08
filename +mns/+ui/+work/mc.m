function mc(post, q)
%MC  Background job: Monte Carlo of component tolerance, and the tolerance sweep.
o = q.o;
if isfield(q, 'S') && ~isempty(q.S)
    res = mns.mcSet(q.net, q.S.R, q.S.X, q.Zs, q.QL, q.QC, o); Zr = q.S.R; Zi = q.S.X; scope = 'set';
else
    res = mns.mcSingle(q.net, q.ZL, q.Zs, o); Zr = q.ZL(1); Zi = q.ZL(2); scope = 'single';
end
sw = mns.tolSweep(q.net, Zr, Zi, q.Zs, q.QL, q.QC, o.pct, o.tmax, 61);
post('mc', struct('res', res, 'sw', sw, 'scope', scope));
end
