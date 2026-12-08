function v = dn_min(c, td, x, y)
if td > x && td < y, v = seg(c, td, x, td) + seg(c, td, td, y); else, v = seg(c, td, x, y); end
end
function v = seg(c, td, p, q)
lw = log(c + q) - log(c + p);
if 0.5*(p + q) <= td, v = -lw + (log(1 + q*q) - log(1 + p*p)); else, v = lw; end
end
