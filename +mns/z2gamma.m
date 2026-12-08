function g = z2gamma(zr, zi, Z0)
%Z2GAMMA  Reflection coefficient [gx gy] of impedance zr + j zi. Vectorised:
%   with column inputs, g has two columns.
nr = zr - Z0; ni = zi; dr = zr + Z0; di = zi; d = dr.*dr + di.*di;
g = [(nr.*dr + ni.*di)./d, (ni.*dr - nr.*di)./d];
end
