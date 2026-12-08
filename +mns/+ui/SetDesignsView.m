classdef SetDesignsView < handle
    %SETDESIGNSVIEW  Load set, Designs: the table of networks with the limit,
    %   efficiency by method, its cumulative distribution and histogram over the
    %   states, and the efficiency of the selected network over the load plane
    %   (designsView of ws_set.js).

    properties
        Ws
        Tab                     % the networks table (tests read it)
        SaveFcn = @mns.ui.CircuitView.askPath
    end
    properties (Access = private)
        None; NoneText; Body; Grid; Ax = struct(); Map = struct(); MapKey = []
    end

    methods
        function v = SetDesignsView(ws), v.Ws = ws; end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme; P = mns.ui.Plot;
            g = W.grid(page, {'fit', 'fit'}, {'1x'}, 'Padding', 14, 'BackgroundColor', T.BG, 'Scrollable', 'on');
            v.Grid = g;
            v.None = mns.ui.SetStatesView.emptyCard(g, '');
            v.NoneText = v.None.Children(1).Children(1);
            v.Body = W.grid(g, {'fit', 'fit'}, {'1x'}, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            [~, c] = W.cardGrid(v.Body, {34, 'fit'}, {'1x'});
            h = W.grid(c, {34}, {'1x', 'fit'});
            W.h3(h, 'Networks');
            W.button(h, 'Export state results (.csv)', @() v.exportCsv());
            v.Tab = mns.ui.Table(c, 'OnRow', @(r) v.rowClicked(r));
            g2 = W.grid(v.Body, {400, 400}, {'1x', '1x'}, 'ColumnSpacing', 12, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            for k = {'bar', 'cdf', 'hist', 'map'}
                [~, c] = W.cardGrid(g2, {'1x'}, {'1x'});
                v.Ax.(k{1}) = P.axes(c);
            end
            % the load-plane map is built once and then only its data change
            ax = v.Ax.map;
            colormap(ax, T.lut());
            v.Map.img = imagesc(ax, [0 1], [0 1], nan(2));
            v.Map.con = gobjects(0); v.Map.lab = gobjects(0);
            v.Map.pts = scatter(ax, NaN, NaN, (0.75*5)^2, [1 1 1], 'filled', 'MarkerEdgeColor', T.INK, 'LineWidth', 0.6);
            ax.YDir = 'normal'; ax.Layer = 'top';
            v.Map.cb = colorbar(ax, 'Location', 'eastoutside', 'Box', 'off', 'TickDirection', 'out', 'FontSize', T.SZ_TICK*0.75, 'Color', T.INK2);
            v.Map.cb.Label.String = '\eta_{tot} (%)'; v.Map.cb.Label.FontSize = T.SZ_AXIS*0.75; v.Map.cb.Label.Color = T.INK;
        end

        function render(v)
            s = v.Ws.App.S.set; has = ~isempty(s.nets);
            if isempty(s.data), v.NoneText.Text = v.Ws.NO_STATES; else, v.NoneText.Text = v.Ws.NO_DESIGN; end
            mns.ui.W.show(v.None, ~has); mns.ui.W.show(v.Body, has);
            if ~has, return; end
            v.table(); v.dist(); v.map();
        end

        function scrollTo(v, where)
            scroll(v.Grid, where);
        end
        function f = exportCsv(v, file)
            % one row per state: R, X, its parameters, eta of every network, the limit
            f = '';
            s = v.Ws.App.S.set; d = s.data; nets = s.nets;
            if isempty(d) || isempty(nets), return; end
            if nargin < 2, file = v.SaveFcn([mns.ui.CircuitView.safeName('load_set_results') '.csv']); end
            if isempty(file) || isequal(file, 0), return; end
            pk = {d.params.name};
            head = [{'State', 'R (ohm)', 'X (ohm)'}, pk, arrayfun(@(n) sprintf('eta %s (%%)', n.method_name), nets, 'UniformOutput', false)];
            if ~isempty(s.limits), head{end+1} = 'Efficiency limit (%)'; end
            rows = cell(d.n + 1, 1);
            rows{1} = strjoin(cellfun(@(h) ['"' h '"'], head, 'UniformOutput', false), ',');
            J = @mns.jsnum;
            for i = 1:d.n
                c = [{sprintf('%d', i), J(d.R(i)), J(d.X(i))}, arrayfun(@(p) J(p.values(i)), d.params, 'UniformOutput', false), ...
                    arrayfun(@(n) mns.toFixed(100*n.score.eta(i), 4), nets, 'UniformOutput', false)];
                if ~isempty(s.limits), c{end+1} = mns.toFixed(100*s.limits(i), 4); end %#ok<AGROW>
                rows{i + 1} = strjoin(c, ',');
            end
            mns.ui.CircuitView.writeText(file, [strjoin(rows, newline) newline]);
            f = file;
        end
    end

    methods (Access = private)
        function table(v)
            s = v.Ws.App.S.set; W = mns.ui.W; O = char(937); C = mns.ui.Common;
            nets = s.nets; rows = cell(numel(nets), 8); act = 0;
            for i = 1:numel(nets)
                n = nets(i); c = n.score;
                rows(i, :) = {n.method_name, C.elemStr(n), W.pc(c.min), W.pc(c.pk), W.pc(c.mean), W.pc(c.yield), W.pc(n.eta_tot), W.zfmt(n.Zin)};
                if ~isempty(s.active) && strcmp(s.active.id, n.id), act = i; end
            end
            nf = 0;
            if ~isempty(s.limits)
                q = sort(s.limits(:)); k = floor(s.cfg.pct/100*numel(q));
                rows(end+1, :) = {'Efficiency limit', 'Any LC ladder, tuned to each state', W.pc(q(1)), W.pc(q(k + 1)), W.pc(mean(q)), '', '', ''};
                nf = 1;
            end
            head = {'Design', 'Elements, port to load', 'Minimum (%)', [v.Ws.pctName() ' (%)'], 'Mean (%)', ...
                sprintf('Yield, &eta; %s %s %% (%%)', char(8805), mns.toFixed(100*s.cfg.target, 0)), ...
                '&eta;<sub>tot</sub> at nominal (%)', ['Z<sub>in</sub> at nominal (' O ')']};
            v.Tab.set(head, rows, 'align', 'llrrrrrr', 'active', act, 'foot', nf);
        end

        function rowClicked(v, r)
            nets = v.Ws.App.S.set.nets;
            if r <= numel(nets), v.Ws.activate(nets(r)); end
        end

        function dist(v)
            s = v.Ws.App.S.set; nets = s.nets; T = mns.ui.Theme; P = mns.ui.Plot; C = mns.ui.Common;
            nn = numel(nets); names = {nets.method_name};
            % grouped bars: three series, the group 72 % of a slot, 8 % between bars
            ax = v.Ax.bar; P.clear(ax);
            sc = [arrayfun(@(n) n.score.min, nets); arrayfun(@(n) n.score.pk, nets); arrayfun(@(n) n.score.mean, nets)]*100;
            cols = {T.ORANGE, T.AQUA, T.BLUE}; lab = {'Minimum', v.Ws.pctName(), 'Mean'};
            slot = 0.72/3; hb = gobjects(1, 3); x = 1:nn;
            for k = 1:3
                xs = x + (k - 2)*slot;
                hb(k) = bar(ax, xs, sc(k, :), slot*0.92, 'FaceColor', cols{k}, 'EdgeColor', 'none');
                text(ax, xs, sc(k, :), arrayfun(@(y) mns.toFixed(y, 1), sc(k, :), 'UniformOutput', false), ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontName', T.FONT, 'FontSize', 14*0.75, 'Color', T.INK);
                P.dt(hb(k), {'Design', [lab{k} ' (%)']}, {names, sc(k, :)});
            end
            ax.XLim = [0.5, nn + 0.5]; ax.XTick = x; ax.XTickLabel = names; ax.XGrid = 'off';
            ax.YLim = [0, max(1, max(sc(:)))*1.1];      % room for the labels above the bars
            P.style(ax, sprintf('Efficiency over %d load states', s.data.n), 'Design', 'Efficiency (%)');
            P.legend(ax, hb, cellfun(@mns.ui.tex, lab, 'UniformOutput', false));
            % cumulative distribution, with the limit
            ax = v.Ax.cdf; P.clear(ax); hl = gobjects(0); ll = {};
            for i = 1:nn
                st = C.styleOf(nets(i)); [xe, ye] = P.ecdf(nets(i).score.eta); [X, Y] = P.stairs(100*xe, 100*ye);
                hl(end+1) = plot(ax, X, Y, st.dash, 'Color', st.color, 'LineWidth', 2.4*0.75); %#ok<AGROW>
                ll{end+1} = names{i}; %#ok<AGROW>
            end
            if ~isempty(s.limits)
                [xe, ye] = P.ecdf(s.limits); [X, Y] = P.stairs(100*xe, 100*ye);
                hl(end+1) = plot(ax, X, Y, '--', 'Color', T.AXIS, 'LineWidth', 2*0.75); ll{end+1} = 'Efficiency limit, any LC ladder';
            end
            xs = [hl.XData]; ax.XLim = [min(xs), max(xs)] + [-1 1]*0.02*(max(xs) - min(xs));
            ax.YLim = [-0.04 1.04]*100;
            P.style(ax, 'Empirical cumulative distribution of efficiency over states', '&eta;<sub>tot</sub> (%)', 'Cumulative share of states (%)');
            lg = P.legend(ax, hl, ll);
            if numel(hl) > 3, lg.NumColumns = 2; end      % Plotly wraps a long legend
            % histogram over 2 % bins, overlaid
            ax = v.Ax.hist; P.clear(ax);
            all = 100*cell2mat(arrayfun(@(n) n.score.eta(:), nets(:), 'UniformOutput', false));
            lo = max(0, 2*floor(min(all)/2)); hi = min(100, 2*floor(max(all)/2) + 2); e = lo:2:hi;
            hh = gobjects(1, nn);
            for i = 1:nn
                st = C.styleOf(nets(i));
                hh(i) = histogram(ax, 100*nets(i).score.eta, 'BinEdges', e, 'FaceColor', st.color, 'FaceAlpha', 0.6, ...
                    'EdgeColor', [1 1 1], 'LineWidth', 0.6*0.75);
            end
            ax.XLim = [lo - 0.05*(hi - lo), hi + 0.05*(hi - lo)];
            P.style(ax, 'Efficiency distribution over states, 2 % bins', '&eta;<sub>tot</sub> (%)', 'States');
            P.legend(ax, hh, names);
        end

        function map(v)
            s = v.Ws.App.S.set; d = s.data; n = s.active;
            if isempty(n), return; end
            key = {n.id, n.X, n.ZL, d.R, d.X};
            if isequal(key, v.MapKey), return; end
            v.MapKey = key;
            G = 91; r0 = min(d.R); r1 = max(d.R); x0 = min(d.X); x1 = max(d.X);
            dr = 0.06*(r1 - r0); if ~(dr > 0), dr = 0.06*r0*0.1; end
            dx = 0.06*(x1 - x0); if ~(dx > 0), dx = 0.06; end
            R = max(1e-6, r0 - dr + (r1 - r0 + 2*dr)*(0:G-1)/(G - 1));
            X = x0 - dx + (x1 - x0 + 2*dx)*(0:G-1)/(G - 1);
            [RR, XX] = meshgrid(R, X);
            e = mns.etaMany(n.X, n.kind, RR(:), XX(:), n.p.Zs, n.p.QL, n.p.QC);
            Z = 100*reshape(e, G, G);              % row j is X(j)
            ax = v.Ax.map; T = mns.ui.Theme; O = char(937);
            set(v.Map.img, 'XData', R([1 end]), 'YData', X([1 end]), 'CData', Z);
            lo = min(Z(:)); hi = max(Z(:)); if ~(hi > lo), hi = lo + 1; end
            ax.CLim = [lo hi];
            delete(v.Map.con); delete(v.Map.lab); v.Map.lab = gobjects(0);
            step = mns.ui.SetDesignsView.contourStep(lo, hi, 15);
            lv = (ceil(lo/step)*step):step:hi;
            if numel(lv) == 1, lv = [lv lv]; end
            if ~isempty(lv)
                [C, v.Map.con] = contour(ax, R, X, Z, lv, 'LineColor', [0.53 0.55 0.58], 'LineWidth', 0.8*0.75);
                v.Map.con.HitTest = 'off';
                % one label on each line, staggered across the plot by level as
                % Plotly spreads them
                ul = unique(lv); i = 1;
                while i < size(C, 2)
                    L = C(1, i); m = C(2, i); xy = C(:, i+1:i+m); i = i + m + 1;
                    if m < 8, continue; end
                    k = find(abs(ul - L) < 1e-9, 1);
                    xt = R(1) + (R(end) - R(1))*(0.15 + 0.7*mod(0.37*k, 1));
                    [~, j] = min(abs(xy(1, :) - xt));
                    v.Map.lab(end+1) = text(ax, xy(1, j), xy(2, j), mns.jsnum(L), 'Color', [1 1 1], 'FontName', T.FONT, ...
                        'FontSize', 13*0.75, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'HitTest', 'off', 'Clipping', 'on');
                end
            end
            uistack(v.Map.pts, 'top');
            set(v.Map.pts, 'XData', d.R, 'YData', d.X);
            mns.ui.Plot.dt(v.Map.pts, {['R (' O ')'], ['X (' O ')'], '\eta_{tot} (%)'}, {d.R, d.X, 100*n.score.eta(:)});
            ax.XLim = R([1 end]); ax.YLim = X([1 end]);
            ax.XGrid = 'off'; ax.YGrid = 'off';
            mns.ui.Plot.style(ax, ['Efficiency over the load plane: ' n.name], ['Resistance, R (' O ')'], ['Reactance, X (' O ')']);
            v.Map.cb.Color = T.INK2;
        end
    end

    methods (Static)
        function d = contourStep(lo, hi, n)
            % Plotly's automatic contours: the rough step (hi - lo)/n rounded up
            % to 1, 2, 5 or 10 times a power of ten
            r = (hi - lo)/n; p = 10^floor(log10(r)); m = r/p;
            k = [1 2 5 10]; d = k(find(k >= m - 1e-9, 1))*p;
        end
    end
end
