p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'ZL', [0.2404 90.56], 'N', '2-4', 'topo', 'all', 'grid', 181);
T = mns.designPlan(p); t = T(8);    % N 4 highpass
bp = backgroundPool;
for k = 1:3, tic; mns.designOne(p, t); fprintf('client: %.2f s\n', toc); end
for k = 1:3, tic; F = parfeval(bp, @mns.designOne, 1, p, t); wait(F); fprintf('one worker: %.2f s\n', toc); end
for k = 1:2, tic; for j = 1:6, G(j) = parfeval(bp, @mns.designOne, 1, p, t); end, wait(G); fprintf('six workers at once: %.2f s\n', toc); end
for k = 1:2, tic; for j = 1:3, G3(j) = parfeval(bp, @mns.designOne, 1, p, t); end, wait(G3); fprintf('three workers at once: %.2f s\n', toc); end
