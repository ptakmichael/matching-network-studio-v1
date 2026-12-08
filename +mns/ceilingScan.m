function o = ceilingScan(ZL, Zs, QL, QC)
%CEILINGSCAN  Exact-ceiling scan of mn_solve: best bound * match over the termination.
Rlo = min(ZL(1), Zs(1))/40; Rhi = max(ZL(1), Zs(1))*40;
lin = @(a, b, k) a + (b - a)*(0:k-1)/(k - 1);
u = lin(log(Rlo), log(Rhi), 61); th = lin(-1.5, 1.5, 61);
tq = ZL(2)/ZL(1);
if ~(tq >= 0 && tq < QC) && ~(tq < 0 && -tq < QL)
    o = struct('eta_tot', NaN, 'Zin', [NaN NaN], 'eta_loss', NaN, 'valid', false); return;
end
bestV = -Inf; Zc = [NaN NaN]; el = 0; du = 0; dt = 0;
for pass = 1:5
    [B, A] = meshgrid(th, u);            % u outer, theta inner: index = j + nt*(i-1)
    A = A.'; B = B.';
    R = exp(A(:)).'; Zr = R; Zi = R.*tan(B(:).');
    b = mns.bound(QL, QC, ZL, Zr, Zi);
    ar = Zr + Zs(1); ai = Zi + Zs(2);
    v = b.eta_max.*4.*Zr*Zs(1)./(ar.*ar + ai.*ai);
    for i = 1:numel(v)
        if v(i) > bestV, bestV = v(i); Zc = [Zr(i) Zi(i)]; el = b.eta_max(i); end
    end
    if pass == 1, du = (u(end) - u(1))/12; dt = (th(end) - th(1))/12;
    else, du = du/5; dt = dt/5; end
    uc = log(Zc(1)); tc = atan(Zc(2)/Zc(1));
    u = lin(uc - du, uc + du, 21);
    th = max(-1.5, min(1.5, lin(tc - dt, tc + dt, 21)));
end
o = struct('eta_tot', bestV, 'Zin', Zc, 'eta_loss', el, 'valid', true);
end
