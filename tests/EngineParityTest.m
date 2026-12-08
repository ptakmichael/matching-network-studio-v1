classdef EngineParityTest < matlab.unittest.TestCase
    %ENGINEPARITYTEST  The MATLAB engine against the web edition's JavaScript
    %   engine, case by case. Reference values: tests/ref/reference.json,
    %   written by tools/make_reference.mjs from the web edition's source.

    properties (Constant)
        REF = EngineParityTest.load();
    end

    methods (Static)
        function R = load()
            f = fullfile(fileparts(mfilename('fullpath')), 'ref', 'reference.json');
            R = jsondecode(fileread(f));
        end
        function v = row(x)
            if iscell(x), x = cellfun(@(q) ifnull(q), x); end
            v = reshape(double(x), 1, []);
            function y = ifnull(q), if isempty(q), y = NaN; else, y = q; end, end
        end
    end

    methods (Test)
        function gainAndTrace(t)
            C = t.REF.gain; wg = 0; wz = 0; wt = 0;
            for i = 1:numel(C)
                c = C(i); X = t.row(c.X); kind = t.row(c.kind);
                g = mns.gainq(X, kind, c.ZL', c.Zs', c.QL, c.QC);
                wg = max([wg, abs(g.eta_tot - c.eta_tot), abs(g.eta_match - c.eta_match), ...
                    abs(mns.etaq(X, kind, c.ZL(1), c.ZL(2), c.Zs(1), c.Zs(2), c.QL, c.QC) - c.etaq)]);
                if ~isempty(c.eta_loss), wg = max(wg, abs(g.eta_loss - c.eta_loss)/max(1, abs(c.eta_loss))); end
                wz = max(wz, norm(g.Zin - c.Zin')/max(1, norm(c.Zin)));
                tr = mns.trace(X, kind, mns.esr(X, c.QL, c.QC), c.ZL', 12);
                wt = max(wt, max(abs([tr.re - t.row(c.trace_re), tr.im - t.row(c.trace_im)]) ./ max(1, abs([t.row(c.trace_re), t.row(c.trace_im)]))));
                t.verifyEqual(tr.nodes, t.row(c.trace_nodes) + 1);
                t.verifyEqual(mns.describe(X, kind), c.desc);
                t.verifyEqual(mns.refdes(X, kind), reshape(cellstr(c.refdes), 1, []));
                m = mns.metrics(c.QL, c.QC, c.ZL', c.Zs');
                t.verifyEqual(m.kappa_min, c.metrics.kappa_min, 'RelTol', 1e-14);
                t.verifyEqual(m.eta_tot_star, c.metrics.eta_tot_star, 'RelTol', 1e-12);
            end
            fprintf('  gain %.1e, Zin %.1e, trace %.1e over %d networks\n', wg, wz, wt, numel(C));
            t.verifyLessThan(wg, 1e-12); t.verifyLessThan(wz, 1e-11); t.verifyLessThan(wt, 1e-11);
        end

        function formatting(t)
            for e = t.REF.eng', t.verifyEqual(mns.eng(e.v, e.u, e.s), e.out, sprintf('eng(%g, %s, %d)', e.v, e.u, e.s)); end
            for f = t.REF.fmt'
                t.verifyEqual(mns.fmtE(f.v, 9), f.E9); t.verifyEqual(mns.fmtG(f.v), f.G6); t.verifyEqual(mns.fmtG(f.v, 4), f.G4);
            end
            for r = t.REF.nrange', t.verifyEqual(mns.nrange(r.s), t.row(r.out)); end
            for b = t.REF.nrange_bad', t.verifyError(@() mns.nrange(b{1}), 'mns:input'); end
            % toFixed and toPrecision, as every table and file of the pages prints numbers
            for c = t.REF.jsfmt'
                for d = 0:5, t.verifyEqual(mns.toFixed(c.v, d), c.fixed{d + 1}, sprintf('(%.17g).toFixed(%d)', c.v, d)); end
                for p = 1:6, t.verifyEqual(mns.toPrecisionStr(c.v, p), c.prec{p}, sprintf('(%.17g).toPrecision(%d)', c.v, p)); end
            end
        end

        function randomNumbers(t)
            [u, st] = mns.rng_u(mns.rng_new(12345), 30);
            u2 = mns.rng_u(st, 20);
            t.verifyEqual([u u2], t.row(t.REF.rng.u12345), 'AbsTol', 0);
            z = mns.rng_normal(mns.rng_new(987654321), 20);
            t.verifyEqual(z, t.row(t.REF.rng.n987654321), 'RelTol', 1e-14);
        end

        function nelderMead(t)
            ros = @(p) 100*(p(2) - p(1)^2)^2 + (1 - p(1))^2;
            q = @(p) (p(1) - 3)^2 + 2*(p(2) + 1)^2 + (p(3) - 0.5)^2 + p(1)*p(3);
            [x1, f1, e1] = mns.nm(ros, [-1.2 1]);
            [x2, f2, e2] = mns.nm(ros, [-1.2 1], 1e-10, 1e-13, 6000, 6000);
            [x3, f3, e3] = mns.nm(q, [0 0 0], 1e-10, 1e-13, 6000, 6000);
            N = t.REF.nm; X = {x1, x2, x3}; F = [f1 f2 f3]; E = [e1 e2 e3];
            for k = 1:3
                t.verifyEqual(X{k}', t.row(N(k).x), 'AbsTol', 1e-9);
                t.verifyEqual(F(k), N(k).f, 'AbsTol', 1e-12);
                t.verifyEqual(E(k), N(k).evals);
            end
            % and step for step as MATLAB's own fminsearch
            [xm, fm, ~, om] = fminsearch(ros, [-1.2 1]);
            t.verifyEqual(x1', xm, 'AbsTol', 1e-12); t.verifyEqual(f1, fm, 'AbsTol', 1e-14); t.verifyEqual(e1, om.funcCount);
        end

        function exactClosedForm(t)
            C = t.REF.exact; w = 0; nm = 0;
            for i = 1:numel(C)
                c = C(i);
                [e, cs] = mns.exact(c.ZL(1), c.ZL(2), c.Zt(1), c.Zt(2), c.QL, c.QC);
                w = max(w, abs(e - c.e));
                if ~strcmp(cs, c.case), nm = nm + 1; end
            end
            fprintf('  exact %.1e over %d terminations, %d structure names differ\n', w, numel(C), nm);
            t.verifyLessThan(w, 1e-12); t.verifyEqual(nm, 0);
        end

        function upperBound(t)
            C = t.REF.bound; w = 0;
            for i = 1:numel(C)
                c = C(i);
                b = mns.bound(c.QL, c.QC, c.ZL', t.row(c.Zr), t.row(c.Zi));
                ref = t.row(c.eta);
                t.verifyEqual(isnan(b.eta_max), isnan(ref));
                d = abs(b.eta_max - ref); d(isnan(ref)) = 0; w = max([w d]);
                t.verifyEqual(b.flag, t.row(c.flag)); t.verifyEqual(b.valid, c.valid);
            end
            fprintf('  bound %.1e over %d cases\n', w, numel(C));
            t.verifyLessThan(w, 1e-12);
            for c = t.REF.ceil'
                o = mns.ceilingScan(c.ZL', c.Zs', c.QL, c.QC);
                t.verifyEqual(o.valid, c.valid);
                if c.valid, t.verifyEqual(o.eta_tot, c.eta, 'AbsTol', 1e-12); t.verifyEqual(o.Zin, t.row(c.Zin), 'RelTol', 1e-10); end
            end
        end

        function optimalTermination(t)
            C = t.REF.zopt; w = 0; wz = 0; nk = 0; nf = 0;
            for i = 1:numel(C)
                c = C(i);
                o = mns.zopt(c.ZL', c.Zs', c.QL, c.QC);
                w = max(w, abs(o.eta_tot - c.eta));
                if ~isempty(c.Zin), wz = max(wz, norm(o.Zin - t.row(c.Zin))/norm(t.row(c.Zin))); end
                if mns.kindOf(o, c.ZL') ~= c.kind, nk = nk + 1; end
                if ~strcmp(o.family, c.family), nf = nf + 1; end
            end
            fprintf('  zopt eta %.1e, Zin rel %.1e over %d loads; %d network types and %d families differ\n', w, wz, numel(C), nk, nf);
            t.verifyLessThan(w, 1e-11); t.verifyLessThan(wz, 1e-7); t.verifyEqual(nk, 0); t.verifyEqual(nf, 0);
            for e = t.REF.exactOpt'
                c = C(e.i + 1); o = mns.exactOpt(c.ZL', c.Zs', c.QL, c.QC);
                t.verifyEqual(o.eta_tot, e.eta, 'AbsTol', 1e-9);
            end
        end

        function ladders(t)
            % The same seed draws the same starts. Unconstrained ladders have many
            % networks of equal efficiency, and the last-bit difference between
            % MATLAB's and V8's sinh, exp and log can steer Nelder-Mead to another
            % of them. Efficiency must agree; the network must agree where it is
            % unique, and any equal-efficiency alternative is reported.
            C = t.REF.ladder; w = 0; ties = 0;
            for i = 1:numel(C)
                c = C(i);
                s = mns.ladder(c.N, c.ZL', c.Zs', c.QL, c.QC, c.topo, c.ntry, mns.rng_new(c.seed));
                w = max(w, abs(s.eta_tot - c.eta));
                same = strcmp(s.desc, c.desc) && numel(s.X) == numel(c.X) && all(abs(s.X - t.row(c.X)) <= 1e-5*abs(t.row(c.X)));
                if ~same
                    ties = ties + 1;
                    fprintf('  equal-efficiency alternative, case %d (%s N=%d): %s vs %s, eta %.10f vs %.10f\n', i, c.topo, c.N, s.desc, c.desc, s.eta_tot, c.eta);
                    t.verifyEqual(c.topo, 'free', 'only unconstrained ladders may differ');
                end
            end
            fprintf('  ladder eta %.1e over %d searches, %d equal-efficiency alternatives\n', w, numel(C), ties);
            t.verifyLessThan(w, 1e-9);
            % L-sections: series-first and shunt-first sections often have the
            % same efficiency exactly; the port keeps the first, the web edition
            % whichever rounding favours. Efficiency must agree, and the section
            % must be an exact match.
            nt = 0;
            for c = t.REF.lsection'
                s = mns.lsection(c.Z0', c.Z2', c.QL, c.QC);
                t.verifyEqual(~isempty(s), c.found);
                if ~c.found, continue; end
                t.verifyEqual(s.eta_loss, c.eta_loss, 'AbsTol', 1e-12);
                g = mns.gainq(s.X, s.kind, c.Z0', [c.Z2(1), -c.Z2(2)], c.QL, c.QC);
                t.verifyEqual(g.Zin, c.Z2', 'RelTol', 1e-8);
                if isequal(s.kind, t.row(c.kind)), t.verifyEqual(s.X, t.row(c.X), 'RelTol', 1e-9);
                else, nt = nt + 1; end
            end
            fprintf('  %d L-sections, %d equal-efficiency ties resolved to the other order\n', numel(t.REF.lsection), nt);
        end

        function dijkstra(t)
            for c = t.REF.geo'
                g = mns.geo(c.ZL', c.Zs', c.QL, c.QC, c.nu, c.nt, 2, c.nmag);
                el = g.eta_loss'; el(~isfinite(el)) = -1;
                d = max(abs(el - t.row(c.eta_loss)));
                fprintf('  geo %dx%d: field %.1e, optimum %.6f / %.6f, edges %d / %d\n', c.nu, c.nt, d, g.eta_tot_opt, c.opt, g.edges, c.edges);
                t.verifyLessThan(d, 1e-12);
                t.verifyEqual(g.eta_tot_opt, c.opt, 'AbsTol', 1e-12);
                t.verifyEqual(g.edges, c.edges);
                t.verifyEqual(g.kind, t.row(c.kind));
                if ~isempty(c.eta_exact), t.verifyEqual(g.eta_exact, c.eta_exact, 'AbsTol', 1e-10); end
            end
        end
    end
end
