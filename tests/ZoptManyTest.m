classdef ZoptManyTest < matlab.unittest.TestCase
    %ZOPTMANYTEST  The vectorized solver of the Limits map (mns.zoptMany)
    %   against the scalar one (mns.zopt, itself checked against the web app
    %   in EngineParityTest), load by load, over Limits grids, random loads
    %   across six decades and loads exactly on the breakpoints.
    %
    %   The two do the same arithmetic in a different order of evaluation,
    %   so they agree to rounding: eta to 1e-9 here. Where two network
    %   structures reach the same efficiency (to 1e-12), rounding may pick
    %   either; those loads must stay rare (below 0.5 %: they lie at the rim of the
    %   chart, at very low Q).

    properties (TestParameter)
        env = struct('a', {{[50 0], 50, 1000}}, 'b', {{[50 0], 50, 200}}, 'c', {{[50 10], 80, 400}}, ...
            'd', {{[25 -15], 10, 30}}, 'e', {{[50 0], 200, 50}}, 'f', {{[75 30], 5, 500}})
    end

    methods (Test)
        function agreesWithScalar(t, env)
            [Zs, QL, QC] = env{:};
            rng(11);
            n = 41; [gx, gy] = meshgrid(linspace(-1, 1, n)); gx = gx(:); gy = gy(:);
            r = hypot(gx, gy); s = r > 0.99995; gx(s) = gx(s)*0.99995./r(s); gy(s) = gy(s)*0.99995./r(s);
            Z = mns.gamma2z(gx, gy, 50);
            Rr = 10.^(4*rand(400, 1) - 2); Xr = (2*rand(400, 1) - 1).*10.^(4*rand(400, 1) - 2);
            d = (QL - QC)/(QL*QC + 1); sq = sqrt(1 + d*d);
            tb = [-1/QL, 1/QC, d - sq, d + sq, QL, -QC];
            Rb = repmat([1; 30; 200], 1, numel(tb)); Xb = Rb.*tb;
            Z = [Z; Rr Xr; Rb(:) Xb(:)];
            o = mns.zoptMany(Z(:, 1), Z(:, 2), Zs, QL, QC);
            N = size(Z, 1); flips = 0;
            for i = 1:N
                e = mns.zopt(Z(i, :), Zs, QL, QC); k = mns.kindOf(e, Z(i, :));
                t.assertLessThan(abs(o.eta_tot(i) - e.eta_tot), 1e-9*max(1, e.eta_tot), sprintf('eta_tot, load %d', i));
                if o.kind(i) ~= k
                    flips = flips + 1;
                    continue;          % another structure of the same efficiency
                end
                t.assertLessThan(abs(o.eta_loss(i) - e.eta_loss), 1e-9, sprintf('eta_loss, load %d', i));
                t.assertLessThan(abs(o.eta_match(i) - e.eta_match), 1e-9, sprintf('eta_match, load %d', i));
                t.assertLessThan(abs(o.zr(i) - e.Zin(1)), 1e-7*max(1, abs(e.Zin(1))), sprintf('R, load %d', i));
                t.assertLessThan(abs(o.zi(i) - e.Zin(2)), 1e-7*max(1, abs(e.Zin(2))), sprintf('X, load %d', i));
            end
            fprintf('  %d loads, %d equal-efficiency structure ties\n', N, flips);
            t.verifyLessThan(flips/N, 0.005);
        end

        function oneLoadAndEdgeInputs(t)
            % one load (row and column orientation of the internals), and
            % loads with no resistance or non-finite values
            o = mns.zoptMany(30, 20, [50 0], 50, 1000);
            e = mns.zopt([30 20], [50 0], 50, 1000);
            t.verifyLessThan(abs(o.eta_tot - e.eta_tot), 1e-12);
            o = mns.zoptMany([0; -1; NaN; Inf; 30], [1; 1; 1; 1; 20], [50 0], 50, 1000);
            t.verifyTrue(all(isnan(o.eta_tot(1:4))));
            t.verifyLessThan(abs(o.eta_tot(5) - e.eta_tot), 1e-12);
            o = mns.zoptMany(zeros(0, 1), zeros(0, 1), [50 0], 50, 1000);
            t.verifyEmpty(o.eta_tot);
        end
    end
end
