function dev_bench_field()
p = struct('ZL', [0.2404 90.56], 'Zs', [50 0], 'QL', 50, 'QC', 1000, 'Z0', 50);
for n = [61 121 181 241]
    tic; f = mns.fieldGrid(p, -1.03, 1.03, -1.03, 1.03, n); fprintf('fieldGrid %d: %.2f s\n', n, toc);
end
tic; f = mns.fieldGrid(p, -0.2, 0.1, 0.4, 0.7, 181); fprintf('fieldGrid zoomed 181: %.2f s\n', toc);
disp(fieldnames(f)');
end
