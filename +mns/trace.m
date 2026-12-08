function t = trace(X, kind, Rser, ZL, npts)
%TRACE  Impedance locus from the load to the input (port of mn_trace).
%   t.re, t.im are row vectors; t.nodes(k+1) is the index (1-based) that
%   ends element k, t.nodes(1) = 1 is the load.
if nargin < 5, npts = 48; end
n = numel(X);
re = zeros(1, 1 + n*(npts-1)); im = re;
re(1) = ZL(1); im(1) = ZL(2); nodes = ones(1, n+1);
zr = ZL(1); zi = ZL(2); q = 1;
s = (1:npts-1)/(npts-1);
for k = 1:n
    er = Rser(k); ei = X(k);
    if kind(k) == 1
        a = zr + er*s; b = zi + ei*s;
    else
        d = zr*zr + zi*zi; yr = zr/d; yi = -zi/d;          % 1/z
        e2 = er*er + ei*ei; wr = s*er/e2; wi = -s*ei/e2;    % t/(er + j ei)
        gr = yr + wr; gi = yi + wi; g2 = gr.*gr + gi.*gi;
        a = gr./g2; b = -gi./g2;
    end
    re(q+1:q+npts-1) = a; im(q+1:q+npts-1) = b; q = q + npts - 1;
    zr = a(end); zi = b(end);
    nodes(k+1) = q;
end
t = struct('re', re, 'im', im, 'nodes', nodes);
end
