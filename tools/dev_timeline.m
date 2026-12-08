function dev_timeline()
t0 = posixtime(datetime('now'));
app = dev_app('', 40);
S = app.WS{1};
for J = {S.Compute, S.GeoJob}
    j = J{1}; L = j.Log - t0;
    fprintf('--- job\n');
    for k = 1:size(L, 1)
        fprintf('%-10s sent %6.2f  delivered %6.2f  handled %6.2f (%.0f ms)\n', j.LogTypes{k}, L(k, 1), L(k, 2), L(k, 3), 1000*(L(k,3)-L(k,2)));
    end
end
end
