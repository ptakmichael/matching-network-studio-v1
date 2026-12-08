function v = up_max(a, tu, x, y)
% Largest ln R gain riding inductors from angle x up to y (exact.js up_max).
if tu > x && tu < y, v = seg(a, tu, x, tu) + seg(a, tu, tu, y); else, v = seg(a, tu, x, y); end
end
function v = seg(a, tu, p, q)
lw = -log(a - q) + log(a - p);
if 0.5*(p + q) >= tu, v = lw; else, v = -lw - (log(1 + q*q) - log(1 + p*p)); end
end
