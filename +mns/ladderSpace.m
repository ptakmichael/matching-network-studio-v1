function P = ladderSpace(N, topo, first, Zr, Zi, Zs)
%LADDERSPACE  Unconstrained search space of one ladder orientation (mn_ladderspace).
%   Use with mns.spaceUnpack, mns.spacePack and mns.spaceRandom.
switch topo, case 'lowpass', lp = 1; case 'highpass', lp = 0; otherwise, lp = -1; end
kind = repmat(3 - first, 1, N); kind(1:2:end) = first;
sc = [abs(Zs(1)), abs(Zs(2)), reshape([abs(Zr(:)), abs(Zi(:)), sqrt(Zr(:)*Zs(1))].', 1, [])];
sc = sc(sc > 1e-9);
Xlo = min(sc)/30; Xhi = max(sc)*30;
if lp < 0, sgn = ones(1, N); else, sgn = 2*(kind == 1) - 1; if lp == 0, sgn = -sgn; end, end
P = struct('N', N, 'first', first, 'kind', kind, 'Xlo', Xlo, 'Xhi', Xhi, 'lp', lp, 'sgn', sgn);
end
