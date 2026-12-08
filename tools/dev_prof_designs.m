p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'ZL', [0.2404 90.56], 'N', '2-4', 'topo', 'all', 'grid', 181);
mns.designs(p, @(varargin) []);
tic; mns.designs(p, @(varargin) []); fprintf('designs %.2f s\n', toc);
tic; mns.closedForm(p); fprintf('closedForm %.2f s\n', toc);
profile on; mns.designs(p, @(varargin) []); profile off;
pi_ = profile('info'); ft = pi_.FunctionTable;
[~, o] = sort([ft.TotalTime], 'descend');
for i = o(1:min(30, end)), fprintf('%8.3f %8d  %s\n', ft(i).TotalTime, ft(i).NumCalls, ft(i).FunctionName); end
for i = o(1:8)
    L = ft(i).ExecutedLines; [~, q] = sort(L(:, 3), 'descend');
    fprintf('-- %s (%s)\n', ft(i).FunctionName, ft(i).FileName);
    for j = q(1:min(6, end))', fprintf('   line %4d  %7.3f s  %d\n', L(j, 1), L(j, 3), L(j, 2)); end
end
