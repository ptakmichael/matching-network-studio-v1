function c = comps(X, kind, Rser, f0)
%COMPS  Component values at f0 (same convention as mn_comps). Struct array.
w = 2*pi*f0; names = mns.refdes(X, kind);
c = struct('ref', {}, 'type', {}, 'place', {}, 'value', {}, 'unit', {}, 'X', {}, 'Rser', {}, 'Q', {});
for k = 1:numel(X)
    x = X(k); isL = x > 0;
    if kind(k) == 1, pl = 'Series'; else, pl = 'Shunt'; end
    if isL, ty = 'L'; v = x/w; u = 'H'; else, ty = 'C'; v = 1/(w*abs(x)); u = 'F'; end
    c(k) = struct('ref', names{k}, 'type', ty, 'place', pl, 'value', v, 'unit', u, ...
        'X', x, 'Rser', Rser(k), 'Q', abs(x)/max(Rser(k), 1e-300));
end
end
