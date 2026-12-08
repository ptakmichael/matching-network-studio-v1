function S = mcSensitivity(net, M, y)
%MCSENSITIVITY  Correlation of each element's value multiplier with efficiency.
%   The multipliers are kept in single precision, as the web edition does.
names = mns.refdes(net.X, net.kind); M = double(single(M));
y = y(:); dy = y - sum(y)/numel(y); sy = sum(dy.^2);
S = struct('name', names, 'r', 0);
for k = 1:numel(names)
    a = M(:, k) - sum(M(:, k))/size(M, 1);
    sx = sum(a.^2); sxy = sum(a.*dy);
    if sx > 0 && sy > 0, S(k).r = sxy/sqrt(sx*sy); end
end
end
