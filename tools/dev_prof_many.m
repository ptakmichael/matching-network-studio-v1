% profile mns.zoptMany on a 91 x 91 Limits grid
n = 181; [gx, gy] = meshgrid(linspace(-1, 1, n)); gx = gx(:); gy = gy(:);
r = hypot(gx, gy); s = r > 0.99995; gx(s) = gx(s)*0.99995./r(s); gy(s) = gy(s)*0.99995./r(s);
ZL = zeros(numel(gx), 2); for i = 1:numel(gx), ZL(i, :) = mns.gamma2z(gx(i), gy(i), 50); end
mns.zoptMany(ZL(1:50, 1), ZL(1:50, 2), [50 0], 50, 200);
tic; mns.zoptMany(ZL(:, 1), ZL(:, 2), [50 0], 50, 200); t = toc;
fprintf('%d loads %.3f s, %.1f us/load\n', numel(gx), t, 1e6*t/numel(gx));
profile on; mns.zoptMany(ZL(:, 1), ZL(:, 2), [50 0], 50, 200); profile off;
p = profile('info'); ft = p.FunctionTable;
[~, o] = sort([ft.TotalTime], 'descend');
for i = o(1:min(25, end)), fprintf('%8.3f %8d  %s\n', ft(i).TotalTime, ft(i).NumCalls, ft(i).FunctionName); end
% lines of the top self time
for i = o(1:9)
    L = ft(i).ExecutedLines; [~, q] = sort(L(:, 3), 'descend');
    fprintf('-- %s\n', ft(i).FunctionName);
    for j = q(1:min(10, end))', fprintf('   line %4d  %7.3f s  %d\n', L(j, 1), L(j, 3), L(j, 2)); end
end
