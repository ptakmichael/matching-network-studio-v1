function dev_prof()
R = jsondecode(fileread(fullfile('tests', 'ref', 'reference.json'))); C = R.zopt;
for i = 1:20, c = C(i); mns.zopt(c.ZL', c.Zs', c.QL, c.QC); end
profile on
for i = 1:100, c = C(i); mns.zopt(c.ZL', c.Zs', c.QL, c.QC); end
profile off
p = profile('info'); F = p.FunctionTable;
[~, o] = sort([F.TotalTime], 'descend');
fprintf('%-60s %8s %8s %10s\n', 'function', 'total', 'self', 'calls');
for k = o(1:min(30, end))
    f = F(k); self = f.TotalTime - sum([f.Children.TotalTime]);
    fprintf('%-60s %8.3f %8.3f %10d\n', f.FunctionName, f.TotalTime, self, f.NumCalls);
end
end
