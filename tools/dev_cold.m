function dev_cold(where)
% cold and warm cost of the Single load solve, on the pool or the client
app = struct(); %#ok<NASGU>
p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'ZL', [0.2404 90.56], 'N', '2-4', 'topo', 'all', 'grid', 181);
post = @(varargin) [];
f = @() mns.ui.work.solve(post, p);
g = @() mns.ui.work.geo(post, p);
for k = 1:3
    t = tic;
    if strcmp(where, 'pool')
        F = parfeval(backgroundPool, f, 0); G = parfeval(backgroundPool, g, 0); wait(F); tf = toc(t); wait(G); tg = toc(t);
        if ~isempty(F.Error), disp(F.Error.message); end
        if ~isempty(G.Error), disp(G.Error.message); end
    else
        f(); tf = toc(t); g(); tg = toc(t) - tf;
    end
    fprintf('%s run %d: solve %.2f s, geo %.2f s\n', where, k, tf, tg);
end
end
