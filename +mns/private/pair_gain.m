function v = pair_gain(a, c, tu, td, x, y)
v = up_max(a, tu, x, y) + dn_max(c, td, x, y);
end
