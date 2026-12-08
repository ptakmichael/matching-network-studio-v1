function d = designSet(S, cfg, method, seeds, progress)
%DESIGNSET  Design one network for a load set (port of mn_robust / design_p5).
%   method: 'nominal', 'worst', 'pct', 'average' or 'yield'. cfg has N, topo,
%   Zs, QL, QC and optionally ntry (20), pct (5), target (0.2), seed (12345).
%   seeds is a cell array of earlier designs used as extra starts. progress,
%   if given, is called with the fraction done.
if nargin < 4, seeds = {}; end
if nargin < 5, progress = []; end
N = cfg.N; topo = cfg.topo; Zs = cfg.Zs; QL = cfg.QL; QC = cfg.QC;
ntry = getf(cfg, 'ntry', 20); pct = getf(cfg, 'pct', 5); target = getf(cfg, 'target', 0.2); seed = getf(cfg, 'seed', 12345);
st = mns.rng_new(seed + numel(method)*7919);
nS = S.n; R = S.R; Xv = S.X; k = floor(pct/100*nS);
[nomL, st] = mns.ladder(N, S.nominal, Zs, QL, QC, topo, ntry, st);
if strcmp(method, 'nominal'), d = finish(nomL.X, nomL.kind, nomL.order, method, cfg, S); return; end

SP = {mns.ladderSpace(N, topo, 1, R, Xv, Zs), mns.ladderSpace(N, topo, 2, R, Xv, Zs)};
switch method
    case 'worst', stages = {20, 100, 500};
    case 'yield', stages = {0.03, 0.01, 0.003};
    case 'average', stages = {1};
    otherwise, stages = {'tail', 'q', 'q'};
end
% starts: the nominal design, best networks at the extreme loads, seeds, random
iExt = extremes(S); corner = cell(1, numel(iExt));
for i = 1:numel(iExt)
    [corner{i}, st] = mns.ladder(N, [R(iExt(i)), Xv(iExt(i))], Zs, QL, QC, topo, max(6, round(ntry/2)), st);
