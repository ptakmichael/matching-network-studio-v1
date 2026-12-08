function v = up_min(a, tu, x, y)
if tu > x && tu < y, v = seg(a, tu, x, tu) + seg(a, tu, tu, y); else, v = seg(a, tu, x, y); end
end
function v = seg(a, tu, p, q)
lw = -log(a - q) + log(a - p);
if 0.5*(p + q) >= tu, v = -lw - (log(1 + q*q) - log(1 + p*p)); else, v = lw; end
end
