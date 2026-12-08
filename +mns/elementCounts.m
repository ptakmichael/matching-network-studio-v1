function c = elementCounts(X, kind)
%ELEMENTCOUNTS  Series L, series C, shunt L, shunt C.
c = struct('sL', sum(kind == 1 & X > 0), 'sC', sum(kind == 1 & X <= 0), ...
    'pL', sum(kind ~= 1 & X > 0), 'pC', sum(kind ~= 1 & X <= 0));
end
