function [x, fx, evals] = nm(fun, x0, tolX, tolF, maxEval, maxIter)
%NM  Nelder-Mead, step for step as MATLAB fminsearch, without its overhead.
%   Same initial simplex (5 % per coordinate, 0.00025 for a zero entry), the
%   same coefficients and the same stopping test. fun takes a column vector.
%   Returns the best point as a column.
x0 = x0(:); n = numel(x0);
if nargin < 3 || isempty(tolX), tolX = 1e-4; end
if nargin < 4 || isempty(tolF), tolF = 1e-4; end
if nargin < 5 || isempty(maxEval), maxEval = 200*n; end
if nargin < 6 || isempty(maxIter), maxIter = 200*n; end
v = repmat(x0, 1, n+1); fv = zeros(1, n+1);
fv(1) = fun(x0);
for j = 1:n
    y = x0;
    if y(j) ~= 0, y(j) = 1.05*y(j); else, y(j) = 0.00025; end
    v(:, j+1) = y; fv(j+1) = fun(y);
end
evals = n + 1; iter = 1;
[fv, idx] = sort(fv); v = v(:, idx);
while evals < maxEval && iter < maxIter
    if max(abs(fv(1) - fv(2:end))) <= max(tolF, 10*eps(fv(1))) && ...
            max(max(abs(v(:, 2:end) - v(:, 1)))) <= max(tolX, 10*eps(max(v(:, 1))))
        break;
    end
    xbar = sum(v(:, 1:n)/n, 2);       % as nm.js: sum of v/n, term by term
    w = v(:, n+1);
    xr = 2*xbar - w;
    fxr = fun(xr); evals = evals + 1;
    shrink = false;
    if fxr < fv(1)
        xe = 3*xbar - 2*w;
        fxe = fun(xe); evals = evals + 1;
        if fxe < fxr, v(:, n+1) = xe; fv(n+1) = fxe;
        else, v(:, n+1) = xr; fv(n+1) = fxr; end
    elseif fxr < fv(n)
        v(:, n+1) = xr; fv(n+1) = fxr;
    elseif fxr < fv(n+1)
        xc = 1.5*xbar - 0.5*w;
        fxc = fun(xc); evals = evals + 1;
        if fxc <= fxr, v(:, n+1) = xc; fv(n+1) = fxc; else, shrink = true; end
    else
        xc = 0.5*xbar + 0.5*w;
        fxc = fun(xc); evals = evals + 1;
        if fxc < fv(n+1), v(:, n+1) = xc; fv(n+1) = fxc; else, shrink = true; end
    end
    if shrink
        for j = 2:n+1
            v(:, j) = v(:, 1) + 0.5*(v(:, j) - v(:, 1));
            fv(j) = fun(v(:, j));
        end
        evals = evals + n;
    end
    [fv, idx] = sort(fv); v = v(:, idx);
    iter = iter + 1;
end
x = v(:, 1); fx = fv(1);
end
