function [X, kind] = pruneSet(X, kind, Zr, Zi, Zs, QL, QC)
%PRUNESET  Remove an element only if nothing changes at any load; then merge.
tol = 1e-7;
e0 = mns.etaMany(X, kind, Zr, Zi, Zs, QL, QC);
same = @(A, B) all(abs(mns.etaMany(A, B, Zr, Zi, Zs, QL, QC) - e0) < tol);
changed = true;
while changed && numel(X) > 1
    changed = false;
    for k = 1:numel(X)
        keep = true(1, numel(X)); keep(k) = false;
        if same(X(keep), kind(keep)), X = X(keep); kind = kind(keep); changed = true; break; end
    end
end
[Xm, km] = mns.mergeSame(X, kind, QL, QC);
if numel(Xm) ~= numel(X) && same(Xm, km), X = Xm; kind = km; end
end
