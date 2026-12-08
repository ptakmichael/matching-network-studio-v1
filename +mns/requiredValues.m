function r = requiredValues(S, Zs, QL, QC, f0, ref)
%REQUIREDVALUES  Two-element perfect match of each state to conj(Zs), for the
%   required-value plot. Same structure as ref when that is a two-element
%   network. Returns [] when the nominal state has no exact section.
if nargin < 6, ref = []; end
w = 2*pi*f0; tgt = [Zs(1), -Zs(2)];
nom = [];
if ~isempty(ref), nom = mns.lsection(S.nominal, tgt, QL, QC, mns.lsig(ref.X, ref.kind)); end
if isempty(nom), nom = mns.lsection(S.nominal, tgt, QL, QC); end
r = [];
if isempty(nom), return; end
want = mns.lsig(nom.X, nom.kind);
a = nan(S.n, 1); b = a; skipped = 0;
val = @(x) (x > 0).*x/w + (x <= 0)./(w*abs(x));
for i = 1:S.n
    s = mns.lsection([S.R(i), S.X(i)], tgt, QL, QC, want);
    if isempty(s), skipped = skipped + 1; continue; end
    a(i) = val(s.X(1)); b(i) = val(s.X(2));
end
lab = cell(1, 2); units = cell(1, 2);
for q = 1:2
    if nom.kind(q) == 1, pl = 'Series'; else, pl = 'Shunt'; end
    if nom.X(q) > 0, ty = 'L'; units{q} = 'H'; else, ty = 'C'; units{q} = 'F'; end
    lab{q} = [pl ' ' ty];
end
r = struct('a', a, 'b', b, 'nominal', [val(nom.X(1)), val(nom.X(2))], 'labels', {lab}, 'units', {units}, 'skipped', skipped);
end
