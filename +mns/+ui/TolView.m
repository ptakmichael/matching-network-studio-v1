classdef TolView < handle
    %TOLVIEW  Tolerance, Monte Carlo: KPIs, the distribution and cumulative
    %   distribution of efficiency, efficiency versus tolerance, the
    %   sensitivity of each element and the cloud of input impedances on the
    %   Smith chart (mcView of ws_tol.js).

    properties
        Ws
        Chart
        SaveFcn = @mns.ui.CircuitView.askPath
        Drawn = []              % the result on screen (tests read it)
    end
    properties (Access = private)
        None; Body; Grid; KGrid; K = {}; Ax = struct(); ZCard; H = struct()
    end

    methods
        function v = TolView(ws), v.Ws = ws; end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme; P = mns.ui.Plot;
            g = W.grid(page, {'fit', 'fit'}, {'1x'}, 'Padding', 14, 'BackgroundColor', T.BG, 'Scrollable', 'on');
            v.Grid = g;
            v.None = mns.ui.SetStatesView.emptyCard(g, ...
                'No network. Design one in Single load or Load set, then choose it in the panel on the left.');
            v.Body = W.grid(g, {74, 812, 620, 34}, {'1x'}, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            v.KGrid = W.grid(v.Body, {'1x'}, repmat({'1x'}, 1, 6), 'ColumnSpacing', 10, 'BackgroundColor', T.BG);
            for i = 1:6, v.K{i} = W.kpi(v.KGrid); end
            g2 = W.grid(v.Body, {400, 400}, {'1x', '1x'}, 'ColumnSpacing', 12, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            for k = {'h', 'c', 't', 's'}
                [~, c] = W.cardGrid(g2, {'1x'}, {'1x'});
                v.Ax.(k{1}) = P.axes(c);
            end
            [v.ZCard, c] = W.cardGrid(v.Body, {'1x'}, {'1x'});
            v.Chart = mns.ui.SmithChart(c, v.Ws.App, 'PageKey', 'tol__mc');
            b = W.grid(v.Body, {34}, {'fit', '1x'}, 'BackgroundColor', T.BG);
            W.button(b, 'Export samples (.csv)', @() v.exportCsv());
            v.showBody(~isempty(v.Ws.getNet()));
        end

        function render(v)
            % results arrive through plots(); a page mounted after a run draws it here
            if ~isempty(v.Ws.Res) && ~isequal(v.Drawn, v.Ws.Res), v.plots(); end
        end
        function shown(v), v.Ws.picker(); end

        function showBody(v, on)
            if isempty(v.Body), return; end
            mns.ui.W.show(v.None, ~on); mns.ui.W.show(v.Body, on);
        end
        function scrollTo(v, where), scroll(v.Grid, where); end

        function plots(v)
            if isempty(v.Body) || isempty(v.Ws.Res), return; end
            R = v.Ws.Res; r = R.res; sw = R.sw; net = R.net; o = R.o;
            v.Drawn = R; v.showBody(true);
            T = mns.ui.Theme; P = mns.ui.Plot; W = mns.ui.W;
            cfg = v.Ws.App.S.set.cfg;
            if isempty(cfg), lab = '5th percentile'; else, lab = sprintf('%sth percentile', mns.jsnum(cfg.pct)); end
            single = strcmp(R.scope, 'single');
            if single, hb = P.bins(100*r.eta); else, hb = P.bins(100*r.mean, 100*r.pk); end
            yl = 'Cumulative probability (%)';
            % KPIs
            if single
                s = r.stats;
                kp = {'Nominal &eta;<sub>tot</sub> (%)', W.pc(r.nominal.eta_tot); 'Mean (%)', W.pc(s.mean); ...
                    'Standard deviation (%)', W.pc(s.sd); '5th percentile (%)', W.pc(s.p05); 'Minimum (%)', W.pc(s.min)};
                if isfinite(r.yield)
                    kp(end+1, :) = {sprintf('Yield at &eta; %s %s %% (%%)', char(8805), mns.toFixed(100*o.target, 0)), W.pc(r.yield)};
                end
            else
                a = r.stats;
                kp = {'Mean over states, median build (%)', W.pc(a.mean.p50); 'Mean over states, 5th percentile build (%)', W.pc(a.mean.p05); ...
                    [lab ' over states, median build (%)'], W.pc(a.pk.p50); [lab ' over states, 5th percentile build (%)'], W.pc(a.pk.p05)};
            end
            nk = size(kp, 1);
            cw = [repmat({'1x'}, 1, nk), repmat({0}, 1, 6 - nk)];
            if ~isequal(v.KGrid.ColumnWidth, cw), v.KGrid.ColumnWidth = cw; end
            for i = 1:6
                v.K{i}.panel.Visible = i <= nk;
                if i <= nk, v.K{i}.set(kp{i, 1}, kp{i, 2}, false); end
            end
            % the plots are built once for each scope; a run only changes their data
            if ~isfield(v.H, 'scope') || ~strcmp(v.H.scope, R.scope), v.build(R.scope); end
            H = v.H; nm2 = {'Mean over states', [lab ' over states']}; tl = sw.tol(:)';
            if single
                set(H.h1, 'Data', 100*r.eta, 'BinEdges', hb);
                P.style(v.Ax.h, sprintf('Efficiency distribution, %s, %d draws', net.name, r.N), '&eta;<sub>tot</sub> (%)', 'Draws');
                cdf(H.c1, r.eta);
                P.style(v.Ax.c, 'Empirical cumulative distribution of efficiency', '&eta;<sub>tot</sub> (%)', yl);
                tline(H.l1, H.m1, H.t1, sw.mean, sw.half_mean);
            else
                set(H.h1, 'Data', 100*r.mean, 'BinEdges', hb); set(H.h2, 'Data', 100*r.pk, 'BinEdges', hb);
                P.style(v.Ax.h, sprintf('Distribution over builds, %s, %d draws', net.name, r.N), 'Efficiency (%)', 'Builds');
                cdf(H.c1, r.mean); cdf(H.c2, r.pk);
                P.style(v.Ax.c, 'Empirical cumulative distribution over builds', 'Efficiency (%)', yl);
                tline(H.l1, H.m1, H.t1, sw.mean, sw.half_mean); tline(H.l2, H.m2, H.t2, sw.pk, sw.half_pk);
                if ~isequal(H.lg.h.String, nm2), H.lg.h.String = nm2; end
                if ~isequal(H.lg.c.String, nm2), H.lg.c.String = nm2; end
                nt = {'Mean over states, worst build', [lab ' over states, worst build']};
                if ~isequal(H.lg.t.String, nt), H.lg.t.String = nt; end
            end
            v.Ax.h.XLim = hb([1 end]);
            cx = H.c1.XData; if ~single, cx = [cx, H.c2.XData]; end; cx = cx(isfinite(cx));
            v.Ax.c.XLim = [min(cx), max(cx)] + [-1 1]*max(0.02*(max(cx) - min(cx)), 1e-6);
            v.Ax.t.XLim = [tl(1) tl(end)];
            ty = H.l1.YData; if ~single, ty = [ty, H.l2.YData]; end; ty = ty(isfinite(ty));
            v.Ax.t.YLim = [min(ty), max(ty)] + [-1 1]*max(0.05*(max(ty) - min(ty)), 1e-6);
            P.style(v.Ax.t, sprintf('Efficiency versus component tolerance, %d build combinations', sw.combos), ...
                ['Component tolerance ' char(177) ' (%)'], 'Efficiency (%)');
            % sensitivity: correlation of efficiency with each element value
            [~, ix] = sort(abs([r.sens.r])); sens = r.sens(ix); ns = numel(sens);
            set(H.bar, 'XData', 1:ns, 'YData', [sens.r]);
            ax = v.Ax.s; ax.YTick = 1:ns; ax.YTickLabel = {sens.name}; ax.YLim = [0.4, ns + 0.6];
            P.dt(H.bar, {'Element', 'Correlation'}, {{sens.name}, [sens.r]});
            P.style(ax, 'Correlation of efficiency with element value', 'Pearson correlation coefficient', 'Element');
            % input impedance of each draw
            v.ZCard.Visible = single;
            rh = v.Body.RowHeight; rh{3} = 620*single;
            if ~isequal(v.Body.RowHeight, rh), v.Body.RowHeight = rh; end
            if single, v.cloud(r, net); end

            function cdf(h, x)
                [xe, ye] = P.ecdf(x); st = max(1, floor(numel(xe)/1500));
                k = 1:st:numel(xe); [X, Y] = P.stairs(100*xe(k), 100*ye(k));
                set(h, 'XData', X, 'YData', Y);
            end
            function tline(h, m, t, y, half)
                set(h, 'XData', tl, 'YData', 100*y(:)');
                on = isfinite(half);
                set([m t], 'Visible', on);
                if on
                    set(m, 'XData', half, 'YData', 50*y(1));
                    set(t, 'Position', [half, 50*y(1), 0], 'String', ['  ' char(177) mns.toFixed(half, 1) ' %']);
                end
            end
        end

        function f = exportCsv(v, file)
            f = ''; R = v.Ws.Res;
            if isempty(R), return; end
            r = R.res;
            if nargin < 2, file = v.SaveFcn([mns.ui.CircuitView.safeName(['mc_' R.net.name]) '.csv']); end
            if isempty(file) || isequal(file, 0), return; end
            p8 = @(x) mns.jsnum(mns.toPrecision(x, 8));
            if strcmp(R.scope, 'single')
                head = 'Draw,eta_tot (%),eta_loss (%),eta_match (%),Zin real (ohm),Zin imag (ohm)';
                M = [(1:r.N)', 100*r.eta(:), 100*r.eta_loss(:), 100*r.eta_match(:), r.zr(:), r.zi(:)];
            else
                head = 'Build,Mean over states (%),Percentile over states (%),Minimum over states (%)';
                M = [(1:r.N)', 100*r.mean(:), 100*r.pk(:), 100*r.min(:)];
            end
            rows = cell(r.N + 1, 1); rows{1} = head;
            for i = 1:r.N
                rows{i + 1} = strjoin(arrayfun(p8, M(i, :), 'UniformOutput', false), ',');
            end
            mns.ui.CircuitView.writeText(file, [strjoin(rows, newline) newline]);
            f = file;
        end
    end

    methods (Access = private)
        function build(v, scope)
            % the plotted objects of one scope, with empty data
            T = mns.ui.Theme; P = mns.ui.Plot; H = struct('scope', scope);
            for k = {'h', 'c', 't', 's'}, P.clear(v.Ax.(k{1})); end
            single = strcmp(scope, 'single');
            hist = @(c) histogram(v.Ax.h, NaN, 'BinEdges', [0 1], 'FaceColor', c, 'FaceAlpha', 0.72, 'EdgeColor', [1 1 1], 'LineWidth', 0.6*0.75);
            cdf = @(c, d) plot(v.Ax.c, NaN, NaN, d, 'Color', c, 'LineWidth', 2.2*0.75);
            H.h1 = hist(T.BLUE); H.c1 = cdf(T.BLUE, '-');
            [H.l1, H.m1, H.t1] = tline(T.BLUE, '-', 'o');
            H.h2 = gobjects(0); H.c2 = H.h2; H.l2 = H.h2;
            if single
                H.lg.t = P.legend(v.Ax.t, H.l1, {'&eta;<sub>tot</sub>, worst build'});
            else
                H.h2 = hist(T.ORANGE); H.c2 = cdf(T.ORANGE, '--');
                [H.l2, H.m2, H.t2] = tline(T.ORANGE, '--', 's');
                H.lg.h = P.legend(v.Ax.h, [H.h1 H.h2], {'', ''});
                H.lg.c = P.legend(v.Ax.c, [H.c1 H.c2], {'', ''});
                H.lg.t = P.legend(v.Ax.t, [H.l1 H.l2], {'', ''});
            end
            H.bar = barh(v.Ax.s, 1, 0, 0.8, 'FaceColor', T.BLUE, 'EdgeColor', 'none');
            v.Ax.s.YGrid = 'off';
            v.H = H;
            function [l, m, t] = tline(c, d, sym)
                ax = v.Ax.t;
                l = plot(ax, NaN, NaN, d, 'Color', c, 'LineWidth', 2.4*0.75);
                m = plot(ax, NaN, NaN, sym, 'MarkerSize', 11*0.75, 'MarkerFaceColor', [1 1 1], 'MarkerEdgeColor', c, ...
                    'LineWidth', 2.4*0.75, 'HandleVisibility', 'off');
                t = text(ax, NaN, NaN, '', 'FontName', T.FONT, 'FontSize', 14*0.75, 'Color', T.INK, ...
                    'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'left');
            end
        end
        function cloud(v, r, net)
            % at most 2500 draws, coloured by their efficiency
            Z0 = net.p.Z0; N = min(r.N, 2500); st = max(1, floor(r.N/N)); idx = 1:st:r.N;
            g = mns.z2gamma(r.zr(idx), r.zi(idx), Z0); X = g(:, 1)'; Y = g(:, 2)'; C = 100*r.eta(idx)';
            hover = struct('gx', num2cell(X), 'gy', num2cell(Y), 'title', arrayfun(@(i) sprintf('Draw %d', i), idx, 'UniformOutput', false), ...
                'rows', arrayfun(@(e) {'\eta_{tot} of draw', [mns.ui.W.pc(e) ' %']}, r.eta(idx)', 'UniformOutput', false));
            C1 = mns.ui.Common;
            traces = C1.pathTraces(net, Z0, true, false);
            [t, a, h] = C1.pointTrace([net.p.Zs(1), -net.p.Zs(2)], Z0, 'Z<sub>s</sub>*', 'symbol', 'star', 'size', 17);
            traces(end+1) = mns.ui.tr(X, Y, 'mode', 'markers', 'markerSize', 6, 'markerColor', C);
            traces(end+1) = t;
            p = net.p; p.ZL = net.ZL;
            prob = struct('ZL', net.ZL, 'Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'Z0', Z0);
            v.Chart.set('title', ['Input impedance of each draw, ' net.name], 'Z0', Z0, 'traces', traces, ...
                'hover', [hover h], 'annotations', a, 'problem', prob, 'legendRows', 0);
            xs = sort(X); ys = sort(Y); q = @(a, f) a(floor(f*(numel(a) - 1)) + 1);
            m = max([q(xs, 0.995) - q(xs, 0.005), q(ys, 0.995) - q(ys, 0.005), 0.02])*0.3;
            v.Chart.zoomTo([q(xs, 0.005) - m, q(xs, 0.995) + m, q(ys, 0.005) - m, q(ys, 0.995) + m]);
            lo = min(C); hi = max(C); st2 = max((hi - lo)/8, 1e-6); p10 = 10^floor(log10(st2));
            tk = ceil(st2/p10)*p10; ticks = [];
            tt = ceil(lo/tk)*tk;
            while tt <= hi, ticks(end+1) = tt; tt = tt + tk; end %#ok<AGROW>
            v.Chart.setLayers([]);
            v.Chart.bar(struct('lo', lo, 'hi', hi, 'ticks', ticks, 'dec', max(0, -floor(log10(tk))), 'steps', 0, 'title', '&eta;<sub>tot</sub> (%)'));
        end
    end
end
