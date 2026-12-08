classdef GuiTest < matlab.uitest.TestCase
    %GUITEST  The application driven as a user drives it: typing into fields,
    %   pressing buttons and tabs, choosing from lists. Every workflow is run
    %   from end to end and its results are checked against the engine (whose
    %   own agreement with the web edition EngineParityTest and
    %   WorkflowParityTest check). Also: input errors, cancelling, the grid
    %   control, exports, leaks of graphics objects and timers, and how long
    %   the interface is busy.
    %
    %   The tests share one window and run in order. Timings are printed.

    properties
        App
    end

    methods (TestClassSetup)
        function launch(t)
            % default inputs; the user's saved inputs come back at the end
            c = qa.cleanPrefs(); t.addTeardown(@() delete(c));
            t0 = tic;
            t.App = MNStudio();
            t.addTeardown(@() delete(t.App));
            fprintf('  window ready in %.1f s\n', toc(t0));
            t.waitSolved(120);
            fprintf('  first solve done %.1f s after launch\n', toc(t0));
        end
    end

    methods (Test)
        % ------------------------------------------------------ Single load
        function t01_startupSolve(t)
            % the default problem is solved at start, with the networks of the engine
            app = t.App;
            t.verifyMatches(app.statusOf('single').text, '^Solved in');
            t.verifyNetsMatchEngine();
            t.verifyNotEmpty(app.S.single.active, 'a network is selected');
            t.verifyNotEmpty(app.S.single.closed, 'closed forms');
            t.waitFor(@() ~isempty(app.S.single.geo), 60, 'the Dijkstra solution');
            t.verifyGreaterThan(app.S.single.geo.eta_tot_opt, 0);
        end

        function t02_typedInputsSolve(t)
            % new load, order and topology, typed and chosen, then Solve
            w = t.App.ws('single');
            t.type(w.F.zlr, '25'); t.type(w.F.zlx, '-40');
            t.verifyEqual(w.F.stale.Visible, matlab.lang.OnOffSwitchState.on, 'stale note after an edit');
            t.type(w.F.n, '2-3'); t.choose(w.F.topo, 'Low-pass');
            t.press(w.F.solve); t.waitSolved(60);
            p = t.App.S.single.p;
            t.verifyEqual(p.ZL, [25 -40]); t.verifyEqual(p.N, '2-3'); t.verifyEqual(p.topo, 'lowpass');
            t.verifyEqual(w.F.stale.Visible, matlab.lang.OnOffSwitchState.off, 'no stale note after solving');
            t.verifyNetsMatchEngine();
            t.verifyEqual(sort(unique({t.App.S.single.nets.topo})), {'lowpass'});
        end

        function t03_inputErrors(t)
            % bad inputs give a message and keep the last results
            w = t.App.ws('single'); before = t.App.S.single.nets;
            cases = {'zlr', '0', 'Load resistance must be above 0'; 'zlr', 'abc', 'Enter a number'; ...
                'n', '13', 'must be 12 or less'; 'n', '0', 'at least 1'; 'n', 'x', 'not a valid element count'};
            for i = 1:size(cases, 1)
                old = w.F.(cases{i, 1}).Value;
                t.type(w.F.(cases{i, 1}), cases{i, 2}); t.press(w.F.solve); t.settle();
                t.verifyNotEmpty(w.F.err.Text, sprintf('message for %s = %s', cases{i, 1}, cases{i, 2}));
                if ~isempty(cases{i, 3}), t.verifySubstring(w.F.err.Text, cases{i, 3}); end
                t.verifyEqual(numel(t.App.S.single.nets), numel(before), 'results kept');
                t.type(w.F.(cases{i, 1}), old);
            end
            t.press(w.F.solve); t.waitSolved(60);
            t.verifyEmpty(w.F.err.Text, 'the message goes with a good solve');
        end

        function t04_pagesOfSingle(t)
            % every page of Single load draws, the maps compute, the circuit exports
            app = t.App; nav = app.navTargets(); w = app.ws('single');
            t.click(nav.pages.maps);
            mv = w.views(2).view;
            t.waitFor(@() ~mv.busy(), 60, 'the efficiency maps');
            t.verifyAxesDrawn();
            t.click(nav.pages.circuit); t.settle();
            cv = w.views(3).view;
            d = tempname; mkdir(d); t.addTeardown(@() rmdir(d, 's'));
            for k = {'cir', 'asc', 'svg', 'csv', 'png'}
                f = cv.export(k{1}, fullfile(d, ['net.' k{1}]));
                t.verifyTrue(isfile(f), ['export ' k{1}]);
                s = dir(f); t.verifyGreaterThan(s.bytes, 100, ['export ' k{1} ' size']);
            end
            txt = fileread(fullfile(d, 'net.cir'));
            t.verifySubstring(txt, '.end', 'SPICE netlist ends with .end');
            t.click(nav.pages.design); t.settle();
            % choosing another network makes it the active one
            nets = app.S.single.nets; k = numel(nets);
            w.activate(nets(k)); t.settle();
            t.verifyEqual(app.S.single.active.id, nets(k).id);
        end

        function t05_cancel(t)
            % Cancel stops a long solve: nothing arrives afterwards, and the
            % pool is free soon for the next solve. (The click is made by the
            % button's own callback: the test framework's press waits until the
            % application is idle, which a streaming solve never is.)
            app = t.App; w = app.ws('single'); nav = app.navTargets();
            t.type(w.F.n, '9-10'); t.choose(w.F.topo, 'All');
            t.press(w.F.solve); pause(1); drawnow;
            t.verifyTrue(w.Compute.Busy, 'solving');
            t.verifyEqual(nav.cancel.Visible, matlab.lang.OnOffSwitchState.on, 'Cancel is offered');
            feval(nav.cancel.ButtonPushedFcn, nav.cancel, []); t.settle();
            t.verifyEqual(app.statusOf('single').text, 'Cancelled');
            t.verifyFalse(w.Compute.Busy);
            t.verifyEqual(nav.cancel.Visible, matlab.lang.OnOffSwitchState.off, 'Cancel goes');
            n = numel(app.S.single.nets); pause(3); drawnow;
            t.verifyEqual(numel(app.S.single.nets), n, 'no networks after cancelling');
            t.type(w.F.n, '2-4'); c = tic; t.press(w.F.solve); t.waitSolved(90);
            fprintf('  solve right after a cancel: %.1f s\n', toc(c));
            t.verifyLessThan(toc(c), 15, 'the cancelled searches do not hold the pool');
            t.verifyNetsMatchEngine();
        end

        % --------------------------------------------------------- Load set
        function t06_loadSet(t)
            % a range of states, the default methods, every page, the CSV
            app = t.App; nav = app.navTargets();
            t.click(nav.tabs.set); w = app.ws('set'); nav = app.navTargets();
            t.press(w.F.mode.buttons(2));
            t.type(w.F.rn, '7'); t.press(w.F.make); t.settle();
            t.verifyEqual(app.S.set.data.n, 49, '7 x 7 states');
            t.verifyEqual(w.F.go.Enable, matlab.lang.OnOffSwitchState.on);
            t0 = tic; t.press(w.F.go);
            t.waitFor(@() ~w.busy() && ~isempty(app.S.set.limits), 180, 'the load set designs');
            fprintf('  load set designed in %.1f s\n', toc(t0));
            s = app.S.set; cfg = s.cfg;
            methods = cellfun(@(q) q, {s.nets.method}, 'UniformOutput', false);
            % the engine on the same states, configuration and methods
            S = struct('R', s.data.R, 'X', s.data.X, 'n', s.data.n, 'nominal', s.data.nominal);
            out = {};
            for i = 1:numel(methods)
                out{end+1} = mns.designSet(S, cfg, methods{i}, out, @(~) []); %#ok<AGROW>
                t.verifyEqual(s.nets(i).X, out{i}.X, sprintf('network of %s', methods{i}));
            end
            t.verifyEqual(s.limits, mns.setLimits(S, cfg.Zs, cfg.QL, cfg.QC), 'closed-form limits', 'RelTol', 1e-12);
            for v = {'states', 'designs', 'smith', 'circuit'}
                t.click(nav.pages.(v{1})); t.settle(); t.verifyAxesDrawn();
            end
            f = w.views(2).view.exportCsv([tempname '.csv']); t.addTeardown(@() delete(f));
            L = splitlines(strtrim(fileread(f)));
            t.verifyEqual(numel(L), s.data.n + 1, 'one row per state and a header');
        end

        % -------------------------------------------------------- Tolerance
        function t07_tolerance(t)
            % Monte Carlo on the load set's network and on a Single load one
            app = t.App; nav = app.navTargets(); w = app.ws('tol');
            t.click(nav.tabs.tol);
            t.waitFor(@() ~w.busy() && ~isempty(w.Res), 60, 'the Monte Carlo');
            t.verifyMcMatchesEngine();
            % one tolerance per element, then a wrong count
            n = w.getNet(); k = numel(n.X);
            t.type(w.F.tol, strjoin(repmat({'3'}, 1, k + 1), ', ')); t.settle();
            t.verifySubstring(w.F.err.Text, sprintf('%d values', k));
            t.type(w.F.tol, strjoin(repmat({'3'}, 1, k), ', '));
            t.waitFor(@() ~w.busy(), 60, 'the Monte Carlo'); t.verifyEmpty(w.F.err.Text);
            t.verifyMcMatchesEngine();
            % a network of Single load, its own load only
            items = w.F.net.ItemsData; i = find(~startsWith(items, 'm'), 1);
            t.choose(w.F.net, w.F.net.Items{i});
            t.waitFor(@() ~w.busy() && strcmp(w.Res.net.id, items{i}), 60, 'the Monte Carlo');
            t.verifyEqual(w.F.scope.ItemsData, {'single'});
            t.verifyMcMatchesEngine();
            f = w.views(1).view.exportCsv([tempname '.csv']); t.addTeardown(@() delete(f));
            t.verifyGreaterThan(numel(splitlines(fileread(f))), 100);
            t.verifyAxesDrawn();
        end

        % ----------------------------------------------------------- Limits
        function t08_limits(t)
            % the map equals the engine's; a picked load is designed in Single load
            app = t.App; nav = app.navTargets(); w = app.ws('limits');
            t0 = tic; t.click(nav.tabs.limits);
            n = app.gridN();
            t.waitFor(@() ~isempty(w.Base) && w.Base.n == n && ~w.busy(), 120, 'the Limits map');
            fprintf('  Limits map %d x %d in %.1f s\n', n, n, toc(t0));
            p = app.readEnv();
            L = mns.limitsRows(struct('Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'Z0', p.Z0), -1.03, 1.03, -1.03, 1.03, n, 1, n);
            t.verifyEqual(w.Base.tot, L.tot); t.verifyEqual(w.Base.kind, L.kind);
            t.verifyAxesDrawn();
            for q = {'loss', 'match', 'kind', 'tot'}
                b = w.F.q.buttons(strcmp(w.F.q.values, q{1}));
                t.press(b); t.settle();
                t.verifyEqual(w.O.q, q{1});
            end
            w.select(0.3, 0.4); t.settle();
            t.verifyNotEmpty(w.Pick);
            ZL = w.Pick.ZL;
            t.press(w.F.go); t.waitSolved(90);
            t.verifyEqual(app.S.single.p.ZL, str2double({mns.jsnum(mns.toPrecision(ZL(1), 7)), mns.jsnum(mns.toPrecision(ZL(2), 7))}));
            t.verifyNetsMatchEngine();
        end

        function t09_gridControl(t)
            % the grid in the top bar sets the Limits map and the Dijkstra grid
            app = t.App; nav = app.navTargets(); w = app.ws('limits');
            t.click(nav.tabs.limits);
            t.drag(nav.grid, find(app.GRID_STOPS == app.gridN()) - 1, 1);   % 61 x 61
            t.waitFor(@() ~isempty(w.Base) && w.Base.n == 61 && ~w.busy(), 60, 'the 61 x 61 map');
            t.verifyEqual(app.gridN(), 61);
            t.drag(nav.grid, 1, 4);                           % back to 181
            t.waitFor(@() ~isempty(w.Base) && w.Base.n == 181 && ~w.busy(), 120, 'the 181 x 181 map');
        end

        % ------------------------------------------- robustness and speed
        function t10_noLeaks(t)
            % repeated work does not pile up graphics objects, timers or listeners
            app = t.App; nav = app.navTargets(); w = app.ws('single');
            t.click(nav.tabs.single); nav = app.navTargets(); t.click(nav.pages.design);
            cycle = @() t.cycle(nav, w);
            cycle(); cycle();
            g0 = numel(findall(app.Fig)); tm0 = numel(timerfindall);
            for k = 1:3, cycle(); end
            g1 = numel(findall(app.Fig)); tm1 = numel(timerfindall);
            fprintf('  graphics objects %d -> %d, timers %d -> %d over 3 cycles\n', g0, g1, tm0, tm1);
            t.verifyLessThanOrEqual(g1 - g0, 0.02*g0, 'graphics objects');
            t.verifyLessThanOrEqual(tm1, tm0, 'timers');
        end

        function t11_responsiveness(t)
            % with nothing computing, every tab and page answers a click
            % quickly: the time from the click to the page drawn. (Clicks go
            % through the overlays' own callbacks, so the test framework's
            % overhead is not counted.)
            app = t.App; nav = app.navTargets();
            m = qa.LagMonitor;
            times = []; names = {};
            for r = 1:2
                for ws = {'single', 'set', 'tol', 'limits'}
                    [times(end+1), names{end+1}] = t.timedClick(nav.tabs.(ws{1}), ws{1}); %#ok<AGROW>
                    t.waitFor(@() ~t.anyBusy(), 120, 'the work started by the tab');
                    nav = app.navTargets();
                    for pg = fieldnames(nav.pages)'
                        [times(end+1), names{end+1}] = t.timedClick(nav.pages.(pg{1}), [ws{1} '/' pg{1}]); %#ok<AGROW>
                        t.waitFor(@() ~t.anyBusy(), 120, 'the work started by the page');
                    end
                end
            end
            r = m.stop();
            h = numel(times)/2; T2 = times(h+1:end);
            [mx, i] = max(T2);
            fprintf('  tab and page switches, second round: median %.2f s, slowest %.2f s (%s)\n', median(T2), mx, names{h + i});
            for k = 1:h, fprintf('    %-18s first %.2f s, again %.2f s\n', names{k}, times(k), times(h + k)); end
            t.verifyLessThan(median(T2), 0.5, 'median switch, second round');
            t.verifyLessThan(mx, 1.5, 'slowest switch, second round');
        end
    end

    methods
        % -------------------------------------------------------- helpers
        function [dt, name] = timedClick(t, h, name)
            c = tic; feval(h.ImageClickedFcn, h, []); t.App.flushRender(); drawnow; dt = toc(c);
        end
        function click(t, h)
            % a click on a tab overlay (an image) or a button
            try
                t.press(h);
            catch
                feval(h.ImageClickedFcn, h, []);
            end
            t.settle();
        end
        function settle(t)
            drawnow; pause(0.15); drawnow; t.App.flushRender(); drawnow;
        end
        function waitFor(t, cond, tmax, what)
            t0 = tic;
            while ~cond()
                if toc(t0) > tmax, t.assertFail(sprintf('Timed out after %g s waiting for %s.', tmax, what)); end
                pause(0.05);
            end
            t.settle();
        end
        function waitSolved(t, tmax)
            app = t.App;
            t.waitFor(@() isempty(app.statusOf('single').frac) && ~app.ws('single').Compute.Busy ...
                && ~isempty(regexp(app.statusOf('single').text, '^Solved|^Stopped|^Cancelled', 'once')), tmax, 'the Single load solve');
        end
        function tf = anyBusy(t)
            tf = false;
            for i = 1:numel(t.App.WS)
                w = t.App.WS{i};
                if ismethod(w, 'busy') && w.busy(), tf = true; return; end
            end
        end
        function verifyNetsMatchEngine(t)
            % the networks shown, in order, are those of mns.designs
            p = t.App.S.single.p; ref = mns.designs(p); got = t.App.S.single.nets;
            t.verifyEqual(numel(got), numel(ref), 'number of networks');
            for i = 1:min(numel(ref), numel(got))
                t.verifyEqual(got(i).X, ref(i).X, sprintf('network %d values', i));
                t.verifyEqual(got(i).kind, ref(i).kind, sprintf('network %d types', i));
                t.verifyEqual(got(i).eta_tot, ref(i).eta_tot, sprintf('network %d efficiency', i));
            end
        end
        function verifyMcMatchesEngine(t)
            % the Monte Carlo shown is that of the engine, draw for draw
            R = t.App.ws('tol').Res; n = R.net; o = R.o;
            net = struct('X', n.X, 'kind', n.kind, 'Rser', n.Rser);
            if strcmp(R.scope, 'set')
                ref = mns.mcSet(net, t.App.S.set.data.R, t.App.S.set.data.X, n.p.Zs, n.p.QL, n.p.QC, o);
            else
                ref = mns.mcSingle(net, n.ZL, n.p.Zs, o);
            end
            t.verifyEqual(R.res, ref, 'Monte Carlo results');
        end
        function verifyAxesDrawn(t)
            % the page shown has at least one chart with something drawn
            ax = findobj(t.App.Fig, 'Type', 'axes', 'Visible', 'on');
            ax = ax(arrayfun(@(a) strcmp(a.Parent.Visible, 'on') && ~isempty(a.Children), ax));
            t.verifyNotEmpty(ax, 'a chart with content');
        end
        function cycle(t, nav, w)
            t.press(w.F.solve); t.waitSolved(90);
            t.click(nav.pages.maps); t.waitFor(@() ~w.views(2).view.busy(), 60, 'maps');
            t.click(nav.pages.circuit); t.click(nav.pages.design);
        end
    end
end
