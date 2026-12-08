classdef Legend < handle
    %LEGEND  Plotly's horizontal legend under a plot: a sample of each trace and
    %   its name, left-aligned with the plot area, wrapping to the width. A
    %   click on an item shows or hides its trace.
    %
    %   Drawn as a few lines and texts in its own axes: MATLAB's legend costs
    %   about 0.3 s to create, and the pages create several at each render.
    %   mns.ui.Plot.legend makes one; String and NumColumns can be set as on a
    %   MATLAB legend.

    properties
        Ax                      % the plot's axes
        LAx                     % the legend's axes, below the plot
        Peers                   % the traces, one per item
    end
    properties (Dependent)
        String
        NumColumns
    end
    properties (Access = private)
        Str = {}; NCol = 0; Items = {}; Widths = []; Height = 0
    end
    properties (Constant)
        ROW = 21; FONT_PX = 14; SAMPLE = 40; GAP = 18; PAD = 6
    end

    methods
        function lg = Legend(ax, peers, names)
            lg.Ax = ax; lg.Peers = peers; lg.Str = cellstr(names);
            lg.LAx = axes(ax.Parent, 'Units', 'pixels', 'Position', [1 1 10 10], 'Visible', 'off', 'XLim', [0 10], 'YLim', [0 10], ...
                'YDir', 'reverse', 'Clipping', 'off');
            lg.LAx.Toolbar = []; disableDefaultInteractivity(lg.LAx); hold(lg.LAx, 'on');
            lg.draw();
        end
        function delete(lg)
            if ~isempty(lg.LAx) && isvalid(lg.LAx), delete(lg.LAx); end
        end
        function s = get.String(lg), s = lg.Str; end
        function set.String(lg, s)
            s = cellstr(s);
            if isequal(s, lg.Str), return; end
            lg.Str = s; lg.draw();
        end
        function n = get.NumColumns(lg), n = lg.NCol; end
        function set.NumColumns(lg, n)
            if n == lg.NCol, return; end
            lg.NCol = n; lg.layout();
        end

        function layout(lg)
            % place the items for the panel's width and give the plot the rest
            if ~isvalid(lg.LAx) || ~isvalid(lg.Ax), return; end
            pos = getpixelposition(lg.Ax.Parent); W = max(pos(3), 20); H = max(pos(4), 20);
            n = numel(lg.Items);
            x0 = 64;                                 % Plotly's left margin, the plot area's left edge
            avail = max(W - x0 - 10, 50);
            col = zeros(1, n); row = zeros(1, n); xs = zeros(1, n);
            if lg.NCol > 0
                cw = max(lg.Widths) + lg.GAP;
                for k = 1:n, c = mod(k - 1, lg.NCol); row(k) = floor((k - 1)/lg.NCol); xs(k) = c*cw; end
            else
                x = 0; r = 0;
                for k = 1:n
                    w = lg.Widths(k) + lg.GAP;
                    if x > 0 && x + lg.Widths(k) > avail, x = 0; r = r + 1; end
                    xs(k) = x; row(k) = r; x = x + w;
                end
            end
            nr = max(row) + 1; if n == 0, nr = 0; end
            h = nr*lg.ROW + 2*lg.PAD*(n > 0);
            lg.Height = h;
            set(lg.LAx, 'Position', [1 1 W max(h, 1)], 'XLim', [0 W], 'YLim', [0 max(h, 1)]);
            for k = 1:n
                it = lg.Items{k}; dx = x0 + xs(k); dy = lg.PAD + (row(k) + 0.5)*lg.ROW;
                for j = 1:numel(it.g)
                    set(it.g(j), 'XData', it.gx{j} + dx, 'YData', it.gy{j} + dy);
                end
                it.t.Position = [dx + lg.SAMPLE, dy, 0];
            end
            ax = lg.Ax; f = min(h/H, 0.6);
            op = [0 f 1 1 - f];
            if max(abs(ax.OuterPosition - op)) > 1e-6, ax.OuterPosition = op; end
        end
    end

    methods (Access = private)
        function draw(lg)
            for k = 1:numel(lg.Items), delete(lg.Items{k}.g); delete(lg.Items{k}.t); end
            T = mns.ui.Theme; ax = lg.LAx; n = min(numel(lg.Peers), numel(lg.Str));
            lg.Items = cell(1, n); lg.Widths = zeros(1, n);
            for k = 1:n
                p = lg.Peers(k); [g, gx, gy] = lg.sample(p);
                t = text(ax, 0, 0, mns.ui.tex(lg.Str{k}), 'FontName', T.FONT, 'FontUnits', 'pixels', 'FontSize', lg.FONT_PX, ...
                    'Color', T.INK, 'Interpreter', 'tex', 'VerticalAlignment', 'middle', 'Clipping', 'off');
                hit = @(~, ~) lg.toggle(k);
                set([g(:)' t], 'ButtonDownFcn', hit, 'PickableParts', 'all', 'HitTest', 'on');
                lg.Items{k} = struct('g', g, 'gx', {gx}, 'gy', {gy}, 't', t);
                lg.Widths(k) = lg.SAMPLE + lg.textWidth(t.String);
                lg.dim(k);
            end
            lg.layout();
        end
        function w = textWidth(lg, s)
            % width in pixels of a TeX label, from its characters: reading the
            % text's Extent would wait for the renderer, once per item
            s = char(s);
            s = regexprep(s, '\\(eta|Gamma|Omega|sigma|alpha|beta|lambda|kappa|pm|times|infty|circ)', 'x');
            sub = regexp(s, '_\{[^}]*\}|\^\{[^}]*\}|[_^].', 'match');
            s = regexprep(s, '_\{[^}]*\}|\^\{[^}]*\}|[_^].', '');
            s = regexprep(s, '\\[a-zA-Z]+|[{}]', '');
            nsub = sum(cellfun(@(q) numel(regexprep(q, '[_^{}]', '')), sub));
            w = lg.FONT_PX*(0.52*numel(s) + 0.38*nsub);
        end
        function [g, gx, gy] = sample(lg, p)
            % a small picture of trace p, centred on (0, 0): line, marker or swatch
            ax = lg.LAx; T = mns.ui.Theme;
            gx = {}; gy = {}; g = gobjects(0);
            cls = class(p);
            if contains(cls, 'Histogram') || contains(cls, 'Bar') || contains(cls, 'Patch') || contains(cls, 'Area')
                fc = p.FaceColor; if ischar(fc) || isstring(fc), fc = T.BLUE; end
                fa = 1; if isprop(p, 'FaceAlpha'), fa = p.FaceAlpha; end
                g = patch(ax, [6 18 18 6], [-6 -6 6 6], fc, 'FaceAlpha', fa, 'EdgeColor', 'none');
                gx = {[6 18 18 6]}; gy = {[-6 -6 6 6]};
                return;
            end
            if contains(cls, 'Scatter')
                % one colour, or values through the colour map: then its middle colour
                c = p.CData; if ~(isequal(size(c), [1 3]) && all(c >= 0 & c <= 1)), cm = colormap(lg.Ax); c = cm(round(end/2), :); end
                mk = p.Marker; fc = c; if strcmp(p.MarkerFaceColor, 'none'), fc = 'none'; end
                ec = p.MarkerEdgeColor; if ischar(ec) && strcmp(ec, 'flat'), ec = c; end
                g = line(ax, 12, 0, 'Marker', mk, 'MarkerSize', min(sqrt(p.SizeData(1)), 12), 'MarkerFaceColor', fc, ...
                    'MarkerEdgeColor', ec, 'LineStyle', 'none');
                gx = {12}; gy = {0};
                return;
            end
            % a line: its stroke, and its marker in the middle
            ls = p.LineStyle; mk = p.Marker;
            if ~strcmp(ls, 'none')
                g(end+1) = line(ax, [0 30], [0 0], 'Color', p.Color, 'LineStyle', ls, 'LineWidth', p.LineWidth);
                gx{end+1} = [0 30]; gy{end+1} = [0 0];
            end
            if ~strcmp(mk, 'none')
                fc = p.MarkerFaceColor; if ischar(fc) && strcmp(fc, 'auto'), fc = 'none'; end
                ec = p.MarkerEdgeColor; if ischar(ec) && strcmp(ec, 'auto'), ec = p.Color; end
                g(end+1) = line(ax, 15, 0, 'Marker', mk, 'MarkerSize', min(p.MarkerSize, 13.5), 'MarkerFaceColor', fc, ...
                    'MarkerEdgeColor', ec, 'LineStyle', 'none', 'LineWidth', p.LineWidth);
                gx{end+1} = 15; gy{end+1} = 0;
            end
        end
        function toggle(lg, k)
            p = lg.Peers(k);
            if ~isvalid(p), return; end
            if strcmp(p.Visible, 'on'), p.Visible = 'off'; else, p.Visible = 'on'; end
            lg.dim(k);
        end
        function dim(lg, k)
            % a hidden trace's item is drawn faint, as Plotly does
            it = lg.Items{k}; p = lg.Peers(k);
            on = ~isvalid(p) || strcmp(p.Visible, 'on');
            if on, it.t.Color = mns.ui.Theme.INK; else, it.t.Color = [0.75 0.77 0.8]; end
        end
    end
end
