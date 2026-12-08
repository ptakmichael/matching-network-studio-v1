function d = designOne(p, t)
%DESIGNONE  One search of mns.designPlan: the best ladder of t.N elements and
%   topology t.topo, described for display; [] when there is none.
s = mns.ladder(t.N, p.ZL, p.Zs, p.QL, p.QC, t.topo, t.ntry, t.st);
if isempty(s.X), d = []; return; end
d = mns.describeNet(s, p, t.N, t.topo);
end
