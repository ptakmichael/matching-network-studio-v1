function out = lsection(Z0, Z2, QL, QC, want)
%LSECTION  Exact two-element section from Z0 to Z2, in closed form (mn_lsection).
%   Returns struct X, kind, eta_loss, or [] when none exists. want restricts
%   the structure to one signature (mns.lsig). Series-first and shunt-first
%   sections often have the same efficiency to the last bit or two; the
%   arithmetic is written operation for operation as in the web edition, so
%   such ties resolve the same way.
if nargin < 5, want = ''; end
Z0 = Z0(:).'; Z2 = Z2(:).';
best = -1; out = [];
cm = @(a, b) [a(1)*b(1) - a(2)*b(2), a(1)*b(2) + a(2)*b(1)];
cinv = @(a) [a(1)/(a(1)*a(1) + a(2)*a(2)), -a(2)/(a(1)*a(1) + a(2)*a(2))];
cj = @(a) [a(1), -a(2)];
ab2 = @(a) a(1)*a(1) + a(2)*a(2);
for sk = 'LC'
    if sk == 'L', Ay = [1/QL, -1]; else, Ay = [1/QC, 1]; end
    for ek = 'LC'
        if ek == 'L', Dz = [1/QL, 1]; else, Dz = [1/QC, -1]; end
        for order = [1, 2]
            if order == 1, c = cm(cinv(Z0), cj(Ay)); else, c = cm(cinv(Z2), cj(Ay)); end
            c = c(2);
            dz2 = ab2(Dz); AD = cm(Ay, Dz); AD = AD(2);
            if order == 1
                m1 = cm(Z2, cj(Dz)); m2 = cm(Ay, Z2);
                co = [c*dz2, -(2*c*m1(1) + AD), c*ab2(Z2) + m2(2)];
            else
                m1 = cm(Z0, cj(Dz)); m2 = cm(Ay, Z0);
                co = [c*dz2, AD + 2*c*m1(1), m2(2) + c*ab2(Z0)];
            end
            rts = [];
            if abs(co(1)) > 1e-300
                D = co(2)*co(2) - 4*co(1)*co(3);
                if D >= 0
                    if co(2) >= 0, sgn = 1; else, sgn = -1; end
                    q = -0.5*(co(2) + sgn*sqrt(D));
                    rts = [q/co(1), co(3)/q];
                end
            elseif abs(co(2)) > 1e-300
                rts = -co(3)/co(2);
            end
            for u = rts
                if ~(u > 0), continue; end
                uD = [u*Dz(1), u*Dz(2)];
                if order == 1, Zm = Z2 - uD; num = cinv(Zm) - cinv(Z0);
                else, Zm = Z0 + uD; num = cinv(Z2) - cinv(Zm); end
                t_ = cm(num, cinv(Ay));
                if abs(t_(2)) > 1e-7*max(1, hypot(t_(1), t_(2))) || t_(1) <= 0, continue; end
                t = t_(1);
                if sk == 'L', Xp = 1/(t*(1 + 1/(QL*QL))); else, Xp = -1/(t*(1 + 1/(QC*QC))); end
                if ek == 'L', Xs = u; else, Xs = -u; end
                if order == 1, vv = [Xp, Xs]; kk = [2, 1]; else, vv = [Xs, Xp]; kk = [1, 2]; end
                Zc = Z0(:)';
                for n = 1:2
                    x = vv(n);
                    if x >= 0, Ze = [abs(x)/QL, x]; else, Ze = [abs(x)/QC, x]; end
                    if kk(n) == 1, Zc = Zc + Ze; else, Zc = cinv(cinv(Zc) + cinv(Ze)); end
                end
                if hypot(Zc(1) - Z2(1), Zc(2) - Z2(2)) > 1e-9*hypot(Z2(1), Z2(2)), continue; end
                g = mns.gainq(vv, kk, Z0, [Zc(1), -Zc(2)], QL, QC);
                e = g.eta_loss;
                if ~isempty(want) && ~strcmp(mns.lsig(vv, kk), want), continue; end
                if e > 0 && e <= 1 + 1e-12 && e > best
                    best = e; out = struct('X', vv, 'kind', kk, 'eta_loss', e);
                end
            end
        end
    end
end
end
