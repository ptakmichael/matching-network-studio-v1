function out = lsection(Z0, Z2, QL, QC, want)
%LSECTION  Exact two-element section from Z0 to Z2, in closed form (mn_lsection).
%   Returns struct X, kind, eta_loss, or [] when none exists. want restricts
%   the structure to one signature (mns.lsig). Series-first and shunt-first
%   sections often have exactly the same efficiency; the first found is kept,
%   so the choice does not depend on rounding.
if nargin < 5, want = ''; end
Z0 = complex(Z0(1), Z0(2)); Z2 = complex(Z2(1), Z2(2));
best = -1; out = [];
for sk = 'LC'
    if sk == 'L', Ay = complex(1/QL, -1); else, Ay = complex(1/QC, 1); end
    for ek = 'LC'
        if ek == 'L', Dz = complex(1/QL, 1); else, Dz = complex(1/QC, -1); end
        for order = [1, 2]
            if order == 1, c = imag(1/Z0*conj(Ay)); else, c = imag(1/Z2*conj(Ay)); end
            dz2 = abs(Dz)^2; AD = imag(Ay*Dz);
            if order == 1
                co = [c*dz2, -(2*c*real(Z2*conj(Dz)) + AD), c*abs(Z2)^2 + imag(Ay*Z2)];
            else
                co = [c*dz2, AD + 2*c*real(Z0*conj(Dz)), imag(Ay*Z0) + c*abs(Z0)^2];
            end
            rts = [];
            if abs(co(1)) > 1e-300
                D = co(2)^2 - 4*co(1)*co(3);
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
                if order == 1, Zm = Z2 - u*Dz; num = 1/Zm - 1/Z0;
                else, Zm = Z0 + u*Dz; num = 1/Z2 - 1/Zm; end
                t_ = num/Ay;
                if abs(imag(t_)) > 1e-7*max(1, abs(t_)) || real(t_) <= 0, continue; end
                t = real(t_);
                if sk == 'L', Xp = 1/(t*(1 + 1/QL^2)); else, Xp = -1/(t*(1 + 1/QC^2)); end
                if ek == 'L', Xs = u; else, Xs = -u; end
                if order == 1, vv = [Xp, Xs]; kk = [2, 1]; else, vv = [Xs, Xp]; kk = [1, 2]; end
                Zc = Z0;
                for n = 1:2
                    x = vv(n); Ze = complex(abs(x)/(QL*(x >= 0) + QC*(x < 0)), x);
                    if kk(n) == 1, Zc = Zc + Ze; else, Zc = 1/(1/Zc + 1/Ze); end
                end
                if abs(Zc - Z2) > 1e-9*abs(Z2), continue; end
                g = mns.gainq(vv, kk, [real(Z0) imag(Z0)], [real(Zc), -imag(Zc)], QL, QC);
                e = g.eta_loss;
                if ~isempty(want) && ~strcmp(mns.lsig(vv, kk), want), continue; end
                if e > 0 && e <= 1 + 1e-12 && e > best + 1e-12     % equal sections: the first, not rounding noise
                    best = e; out = struct('X', vv, 'kind', kk, 'eta_loss', e);
                end
            end
        end
    end
end
end
