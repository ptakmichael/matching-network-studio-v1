function st = rng_new(seed)
%RNG_NEW  Deterministic generator state (mulberry32), as core.js rng(seed).
%   The state is a counter, so draws vectorise. See mns.rng_u, mns.rng_normal.
st = mod(floor(seed), 4294967296);
end
