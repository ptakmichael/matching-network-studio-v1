classdef DesignView < handle
    %DESIGNVIEW  Single load, Networks: the Smith chart with the paths, the KPIs,
    %   the table of networks, the closed-form references and the Dijkstra grid
    %   study (port of tab_design.js).

    properties
        App
        Chart
        Opts = struct('all', false, 'geo', false, 'nodes', false)
    end
    properties (Access = private)
        K = {}; NetTab; RefTab; GridTab; GridNote; GAx; GPanel; Right; GH = struct(); SmithKey = []
    end

    methods
        function v = DesignView(app), v.App = app; end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme;
            g = W.grid(page, {'1x'}, {'1.05x', '1x'}, 'Padding', 14, 'ColumnSpacing', 12, 'BackgroundColor', T.BG);
            % left: the chart
            [~, lg] = W.cardGrid(g, {34, '1x'}, {'1x'}, 'RowSpacing', 6);
            tb = W.grid(lg, {34}, {'fit', 'fit', 'fit', '1x', 'fit', 'fit'}, 'ColumnSpacing', 16);
            W.check(tb, 'All networks', false, @(x) v.opt('all', x));
            W.check(tb, 'Dijkstra path', false, @(x) v.opt('geo', x));
            W.check(tb, 'Grid nodes', false, @(x) v.opt('nodes', x));
            b = W.button(tb, 'Zoom to path', @() v.zoomPath()); W.place(b, 1, 5);
            b = W.button(tb, 'Full chart', @() v.Chart.reset()); W.place(b, 1, 6);
            v.Chart = mns.ui.SmithChart(lg, v.App, 'PageKey', 'single__design');
            W.place(v.Chart.Box, 2, 1);
            % right: scrolling column of cards
            r = uigridlayout(g, 'Scrollable', 'on', 'ColumnWidth', {'1x'}, 'RowHeight', {74, 'fit', 'fit', 'fit'}, ...
                'Padding', 0, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            v.Right = r;
            kg = W.grid(r, {'1x'}, {'1x', '1x', '1x', '1x'}, 'ColumnSpacing', 10, 'BackgroundColor', T.BG);
            for i = 1:4, v.K{i} = W.kpi(kg); end
            [~, c] = W.cardGrid(r, {22, 'fit'}, {'1x'});
            W.h3(c, 'Networks');
            v.NetTab = mns.ui.Table(c, 'OnRow', @(r) v.rowClicked(r));
            [~, c] = W.cardGrid(r, {22, 'fit'}, {'1x'});
            W.h3(c, 'Any LC ladder, closed form');
            v.RefTab = mns.ui.Table(c);
            [~, c] = W.cardGrid(r, {22, 'fit', 'fit', 340}, {'1x'});
            W.h3(c, 'Dijkstra network at each grid');
            v.GridNote = W.note(c, '');
            v.GridTab = mns.ui.Table(c);
            [v.GAx, v.GPanel] = mns.ui.Plot.axes(c);
            v.GPanel.Visible = 'off';
        end

        function render(v)
            v.drawKpis(); v.drawTable(); v.drawGrid(); v.drawSmith();
        end
    end

    methods (Access = private)
        function opt(v, k, x), v.Opts.(k) = x; v.drawSmith(); end

        function zoomPath(v)
            n = v.App.S.single.active; if isempty(n), return; end
            Z = [n.ZL; n.Zin; n.p.Zs(1), -n.p.Zs(2)];
            g = mns.z2gamma(Z(:, 1), Z(:, 2), n.p.Z0);
            x0 = min(g(:, 1)); x1 = max(g(:, 1)); y0 = min(g(:, 2)); y1 = max(g(:, 2));
            m = max([x1 - x0, y1 - y0, 0.02])*0.14;
            v.Chart.zoomTo([x0 - m, x1 + m, y0 - m, y1 + m]);
        end

        function drawSmith(v)
            s = v.App.S.single; n = s.active;
            if ~isempty(n), p = n.p; else, p = s.p; end
            if isempty(p), return; end
            Z0 = p.Z0; T = mns.ui.Theme; C = mns.ui.Common;
            traces = mns.ui.tr([], []); traces(1) = []; hover = struct('gx', {}, 'gy', {}, 'title', {}, 'rows', {});
            ann = struct('x', {}, 'y', {}, 'text', {}, 'showarrow', {}, 'ax', {}, 'ay', {}, 'size', {}, 'bg', {}, 'border', {});
            if v.Opts.all
                for m = s.nets
                    if ~isempty(n) && strcmp(m.id, n.id), continue; end
                    [t, h] = C.pathTraces(m, Z0, false); traces = [traces t]; hover = [hover h]; %#ok<AGROW>
                end
            end
            if v.Opts.nodes && ~isempty(s.geo)
                g = s.geo; q = mns.z2gamma(double(g.gridR(:)), double(g.gridX(:)), Z0);
                nm = sprintf('Grid nodes, %d %s %d', g.nu, char(215), g.nt);
                if g.stride > 1, nm = sprintf('%s, 1 in %d shown', nm, g.stride^2); end
                traces(end+1) = mns.ui.tr(q(:, 1), q(:, 2), 'mode', 'markers', 'markerSize', 2.6, 'markerColor', [0.157 0.196 0.255], ...
                    'name', nm, 'showlegend', true);
            end
            if v.Opts.geo && ~isempty(s.geo) && ~isempty(s.geo.path)
                q = mns.z2gamma(s.geo.path(:, 1), s.geo.path(:, 2), Z0);
                traces(end+1) = mns.ui.tr(q(:, 1), q(:, 2), 'lineColor', T.CINK, 'lineWidth', 2, 'dash', 'dot', 'name', 'Dijkstra path', 'showlegend', true);
                for i = 1:2:size(q, 1), hover(end+1) = struct('gx', q(i, 1), 'gy', q(i, 2), 'title', 'Dijkstra path', 'rows', {{}}); end %#ok<AGROW>
            end
            if ~isempty(n)
                [t, h, a] = C.pathTraces(n, Z0); traces = [traces t]; hover = [hover h]; ann = [ann a];
            end
            if ~isempty(n), zl = n.ZL; else, zl = p.ZL; end
            [t1, a1, h1] = C.pointTrace(zl, Z0, 'Z<sub>L</sub>', 'color', T.CINK, 'ax', 30, 'ay', -26, 'title', 'Load impedance');
            [t2, a2, h2] = C.pointTrace([p.Zs(1), -p.Zs(2)], Z0, 'Z<sub>s</sub>*', 'color', T.CINK, 'symbol', 'star', 'size', 17, ...
                'ax', 30, 'ay', 28, 'title', 'Conjugate of the source impedance');
            traces = [traces t1 t2]; ann = [ann a1 a2]; hover = [hover h1 h2];
            if ~isempty(n)
                st = C.styleOf(n);
                [t3, a3, h3] = C.pointTrace(n.Zin, Z0, 'Z<sub>in</sub>', 'color', st.color, 'ax', -34, 'ay', 28, ...
                    'title', 'Input impedance', 'rows', {'\eta_{tot}', [mns.ui.W.pc(n.eta_tot) ' %']});
                traces = [traces t3]; ann = [ann a3]; hover = [hover h3];
            end
            if ~isempty(n), ttl = ['Impedance trajectory: ' n.name ', ']; else, ttl = 'Impedance trajectory, '; end
            ttl = [ttl sprintf('Z<sub>0</sub> = %s %s', mns.jsnum(mns.toPrecision(p.Z0, 5)), char(937))];
            legendRows = 2*(v.Opts.all || v.Opts.geo || v.Opts.nodes);
            prob = struct('ZL', zl, 'Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'Z0', Z0);
            v.Chart.set('title', ttl, 'Z0', Z0, 'traces', traces, 'hover', hover, 'annotations', ann, 'problem', prob, 'legendRows', legendRows);
        end

        function drawKpis(v)
            n = v.App.S.single.active; W = mns.ui.W; O = char(937);
            if isempty(n)
                for i = 1:4, v.K{i}.panel.Visible = 'off'; end
                return;
            end
            for i = 1:4, v.K{i}.panel.Visible = 'on'; end
            v.K{1}.set('&eta;<sub>tot</sub> (%)', W.pc(n.eta_tot), false);
            v.K{2}.set('&eta;<sub>loss</sub> (%)', W.pc(n.eta_loss), false);
            v.K{3}.set('&eta;<sub>match</sub> (%)', W.pc(n.eta_match), false);
            v.K{4}.set(['Z<sub>in</sub> (' O ')'], W.zfmt(n.Zin), true);
        end

        function drawTable(v)
            s = v.App.S.single; W = mns.ui.W; O = char(937);
            nets = s.nets; rows = cell(numel(nets), 6); act = 0;
            for i = 1:numel(nets)
                q = nets(i);
                rows(i, :) = {q.name, q.desc, W.pc(q.eta_tot), W.pc(q.eta_loss), W.pc(q.eta_match), W.zfmt(q.Zin)};
                if ~isempty(s.active) && strcmp(s.active.id, q.id), act = i; end
            end
            v.NetTab.set({'Network', 'Elements, from load', '&eta;<sub>tot</sub> (%)', '&eta;<sub>loss</sub> (%)', ...
                '&eta;<sub>match</sub> (%)', ['Z<sub>in</sub> (' O ')']}, rows, 'align', 'llrrrr', 'active', act);
            c = s.closed;
            v.RefTab.Grid.Visible = ~isempty(c);
            if isempty(c), v.RefTab.Grid.Parent.RowHeight{2} = 0; return; end
            v.RefTab.Grid.Parent.RowHeight{2} = 'fit';
            p = s.p;
            if c.ceil.valid, ub = {W.pc(c.ceil.eta_tot), W.zfmt(c.ceil.Zin)};
            else
                if p.ZL(2) >= 0, q = 'Q<sub>C</sub>'; else, q = 'Q<sub>L</sub>'; end
                ub = {['Not valid: load X/R is above ' q], ''};
            end
            rows = {'No network', W.pc(c.direct), W.zfmt(p.ZL); 'Conjugate match', W.pc(c.conj), W.zfmt([p.Zs(1), -p.Zs(2)]); ...
                'Efficiency limit (any LC ladder)', W.pc(c.opt.eta_tot), W.zfmt(c.opt.Zin); 'Upper bound (mn_bound)', ub{1}, ub{2}};
            v.RefTab.set({'Quantity', '&eta;<sub>tot</sub> (%)', ['Z<sub>in</sub> (' O ')']}, rows, 'align', 'lrr');
        end

        function drawGrid(v)
            s = v.App.S.single; n = v.App.gridN(); W = mns.ui.W;
            lv = s.geoLevels;
            if ~isempty(lv), [~, o] = sort([lv.nu]); lv = lv(o); end
            v.GPanel.Visible = numel(lv) >= 2;
            v.GPanel.Parent.RowHeight{4} = 340*(numel(lv) >= 2);
            if isempty(lv)
                v.GridNote.Text = sprintf('Computing on the %d-point grid.', n);
                v.GridNote.Visible = 'on'; v.GridTab.Grid.Visible = 'off';
                v.GPanel.Parent.RowHeight{2} = 'fit'; v.GPanel.Parent.RowHeight{3} = 0;
                return;
            end
            v.GridNote.Visible = 'off'; v.GridTab.Grid.Visible = 'on';
            v.GPanel.Parent.RowHeight{2} = 0; v.GPanel.Parent.RowHeight{3} = 'fit';
            if numel(lv) >= 2, v.convergence(lv, n); end
            rows = cell(numel(lv), 7); act = 0;
            for i = 1:numel(lv)
                l = lv(i); mark = ''; if l.nu == n, mark = [' ' char(9666)]; act = i; end
                if isempty(l.counts), cn = {'', '', '', ''}; else, cn = arrayfun(@num2str, [l.counts.sL l.counts.sC l.counts.pL l.counts.pC], 'UniformOutput', false); end
                rows(i, :) = [{sprintf('%d %s %d%s', l.nu, char(215), l.nt, mark), num2str(l.nparts)}, cn, {W.pc(l.eta_exact)}];
            end
            foot = cell(0, 7);
            if ~isempty(s.nets)
                b = [];
                for q = s.nets
                    if isempty(b) || q.eta_tot > b.eta_tot + 1e-9 || (abs(q.eta_tot - b.eta_tot) <= 1e-9 && numel(q.X) < numel(b.X)), b = q; end
                end
                foot(end+1, :) = {'Best network found', num2str(numel(b.X)), b.desc, '', '', '', W.pc(b.eta_tot)};
            end
            if ~isempty(s.closed)
                foot(end+1, :) = {'Efficiency limit', '', '', '', '', '', W.pc(s.closed.opt.eta_tot)};
            end
            v.GridTab.set({'Grid', 'Elements', 'Ls', 'Cs', 'Lp', 'Cp', '&eta;<sub>tot</sub> (%)'}, [rows; foot], 'align', 'lrrrrrr', ...
                'active', act, 'foot', size(foot, 1));
        end

        function convergence(v, lv, n)
            % eta_tot of the grid solution against grid size, with the limit it
            % converges to; the plot is built once and then only its data change
            ax = v.GAx; T = mns.ui.Theme; P = mns.ui.Plot;
            xs = [lv.nu]; y = 100*[lv.eta_exact]; sel = xs == n;
            if ~isfield(v.GH, 'line')
                v.GH.line = plot(ax, NaN, NaN, '-', 'Color', T.BLUE, 'LineWidth', 1.8);
                v.GH.pts = scatter(ax, NaN, NaN, 0.75^2*81, T.BLUE, 'filled', 'MarkerEdgeColor', [1 1 1], 'HandleVisibility', 'off');
                v.GH.sel = scatter(ax, NaN, NaN, 0.75^2*169, T.ORANGE, 'filled', 'MarkerEdgeColor', [1 1 1], 'HandleVisibility', 'off');
                v.GH.lim = plot(ax, [35 420], [NaN NaN], '--', 'Color', T.CINK, 'LineWidth', 1.5);
                ax.XScale = 'log'; ax.XLim = [35 420];
                P.style(ax, 'Dijkstra network \eta_{tot} versus grid size', 'Grid points along ln R (log scale)', '\eta_{tot} (%)');
                P.legend(ax, [v.GH.line v.GH.lim], {'Dijkstra network', 'Efficiency limit'});
            end
            set(v.GH.line, 'XData', xs, 'YData', y);
            set(v.GH.pts, 'XData', xs(~sel), 'YData', y(~sel));
            set(v.GH.sel, 'XData', xs(sel), 'YData', y(sel));
            s = v.App.S.single;
            if isempty(s.closed), v.GH.lim.YData = [NaN NaN]; else, v.GH.lim.YData = 100*s.closed.opt.eta_tot*[1 1]; end
            if ~isequal(ax.XTick, xs), ax.XTick = xs; ax.XTickLabel = arrayfun(@num2str, xs, 'UniformOutput', false); end
        end

        function rowClicked(v, r)
            nets = v.App.S.single.nets;
            if r <= numel(nets), v.App.ws('single').activate(nets(r)); end
        end
    end
end
