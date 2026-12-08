function [z, st] = rng_normal(st, n)
%RNG_NORMAL  n standard normal draws, as core.js rng().normal (two uniforms each).
[u, st] = mns.rng_u(st, 2*n);
u1 = u(1:2:end); u2 = u(2:2:end);
z = sqrt(-2*log(1 - u1)).*cos(2*pi*u2);
end
