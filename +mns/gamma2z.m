function z = gamma2z(gx, gy, Z0)
%GAMMA2Z  Impedance [R X] at reflection coefficient gx + j gy.
dr = 1 - gx; di = -gy; d = dr.*dr + di.*di; nr = 1 + gx; ni = gy;
z = [Z0*(nr.*dr + ni.*di)./d, Z0*(ni.*dr - nr.*di)./d];
end
