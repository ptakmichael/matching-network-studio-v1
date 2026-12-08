% Check mns.zoptMany against mns.zopt, load by load, and time both.
rng(7);
cases = {[50 0], 50, 200; [50 0], 20, 100; [50 10], 80, 400; [25 -15], 10, 30; [50 0], 200, 50; [75 30], 5, 500};
GMAX = 0.99995;
tot = 0; bad = 0; nb = 0; worst = 0;
for ci = 1:size(cases, 1)
    [Zs, QL, QC] = cases{ci, :};
    n = 61; [gx, gy] = meshgrid(linspace(-1, 1, n));
    gx = gx(:); gy = gy(:);
    r = hypot(gx, gy); s = r > GMAX; gx(s) = gx(s)*GMAX./r(s); gy(s) = gy(s)*GMAX./r(s);
    % plus random loads across many decades, and loads on the breakpoints
    Rr = 10.^(4*rand(800, 1) - 2); Xr = (2*rand(800, 1) - 1).*10.^(4*rand(800, 1) - 2);
    ZL = zeros(numel(gx), 2);
    for i = 1:numel(gx), ZL(i, :) = mns.gamma2z(gx(i), gy(i), 50); end
    d = (QL - QC)/(QL*QC + 1); sq = sqrt(1 + d*d);
    tb = [-1/QL, 1/QC, d - sq, d + sq, QL, -QC];
    Rb = repmat([1; 30; 200], 1, numel(tb)); Xb = Rb.*tb;
    ZL = [ZL; Rr Xr; Rb(:) Xb(:)];
    tic; o = mns.zoptMany(ZL(:, 1), ZL(:, 2), Zs, QL, QC); tv = toc;
    tic;
    for i = 1:size(ZL, 1)
        e = mns.zopt(ZL(i, :), Zs, QL, QC);
        k = mns.kindOf(e, ZL(i, :));
        got = [o.eta_tot(i) o.eta_loss(i) o.eta_match(i) o.zr(i) o.zi(i) double(o.kind(i))];
        want = [e.eta_tot e.eta_loss e.eta_match e.Zin(1) e.Zin(2) double(k)];
        dif = abs(got - want)./max(1, abs(want)); dif(isnan(got) & isnan(want)) = 0;
        worst = max(worst, max(dif));
        if ~isequal(got, want) && ~all(isnan(got) == isnan(want) & (got == want | isnan(got))), nb = nb + 1; end
        if max(dif) > 1e-9
            bad = bad + 1;
            if bad <= 12, fprintf('case %d load %d (%.6g, %.6g): diff %.3g\n  got  %s\n  want %s\n', ci, i, ZL(i, 1), ZL(i, 2), max(dif), mat2str(got, 17), mat2str(want, 17)); end
        end
    end
    ts = toc; tot = tot + size(ZL, 1);
    fprintf('case %d: %d loads, many %.3f s (%.1f us/load), scalar %.3f s, speedup %.1fx\n', ci, size(ZL, 1), tv, 1e6*tv/size(ZL, 1), ts, ts/tv);
end
fprintf('TOTAL %d loads, %d not bit-exact, %d off by more than 1e-9, worst relative difference %.3g\n', tot, nb, bad, worst);
