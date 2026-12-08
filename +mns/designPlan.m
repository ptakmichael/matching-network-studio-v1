function T = designPlan(p)
%DESIGNPLAN  The ladder searches of mns.designs, in their order, each with the
%   random-stream state it starts from.
%
%   The searches draw their random starts from one stream, but how many each
%   draws does not depend on any result. So the state each search starts from
%   is known before any runs, and the searches can run at the same time with
%   the starts of a run one after another. T is a struct array with fields
%   N, topo, ntry and st.
Ns = mns.nrange(p.N);
if strcmp(p.topo, 'all'), tl = {'lowpass', 'highpass', 'free'}; else, tl = {p.topo}; end
seed = 12345; if isfield(p, 'seed') && ~isempty(p.seed), seed = p.seed; end
ntry = 30; if isfield(p, 'ntry') && ~isempty(p.ntry), ntry = p.ntry; end
st = mns.rng_new(seed);
T = struct('N', {}, 'topo', {}, 'ntry', {}, 'st', {});
for N = Ns
    for k = 1:numel(tl)
        T(end+1) = struct('N', N, 'topo', tl{k}, 'ntry', ntry, 'st', st); %#ok<AGROW>
        st = advance(st, draws(N, tl{k}, ntry));
    end
end
end

function n = draws(N, topo, ntry)
% draws of mns.ladder: N per start and order for a fixed topology; for the
% free one the two constrained searches that seed it, then 2 N per start and order
if strcmp(topo, 'free')
    n = 2*draws(N, 'lowpass', max(4, round(ntry/6))) + 2*(2*N*ntry);
else
    n = 2*(N*ntry);
end
end

function st = advance(st, n)
% the state of mns.rng_u after n draws
st = mod(st + n*1831565813, 4294967296);
end
