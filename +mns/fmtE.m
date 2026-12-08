function s = fmtE(v, p)
%FMTE  C %.pe formatting (two-digit exponent), as MN_NETLIST_TEXT.
s = sprintf('%.*e', p, v);
end
