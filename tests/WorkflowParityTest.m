classdef WorkflowParityTest < matlab.unittest.TestCase
    %WORKFLOWPARITYTEST  Fields, the limits map, load sets, Monte Carlo,
    %   netlists, the one-problem solve and isolines, against the web edition's
    %   JavaScript engine (tests/ref/reference.json, tools/make_reference.mjs).
    %   The web edition keeps maps and multipliers in single precision; those
    %   arrays are compared at single precision.

    properties (Constant)
        REF = EngineParityTest.load();
    end

    methods (Static)
        function v = row(x), v = EngineParityTest.row(x); end
        function c = items(x)
            % jsondecode gives a struct array or a cell array; always a cell
            if iscell(x), c = reshape(x, 1, []); elseif isempty(x), c = {}; else, c = num2cell(reshape(x, 1, [])); end
        end
        function c = rows(x)
            % array of arrays: a matrix when every row has the same length
            if iscell(x), c = cellfun(@(v) WorkflowParityTest.row(v), x, 'UniformOutput', false);
            else, c = num2cell(x, 2); c = cellfun(@(v) double(v(:)'), c, 'UniformOutput', false); end
        end
        function d = relerr(a, b)
            a = double(a(:)); b = double(b(:));
            if ~isequal(isnan(a), isnan(b)), d = Inf; return; end
            m = ~isnan(a); d = max([0; abs(a(m) - b(m))./max(1, abs(b(m)))]);
        end
        function S = set(s)
            S = mns.makeSet(WorkflowParityTest.row(s.R)', WorkflowParityTest.row(s.X)', [], s.source, s.dropped);
            S.nominal = WorkflowParityTest.row(s.nominal);
        end
    end

    methods (Test)
        function reflectionField(t)
            for c = t.items(t.REF.field)
                c = c{1}; p = c.p; p.ZL = p.ZL'; p.Zs = p.Zs'; n = c.n;
                F = mns.fieldGrid(p, c.w(1), c.w(2), c.w(3), c.w(4), n);
                t.verifyEqual(F.xs(:)', t.row(c.xs), 'AbsTol', 1e-15);
                t.verifyEqual(F.ys(:)', t.row(c.ys), 'AbsTol', 1e-15);
                for f = {'loss', 'match', 'tot'}
                    a = single(reshape(F.(f{1})', 1, []));     % row j of the port is y = ys(j)
                    d = t.relerr(a, single(t.row(c.(f{1}))));
                    t.verifyLessThan(d, 1e-6, sprintf('fieldGrid %s', f{1}));
                end
                for q = t.items(c.at)
                    q = q{1}; f = mns.fieldAt(p, q.x, q.y);
                    t.verifyEqual(~isempty(f), q.ok);
                    if q.ok
                        t.verifyEqual(f.z, t.row(q.z), 'RelTol', 1e-12);
                        t.verifyEqual(f.eta_match, q.em, 'AbsTol', 1e-13);
                        el = t.row(q.el); if isempty(el), el = NaN; end
                        t.verifyLessThan(t.relerr(f.eta_loss, el), 1e-12);
                    end
                end
            end
        end

        function limitsMap(t)
            for c = t.items(t.REF.limits)
                c = c{1}; p = c.p; p.Zs = p.Zs'; n = c.n;
                L = mns.limitsRows(p, c.w(1), c.w(2), c.w(3), c.w(4), n, 1, n);
                for f = {'tot', 'loss', 'match', 'zr', 'zi'}
                    a = single(reshape(L.(f{1})', 1, []));
                    b = single(t.row(c.(f{1})));
                    tol = 1e-6; if any(strcmp(f{1}, {'zr', 'zi'})), tol = 1e-5; end
                    t.verifyLessThan(t.relerr(a, b), tol, sprintf('limits %s', f{1}));
                end
                t.verifyEqual(double(reshape(L.kind', 1, [])), t.row(c.kind), 'network types');
            end
        end

        function fileParsing(t)
            for c = t.items(t.REF.parse)
                c = c{1}; o = c.out; p = mns.parseFile(c.text, c.name, 433);
                t.verifyEqual(p.kind, o.kind, c.name);
                if strcmp(o.kind, 'wide')
                    t.verifyEqual(p.isRe, o.isRe); t.verifyEqual(p.values(:)', t.row(o.values));
                    t.verifyEqual(p.freq, o.freq); t.verifyEqual(cellstr(p.labels(:)'), cellstr(reshape(o.labels, 1, [])));
                else
                    t.verifyEqual(p.format, o.format, c.name);
                    t.verifyEqual(p.R(:)', t.row(o.R), 'RelTol', 1e-14, c.name);
                    t.verifyEqual(p.X(:)', t.row(o.X), 'RelTol', 1e-14, 'AbsTol', 1e-12, c.name);
                    op = t.items(o.params);
                    t.verifyEqual(numel(p.params), numel(op), [c.name ' parameter count']);
                    for k = 1:min(numel(p.params), numel(op))
                        t.verifyEqual(p.params(k).name, op{k}.name);
                        t.verifyEqual(p.params(k).values(:)', t.row(op{k}.values));
                    end
                end
            end
            for c = t.items(t.REF.parse_bad)
                c = c{1};
                try, mns.parseFile(c.text, c.name, 433); msg = ''; catch e, msg = e.message; end
                t.verifyEqual(msg, c.err, c.name);
            end
        end

        function loadSets(t)
            parsed = cellfun(@(c) mns.parseFile(c.text, c.name, 433), t.items(t.REF.parse), 'UniformOutput', false);
            names = cellfun(@(c) c.name, t.items(t.REF.parse), 'UniformOutput', false);
            for c = t.items(t.REF.sets)
                c = c{1}; ix = t.row(c.files) + 1;
                S = mns.buildSet(parsed(ix), names(ix)); r = c.set;
                t.verifyEqual(S.R(:)', t.row(r.R)); t.verifyEqual(S.X(:)', t.row(r.X));
                t.verifyEqual(S.n, r.n); t.verifyEqual(S.nominal, t.row(r.nominal));
                t.verifyEqual(S.source, r.source); t.verifyEqual(S.dropped, r.dropped);
                rp = t.items(r.params); t.verifyEqual(numel(S.params), numel(rp));
                for k = 1:min(numel(S.params), numel(rp))
                    t.verifyEqual(S.params(k).name, rp{k}.name); t.verifyEqual(S.params(k).values(:)', t.row(rp{k}.values));
                end
            end
            for c = t.items(t.REF.range)
                c = c{1}; a = t.items(c.a);
                if isempty(a{7}) || any(isnan(a{7})), S = mns.rangeSet(a{1:6}); else, S = mns.rangeSet(a{1:6}, t.row(a{7})); end
                t.verifyEqual(S.R(:)', t.row(c.set.R), 'AbsTol', 1e-14); t.verifyEqual(S.X(:)', t.row(c.set.X), 'AbsTol', 1e-14);
                t.verifyEqual(S.nominal, t.row(c.set.nominal)); t.verifyEqual(S.source, c.set.source);
            end
            S = t.set(t.REF.setForMC); L = t.REF.setLimits;
            v = mns.setLimits(S, L.Zs', L.QL, L.QC);
            t.verifyEqual(v(:)', t.row(L.v), 'AbsTol', 1e-11);
            for c = t.items(t.REF.scoreSet)
                c = c{1};
                if c.pct == 5, tg = 0.25; else, tg = []; end
                o = mns.scoreSet([-40 70 -25], [2 1 2], S, [50 0], 60, 400, c.pct, tg);
                t.verifyEqual(o.eta(:)', t.row(c.eta), 'AbsTol', 1e-14);
                for f = {'min', 'pk', 'k', 'mean', 'max', 'median'}, t.verifyEqual(o.(f{1}), c.(f{1}), 'AbsTol', 1e-14, f{1}); end
                if isempty(c.yield), t.verifyTrue(isnan(o.yield)); else, t.verifyEqual(o.yield, c.yield); end
            end
            refs = {[], struct('X', [-30 60], 'kind', [2 1]), struct('X', [30 -60], 'kind', [1 2])};
            R = t.items(t.REF.required);
            for k = 1:3
                r = mns.requiredValues(S, [50 5], 60, 400, 433e6, refs{k}); o = R{k}.out;
                t.verifyEqual(isempty(r), isempty(o));
                if isempty(o), continue; end
                t.verifyLessThan(t.relerr(r.a, t.row(o.a)), 1e-9); t.verifyLessThan(t.relerr(r.b, t.row(o.b)), 1e-9);
                t.verifyEqual(r.nominal, t.row(o.nominal), 'RelTol', 1e-9);
                t.verifyEqual(r.labels, reshape(cellstr(o.labels), 1, [])); t.verifyEqual(r.units, reshape(cellstr(o.units), 1, []));
                t.verifyEqual(r.skipped, o.skipped);
            end
        end

        function setDesigns(t)
            % The search is long; the network found may be another of equal
            % score where libm rounding steers Nelder-Mead differently. The
            % score must agree; a different network is reported.
            S = t.set(t.REF.setForMC); alt = 0;
            for c = t.items(t.REF.design)
                c = c{1}; cfg = c.cfg; cfg.Zs = cfg.Zs';
                tic; d = mns.designSet(S, cfg, c.method); el = toc;
                same = strcmp(d.desc, c.desc) && numel(d.X) == numel(c.X) && all(abs(d.X - t.row(c.X)) <= 1e-6*abs(t.row(c.X)));
                fprintf('  %-8s N=%d %-8s %5.2f s  score %.10f / %.10f  %s\n', c.method, c.N, c.topo, el, d.score.pk, c.score.pk, ...
                    char(string(same)));
                if ~same, alt = alt + 1; end
                t.verifyEqual(d.method_name, c.method_name);
                switch c.method
                    case 'worst', f = 'min';
                    case 'average', f = 'mean';
                    case 'yield', f = 'yield';
                    otherwise, f = 'pk';
                end
                t.verifyEqual(d.score.(f), c.score.(f), 'AbsTol', 1e-7, sprintf('%s N=%d %s', c.method, c.N, c.topo));
                % the same network, converged within the search tolerance (1e-8 in log X)
                if same, t.verifyEqual(d.eta_tot, c.eta_tot, 'AbsTol', 1e-6); end
            end
            fprintf('  %d of %d set designs are equal-score alternatives\n', alt, numel(t.items(t.REF.design)));
        end

        function monteCarlo(t)
            for c = t.items(t.REF.mc)
                c = c{1}; o = c.o; net = struct('X', t.row(c.net.X), 'kind', t.row(c.net.kind), 'Rser', t.row(c.net.Rser));
                o.tol = t.row(o.tol);
                r = mns.mcSingle(net, c.ZL', c.Zs', o);
                t.verifyEqual(r.N, c.N); t.verifyEqual(r.tol(:)', t.row(c.tol));
                t.verifyEqual(r.eta(:)', t.row(c.eta), 'AbsTol', 1e-13);
                t.verifyEqual(r.zr(:)', t.row(c.zr), 'RelTol', 1e-11);
                t.verifyEqual(r.zi(:)', t.row(c.zi), 'RelTol', 1e-10, 'AbsTol', 1e-10);
                for f = fieldnames(c.stats)', t.verifyEqual(r.stats.(f{1}), c.stats.(f{1}), 'AbsTol', 1e-13, f{1}); end
                cs = t.items(c.sens);
                for k = 1:numel(cs), t.verifyEqual(r.sens(k).name, cs{k}.name); t.verifyEqual(r.sens(k).r, cs{k}.r, 'AbsTol', 1e-9); end
                if isempty(c.yield), t.verifyTrue(isnan(r.yield)); else, t.verifyEqual(r.yield, c.yield); end
                t.verifyEqual(r.nominal.eta_tot, c.nominal, 'AbsTol', 1e-14);
            end
            S = t.set(t.REF.setForMC);
            for c = t.items(t.REF.mcSet)
                c = c{1}; net = struct('X', t.row(c.net.X), 'kind', t.row(c.net.kind), 'Rser', t.row(c.net.Rser));
                r = mns.mcSet(net, S.R, S.X, [50 0], c.QL, c.QC, c.o);
                for f = {'mean', 'pk', 'min'}
                    t.verifyEqual(r.(f{1})(:)', t.row(c.(f{1})), 'AbsTol', 1e-13, f{1});
                    for g = fieldnames(c.stats.(f{1}))', t.verifyEqual(r.stats.(f{1}).(g{1}), c.stats.(f{1}).(g{1}), 'AbsTol', 1e-13); end
                end
                cs = t.items(c.sens);
                for k = 1:numel(cs), t.verifyEqual(r.sens(k).r, cs{k}.r, 'AbsTol', 1e-9); end
                w = c.sweep;
                s = mns.tolSweep(net, S.R, S.X, [50 0], c.QL, c.QC, c.o.pct, w.tmax, w.nt);
                t.verifyEqual(s.combos, w.combos);
                t.verifyEqual(s.tol(:)', t.row(w.tol), 'AbsTol', 1e-13);
                t.verifyEqual(s.mean(:)', t.row(w.mean), 'AbsTol', 1e-13);
                t.verifyEqual(s.pk(:)', t.row(w.pk), 'AbsTol', 1e-13);
                t.verifyLessThan(t.relerr(s.half_mean, t.row(w.half_mean)), 1e-10);
                t.verifyLessThan(t.relerr(s.half_pk, t.row(w.half_pk)), 1e-10);
            end
        end

        function netlists(t)
            % the text is compared line for line, so an export from the port is
            % the same file the web edition writes
            for c = t.items(t.REF.netlist)
                c = c{1}; X = t.row(c.X); kind = t.row(c.kind); Rser = t.row(c.Rser);
                o = mns.netlistText(X, kind, Rser, c.ZL', c.Zs', c.f0, c.note);
                t.verifyEqual(o.lines, reshape(cellstr(c.lines), 1, []));
                e = mns.nodalCheck(o.lines, c.f0);
                t.verifyEqual(e, c.nodal, 'AbsTol', 1e-12);
                t.verifyEqual(e, o.eta, 'AbsTol', 1e-9, 'nodal analysis against the ABCD cascade');
                t.verifyEqual(mns.ascText(X, kind, Rser, c.ZL', c.Zs', c.f0), c.asc);
                % the schematic: the same SVG file, at natural size and enlarged
                net = struct('X', X, 'kind', kind, 'Rser', Rser, 'comps', mns.comps(X, kind, Rser, c.f0));
                sch = mns.ui.Schematic(net, struct('ZL', c.ZL', 'Zs', c.Zs', 'f0', c.f0));
                t.verifyEqual(sch.svg(), c.svg);
                t.verifyEqual(sch.svg(1.2), c.svgScaled);
                t.verifyEqual(mns.ui.CircuitView.bom(net), strrep(c.bom, char(10), newline));
            end
        end

        function oneProblem(t)
            for c = t.items(t.REF.solve)
                c = c{1}; p = c.p; p.ZL = p.ZL'; p.Zs = p.Zs';
                cf = mns.closedForm(p);
                t.verifyEqual(cf.opt.eta_tot, c.closed.opt, 'AbsTol', 1e-11);
                t.verifyEqual(cf.conj, c.closed.conj, 'AbsTol', 1e-12);
                t.verifyEqual(cf.direct, c.closed.direct, 'AbsTol', 1e-15);
                t.verifyEqual(cf.m.kappa_min, c.closed.kappa, 'RelTol', 1e-14);
                if isempty(c.closed.ceil), t.verifyFalse(cf.ceil.valid); else, t.verifyEqual(cf.ceil.eta_tot, c.closed.ceil, 'AbsTol', 1e-12); end
                ds = mns.designs(p); rd = t.items(c.designs);
                t.verifyEqual(numel(ds), numel(rd));
                for k = 1:min(numel(ds), numel(rd))
                    t.verifyEqual(ds(k).key, rd{k}.key);
                    t.verifyEqual(ds(k).eta_tot, rd{k}.eta_tot, 'AbsTol', 1e-9);
                    rc = t.items(rd{k}.comps);
                    same = strcmp(ds(k).desc, rd{k}.desc) && numel(ds(k).comps) == numel(rc) && all(abs([ds(k).comps.value] - cellfun(@(q) q.value, rc)) <= 1e-5*cellfun(@(q) q.value, rc));
                    if same
                        t.verifyEqual(ds(k).closed_loss, rd{k}.closed_loss, 'AbsTol', 1e-7);
                        t.verifyLessThan(t.relerr(ds(k).bound_loss, t.row(rd{k}.bound_loss)), 1e-7);
                        t.verifyEqual({ds(k).comps.ref}, cellfun(@(q) q.ref, rc, 'UniformOutput', false));
                    else
                        fprintf('  design %s: equal-efficiency alternative %s %s vs %s %s\n', ds(k).key, ds(k).desc, ...
                            mat2str([ds(k).comps.value], 4), rd{k}.desc, mat2str(cellfun(@(q) q.value, rc), 4));
                        t.verifyEqual(p.topo, 'free', 'only unconstrained ladders may differ');
                    end
                end
                g = mns.geodesic(p); r = c.geo;
                for f = {'rms', 'worst', 'over', 'median', 'eta_tot_opt'}, t.verifyEqual(g.(f{1}), r.(f{1}), 'AbsTol', 1e-11, f{1}); end
                for f = {'samples', 'nodesCompared', 'stride', 'nparts'}, t.verifyEqual(g.(f{1}), r.(f{1}), f{1}); end
                t.verifyEqual(numel(g.gridR), r.ngrid);
                m = min(50, numel(g.closed));
                t.verifyEqual(g.closed(1:m), t.row(r.closed), 'AbsTol', 1e-11);
                t.verifyEqual(g.numeric(1:m), t.row(r.numeric), 'AbsTol', 1e-12);
                lv = mns.geoLevel(p, 41, 34);
                t.verifyEqual(lv.eta_tot_opt, c.level.eta_tot_opt, 'AbsTol', 1e-12);
                t.verifyEqual(lv.nparts, c.level.nparts); t.verifyEqual(lv.nodes, c.level.nodes);
            end
        end

        function contourLines(t)
            for c = t.items(t.REF.iso)
                c = c{1}; n = c.n;
                z = single(reshape(t.row(c.z), n, n));
                L = mns.isolines(double(z), t.row(c.xs), t.row(c.ys), t.row(c.levels));
                ref = t.rows(c.seg);
                for k = 1:numel(L)
                    a = reshape(L(k).seg', 1, []);
                    t.verifyEqual(numel(a), numel(ref{k}), sprintf('segments at level %g', L(k).level));
                    if numel(a) == numel(ref{k}), t.verifyEqual(double(a), ref{k}, 'AbsTol', 2e-7); end
                end
            end
        end
    end
end
