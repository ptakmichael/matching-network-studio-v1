function k = kindOf(o, ZL)
%KINDOF  Structure of the optimal network, as drawn on the Limits map.
%   0 No network, 1 Inductors only, 2 Capacitors only, 3 Constant-angle ride,
%   4 Extension. o is the result of mns.zopt for the load ZL.
t0 = ZL(2)/ZL(1); t1 = o.Zin(2)/o.Zin(1);
if abs(o.Zin(1) - ZL(1)) <= 1e-9*ZL(1) && abs(t1 - t0) <= 1e-9*(1 + abs(t0)), k = 0;
elseif strcmp(o.case, 'single type'), if t1 > t0, k = 1; else, k = 2; end
elseif strcmp(o.case, 'pairs') || contains(o.case, 'ride'), k = 3;
else, k = 4; end
end
