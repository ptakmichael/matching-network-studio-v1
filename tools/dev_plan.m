% the plan's stream states against a sequential run of mns.ladder
for c = {{'2-4', 'all', 30}, {'1-5', 'all', 30}, {'3', 'free', 12}, {'2-3', 'highpass', 7}}
    p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'ZL', [0.2404 90.56], 'N', c{1}{1}, 'topo', c{1}{2}, 'ntry', c{1}{3});
    T = mns.designPlan(p); st = mns.rng_new(12345); ok = true;
    for i = 1:numel(T)
        ok = ok && T(i).st == st;
        [~, st] = mns.ladder(T(i).N, p.ZL, p.Zs, p.QL, p.QC, T(i).topo, T(i).ntry, st);
    end
    fprintf('%s %s ntry %d: %d searches, states match %d\n', c{1}{1}, c{1}{2}, c{1}{3}, numel(T), ok);
end
