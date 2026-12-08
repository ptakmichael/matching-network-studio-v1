function res = mcSingle(net, ZL, Zs, o)
%MCSINGLE  Monte Carlo of component tolerance at one load (port of mn_mc).
%   net has X, kind, Rser. o has tol (percent, scalar or one per element),
%   n (4000), dist ('uniform' or 'normal'), model ('Q' or 'esr'), seed
%   (12345) and target (optional). Draws are those of the web edition.
n = numel(net.X); N = max(20, min(200000, round(getf(o, 'n', 4000))));
tol = mns.tolVec(getf(o, 'tol', 5), n);
M = mns.mcMultipliers(getf(o, 'seed', 12345), N, tol, getf(o, 'dist', 'uniform'));   % N x n
X = net.X(:)'; Rs = net.Rser(:)';
isL = X > 0;
Xo = X.*M; Xo(:, ~isL) = X(~isL)./M(:, ~isL);
if strcmp(getf(o, 'model', 'Q'), 'esr'), Ro = repmat(Rs, N, 1); else, Ro = Rs.*abs(Xo)./abs(X); end
[eta, zr, zi, el, em] = gainMany(Xo, net.kind, Ro, ZL, Zs);
s = mns.mcStats(eta);
nom = mns.gain(net.X, net.kind, net.Rser, ZL, Zs);
res = struct('eta', eta, 'zr', zr, 'zi', zi, 'eta_loss', el, 'eta_match', em, 'stats', s, ...
    'nominal', nom, 'tol', tol, 'N', N, 'sens', mns.mcSensitivity(net, M, eta), 'yield', NaN);
tg = getf(o, 'target', []);
if ~isempty(tg) && isfinite(tg), res.yield = sum(eta >= tg)/N; end
end

function [eta, Zr, Zi, el, em] = gainMany(X, kind, Rser, ZL, Zs)
% mns.gain for N networks at once: X and Rser are N x n.
N = size(X, 1); o = ones(N, 1); z = zeros(N, 1);
Ar = o; Ai = z; Br = z; Bi = z; Cr = z; Ci = z; Dr = o; Di = z;
for k = 1:size(X, 2)
    zr = Rser(:, k); zi = X(:, k);
    if kind(k) == 1
        Ar2 = Ar + zr.*Cr - zi.*Ci; Ai2 = Ai + zr.*Ci + zi.*Cr;
        Br2 = Br + zr.*Dr - zi.*Di; Bi2 = Bi + zr.*Di + zi.*Dr;
        Ar = Ar2; Ai = Ai2; Br = Br2; Bi = Bi2;
    else
        d = zr.*zr + zi.*zi; yr = zr./d; yi = -zi./d;
        Cr2 = Cr + yr.*Ar - yi.*Ai; Ci2 = Ci + yr.*Ai + yi.*Ar;
        Dr2 = Dr + yr.*Br - yi.*Bi; Di2 = Di + yr.*Bi + yi.*Br;
        Cr = Cr2; Ci = Ci2; Dr = Dr2; Di = Di2;
    end
end
zr = ZL(1); zi = ZL(2); sr = Zs(1); si = Zs(2);
nr = Ar*zr - Ai*zi + Br; ni = Ar*zi + Ai*zr + Bi;
dr = Cr*zr - Ci*zi + Dr; di = Cr*zi + Ci*zr + Di;
q = dr.*dr + di.*di; Zr = (nr.*dr + ni.*di)./q; Zi = (ni.*dr - nr.*di)./q;
tr = nr + sr*dr - si*di; ti = ni + sr*di + si*dr;
eta = 4*sr*zr./(tr.*tr + ti.*ti);
ar = Zr + sr; ai = Zi + si;
em = 4*Zr*sr./(ar.*ar + ai.*ai);
el = eta./em; el(~(em > 0)) = NaN;
eta(~isfinite(eta) | eta < 0) = 0;
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end
end
