function M = mcMultipliers(seed, N, tol, dist)
%MCMULTIPLIERS  Value multipliers of every element in every draw (N x n), in
%   the order the web edition draws them: draw by draw, element by element.
n = numel(tol); st = mns.rng_new(seed);
if strcmp(dist, 'normal')
    z = mns.rng_normal(st, N*n);
    U = max(-1, min(1, z/3));
else
    U = 2*mns.rng_u(st, N*n) - 1;
end
U = reshape(U, n, N)';
M = max(1 + (tol(:)'/100).*U, 1e-9);
end
