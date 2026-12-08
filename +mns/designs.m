function out = designs(p, onOne, isCancelled)
%DESIGNS  Every ladder for the requested element counts and topologies.
%   onOne(d, frac) is called after each design; isCancelled() may stop the run.
%   One random stream is shared by every search, as in the web edition.
if nargin < 2, onOne = []; end
if nargin < 3, isCancelled = []; end
Ns = mns.nrange(p.N);
if strcmp(p.topo, 'all'), tl = {'lowpass', 'highpass', 'free'}; else, tl = {p.topo}; end
seed = 12345; if isfield(p, 'seed') && ~isempty(p.seed), seed = p.seed; end
ntry = 30; if isfield(p, 'ntry') && ~isempty(p.ntry), ntry = p.ntry; end
st = mns.rng_new(seed); out = {}; done = 0; tot = numel(Ns)*numel(tl);
for N = Ns
    for k = 1:numel(tl)
        if ~isempty(isCancelled) && isCancelled(), out = [out{:}]; return; end
        [s, st] = mns.ladder(N, p.ZL, p.Zs, p.QL, p.QC, tl{k}, ntry, st);
        done = done + 1;
        if ~isempty(s.X)
            d = mns.describeNet(s, p, N, tl{k});
            out{end+1} = d; %#ok<AGROW>
            if ~isempty(onOne), onOne(d, done/tot); end
        end
    end
end
out = [out{:}];
if isempty(out), out = struct([]); end
end