end
seedNets = [{nomL}, corner, seeds(:)'];
seedNets = seedNets(cellfun(@(s) ~isempty(s) && isfield(s, 'X') && ~isempty(s.X), seedNets));
pool = struct('s', {}, 't', {}, 'u', {}, 'p', {});
done = 0; total = 2*(numel(seedNets) + ntry);
for ip = 1:2
    P = SP{ip}; starts = {};
    for q = 1:numel(seedNets)
        u = mns.spacePack(P, seedNets{q}.X, seedNets{q}.kind);
        if ~isempty(u), starts{end+1} = u; end %#ok<AGROW>
    end
    for t = 1:ntry, [starts{end+1}, st] = mns.spaceRandom(P, st); end %#ok<AGROW>
    for q = 1:numel(starts)
        u0 = starts{q}; u = u0;
        [s0, t0] = scoreOf(P, u0);
        for g = 1:numel(stages)
            stg = stages{g};
            u = mns.nm(@(x) objective(P, stg, x), u, 1e-8, 1e-11, 2500, 2500);
        end
        [s1, t1] = scoreOf(P, u);
        if s1 > s0 + 1e-12 || (abs(s1 - s0) <= 1e-12 && t1 >= t0)
            pool(end+1) = struct('s', s1, 't', t1, 'u', u, 'p', ip); %#ok<AGROW>
        else
            pool(end+1) = struct('s', s0, 't', t0, 'u', u0, 'p', ip); %#ok<AGROW>
        end
        done = done + 1;
        if ~isempty(progress) && mod(done, 8) == 0, progress(done/total); end
    end
end
[~, o] = sortrows([-[pool.s]', -[pool.t]']);     % stable, as Array.prototype.sort
pool = pool(o);
best = pool(1);
% Different networks can score identically at every load. Keep the lowest peak
% reactance: the choice then does not depend on the seed, and the parts are larger.
bx = peak(best);
for q = 1:numel(pool)
    c = pool(q);
    if abs(c.s - pool(1).s) > 1e-9 || abs(c.t - pool(1).t) > 1e-7, continue; end
    x = peak(c);
    if x < bx, bx = x; best = c; end
end

% second step of design_p5: the highest mean within 0.1 points of the best score
if strcmp(method, 'pct')
    thr = best.s - 0.001;
    top = struct('s', NaN, 't', -Inf, 'u', [], 'p', 0, 'xm', Inf);
    for ip = 1:2
        P = SP{ip};
        cand = pool([pool.p] == ip); cand = cand(1:min(5, end));
        pen = @(x) penalty(P, x, thr);
        for q = 1:numel(cand)
            % restarted, since the penalty has a corner exactly at the threshold
            u1 = cand(q).u;
            for r = 1:4
                u1 = mns.nm(pen, u1, 1e-8, 1e-11, 3000, 3000);
                [s, t] = scoreOf(P, u1); top = consider(top, s, t, u1, P, ip, thr);
            end
            [s, t] = scoreOf(P, cand(q).u); top = consider(top, s, t, cand(q).u, P, ip, thr);
        end
    end
    if ~isempty(top.u), best = top; end
end
P = SP{best.p};
[Xp, kp] = mns.pruneSet(mns.spaceUnpack(P, best.u), P.kind, R, Xv, Zs, QL, QC);
if P.first == 1, ord = 'series-first'; else, ord = 'shunt-first'; end
d = finish(Xp, kp, ord, method, cfg, S);

    function x_ = peak(c_), x_ = max(abs(mns.spaceUnpack(SP{c_.p}, c_.u))); end

    % Nested functions share any variable name with designSet itself, so
    % their locals carry a trailing underscore.
    % true score, higher is better, with the mean as tie-break
    function [sc_, mn_] = scoreOf(P_, u_)
        X_ = mns.spaceUnpack(P_, u_);
        if ~all(isfinite(X_)), sc_ = -Inf; mn_ = -Inf; return; end
        e_ = mns.etaMany(X_, P_.kind, R, Xv, Zs, QL, QC);
        mn_ = sum(e_)/nS;
        switch method
            case 'average', sc_ = mn_;
            case 'yield', sc_ = sum(e_ >= target)/nS;
            case 'worst', sc_ = min(e_);
            otherwise, e_ = sort(e_); sc_ = e_(k+1);
        end
    end
    % the smooth forms only steer the search
    function f_ = objective(P_, stg_, u_)
        X_ = mns.spaceUnpack(P_, u_);
        if ~all(isfinite(X_)), f_ = 1e3; return; end
        e_ = mns.etaMany(X_, P_.kind, R, Xv, Zs, QL, QC);
        switch method
            case 'worst', m_ = min(e_); f_ = -(m_ - log(sum(exp(-stg_*(e_ - m_))))/stg_);
            case 'average', f_ = -sum(e_)/nS;
            case 'yield', f_ = -sum(1./(1 + exp(-(e_ - target)/stg_)))/nS;
            otherwise
                e_ = sort(e_);
                if strcmp(stg_, 'q'), f_ = -e_(k+1); else, f_ = -sum(e_(1:k+1))/(k + 1); end
        end
    end
    function f_ = penalty(P_, u_, thr_)
        [q_, m_] = scoreOf(P_, u_);
        f_ = -(m_ - 10*max(0, thr_ - q_));
    end
end

function top = consider(top, s, t, u, P, ip, thr)
% equal scores happen: the two element orders can be equivalent. The lower peak
% reactance is kept so the result does not depend on the random seed.
if s < thr, return; end
xm = max(abs(mns.spaceUnpack(P, u)));
if t > top.t + 1e-6 || (abs(t - top.t) <= 1e-6 && xm < top.xm)
    top = struct('s', s, 't', t, 'u', u, 'p', ip, 'xm', xm);
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end
end

function i = extremes(S)
[~, a] = min(S.R); [~, b] = max(S.R); [~, c] = min(S.X); [~, d] = max(S.X);
i = unique([a, b, c, d], 'stable');
end

function d = finish(X, kind, order, method, cfg, S)
pct = getf(cfg, 'pct', 5); target = getf(cfg, 'target', 0.2);
m = mns.scoreSet(X, kind, S, cfg.Zs, cfg.QL, cfg.QC, pct, target);
nom = mns.gainq(X, kind, S.nominal, cfg.Zs, cfg.QL, cfg.QC);
NAME = struct('nominal', 'Nominal', 'worst', 'Worst case', 'pct', 'Percentile', 'average', 'Average', 'yield', 'Yield');
if strcmp(method, 'pct'), mname = sprintf('%sth percentile', mns.jsnum(pct)); else, mname = NAME.(method); end
d = struct('X', X, 'kind', kind, 'Rser', mns.esr(X, cfg.QL, cfg.QC), 'order', order, ...
    'desc', mns.describe(X, kind), 'method', method, 'method_name', mname, 'score', m, ...
    'eta_tot', nom.eta_tot, 'eta_loss', nom.eta_loss, 'eta_match', nom.eta_match, 'Zin', nom.Zin, 'ZL', S.nominal);
end
