function [u, st] = rng_u(st, n)
%RNG_U  Next n uniform draws in [0,1) of mulberry32, identical to core.js rng.
%   [u, st] = mns.rng_u(st, n) returns a 1-by-n row and the advanced state.
if nargin < 2, n = 1; end
T = 4294967296;
a = mod(st + (1:n)*1831565813, T);          % 0x6D2B79F5
st = a(end);
t = imul(bx(a, sr(a, 15)), bo(a, 1));
t = bx(t, mod(t + imul(bx(t, sr(t, 7)), bo(t, 61)), T));
u = bx(t, sr(t, 14))/T;
end
function r = sr(a, k), r = floor(a/2^k); end
function r = bx(a, b), r = double(bitxor(uint32(a), uint32(b))); end
function r = bo(a, b), r = double(bitor(uint32(a), uint32(b))); end
function r = imul(a, b)
% low 32 bits of a*b, exact in doubles
ah = floor(a/65536); al = a - ah*65536;
r = mod(mod(ah.*b, 65536)*65536 + al.*b, 4294967296);
end
