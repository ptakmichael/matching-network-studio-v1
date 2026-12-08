function dev_prof_zopt()
Zs = [50 0]; QL = 50; QC = 1000; Z0 = 50;
rng(1); n = 400; G = (rand(n, 2)*2 - 1)*0.95; G = G(hypot(G(:,1), G(:,2)) < 0.99, :);
Z = mns.gamma2z(G(:,1), G(:,2), Z0);
for i = 1:20, mns.zopt(Z(i,:), Zs, QL, QC); end
tic; nc = 0; for i = 1:size(Z,1), o = mns.zopt(Z(i,:), Zs, QL, QC); end; t = toc;
fprintf('zopt %.3f ms per load over %d loads\n', 1000*t/size(Z,1), size(Z,1));
tic; for i = 1:size(Z,1)*60, mns.exact(Z(1,1), Z(1,2), 30, 10, QL, QC); end; fprintf('exact %.1f us per call\n', 1e6*toc/(size(Z,1)*60));
profile on; for i = 1:size(Z,1), mns.zopt(Z(i,:), Zs, QL, QC); end; profile off;
s = profile('info'); F = s.FunctionTable; [~, o] = sort([F.TotalTime], 'descend');
for i = o(1:25), fprintf('%8.1f ms %8.1f self %8d  %s\n', 1000*F(i).TotalTime, 1000*(F(i).TotalTime - sum([F(i).Children.TotalTime])), F(i).NumCalls, F(i).FunctionName); end
end
