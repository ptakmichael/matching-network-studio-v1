S0 = mns.rangeSet(0.17, 0.29, 82, 96, 15, 15);
S = struct('R', S0.R, 'X', S0.X, 'n', S0.n, 'nominal', [0.23 89]);
cfg = struct('N', 2, 'topo', 'free', 'Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'ntry', 20, 'pct', 5, 'target', 0.2, 'Z0', 50);
out = {};
for m = {'nominal', 'pct', 'worst', 'average'}
    d = mns.designSet(S, cfg, m{1}, out); out{end+1} = d;
    fprintf('%s %s %s %.15g %.15g\n', m{1}, mat2str(d.X, 17), mat2str(d.kind), d.score.pk, d.score.mean);
end
d = mns.designSet(S, cfg, 'pct', {});
fprintf('pct-noseed %s %s %.15g %.15g\n', mat2str(d.X, 17), mat2str(d.kind), d.score.pk, d.score.mean);
