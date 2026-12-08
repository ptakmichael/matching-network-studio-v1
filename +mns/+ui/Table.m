classdef Table < handle
    %TABLE  The web edition's table.t: a header row, hairline rules between
    %   rows, numbers right aligned, footer rows in ink2 under a darker rule,
    %   the active row tinted, and a click on a row reported as its index.
    %
    %   Cells are labels in a grid and are made once: set() changes only the
    %   text, colors and row heights that differ from the last call, so a
    %   table that is redrawn with the same content costs almost nothing.
    %
    %   t = mns.ui.Table(parent, 'OnRow', @(i) ...)
    %   t.set(head, rows, 'align', 'lrr', 'active', i, 'foot', nfoot, 'widths', {...})
    %   head and rows are cells of HTML text; the last nfoot rows are footer rows.

    properties (Constant, Access = private)
        HEAD_H = 30     % th: 14 px text, 5 px padding above and below
        ROW_H = 30      % td: 14.5 px text, 5 px padding above and below
        PAD = 8         % horizontal cell padding
    end
    properties
        OnRow = []
    end
    properties (SetAccess = private)
        Grid            % uigridlayout of the cells
        NCol = 0
        NRow = 0        % data rows shown, footer rows included
        Active = 0
    end
    properties (Access = private)
        Head            % header labels
        Cells = {}      % Cells{r}: labels of data row r
        Bg = {}         % row background panels
        Rule = {}       % rule under each row (index 1: under the header)
        Hit = {}        % clickable overlays
        Txt = {}        % Txt{r}: the texts now shown in row r
        Align = ''
        Foot = 0
        Widths = {}
    end

    methods
        function t = Table(parent, varargin)
            for i = 1:2:numel(varargin), t.(varargin{i}) = varargin{i+1}; end
            t.Grid = uigridlayout(parent, [1 1], 'RowSpacing', 0, 'ColumnSpacing', t.PAD, 'Padding', 0, ...
                'BackgroundColor', [1 1 1], 'RowHeight', {0}, 'ColumnWidth', {'1x'});
        end

        function set(t, head, rows, varargin)
            o = struct('align', '', 'active', 0, 'foot', 0, 'widths', {{}}, 'head', true);
            for i = 1:2:numel(varargin), o.(varargin{i}) = varargin{i+1}; end
            m = numel(head);
            if isempty(rows), rows = cell(0, m); end
            if isempty(o.align), o.align = ['l' repmat('r', 1, m - 1)]; end
            if m ~= t.NCol || ~strcmp(o.align, t.Align), t.rebuild(head, o.align); end
            t.text(t.Head, 0, head);
            % a table without a header row (head false): the row and its rule close
            hh = t.HEAD_H*o.head;
            if ~isequal(t.Grid.RowHeight{1}, hh), rh = t.Grid.RowHeight; rh{1} = hh; rh{2} = double(o.head); t.Grid.RowHeight = rh; end
            n = size(rows, 1);
            while numel(t.Cells) < n, t.addRow(); end
            for r = 1:n, t.text(t.Cells{r}, r, rows(r, :)); end
            % rows, rules and footers
            nfoot = min(o.foot, n);
            if n ~= t.NRow || nfoot ~= t.Foot
                T = mns.ui.Theme; rh = t.Grid.RowHeight;
                for r = 1:numel(t.Cells)
                    on = r <= n; isFoot = on && r > n - nfoot;
                    rh{2*r + 1} = t.ROW_H*on;
                    nextFoot = r < n && r + 1 > n - nfoot;
                    rh{2*r + 2} = double(on && ~isFoot) + double(isFoot && r < n);
                    rc = T.LINE2; if nextFoot || (isFoot && r < n), rc = T.LINE; end
                    t.Rule{r + 1}.BackgroundColor = rc;
                    vis = matlab.lang.OnOffSwitchState(on);
                    if t.Bg{r}.Visible ~= vis
                        t.Bg{r}.Visible = vis; set([t.Cells{r}{:}], 'Visible', vis);
                        if ~isempty(t.Hit{r}), t.Hit{r}.Visible = vis; end
                    end
                    col = T.INK; if isFoot, col = T.INK2; end
                    if ~isequal(t.Cells{r}{1}.FontColor, col), set([t.Cells{r}{:}], 'FontColor', col); end
                    if ~isempty(t.Hit{r}), t.Hit{r}.Enable = matlab.lang.OnOffSwitchState(on && ~isFoot); end
                end
                t.Grid.RowHeight = rh;
                t.NRow = n; t.Foot = nfoot;
            end
            t.setActive(o.active);
            if ~isempty(o.widths) && ~isequal(o.widths, t.Widths)
                t.Widths = o.widths; t.applyWidths();
            end
        end

        function setActive(t, k)
            if k == t.Active, return; end
            if t.Active >= 1 && t.Active <= numel(t.Bg), t.Bg{t.Active}.BackgroundColor = [1 1 1]; end
            t.Active = k;
            if k >= 1 && k <= numel(t.Bg), t.Bg{k}.BackgroundColor = mns.ui.Theme.ACCENT_SOFT; end
        end

        function h = height(t)
            h = sum(cellfun(@(x) double(x), t.Grid.RowHeight));
        end
        function s = cellText(t, r, c)
            % the text shown in a cell, r = 0 for the header (tests read it)
            if r == 0, s = t.Head{c}.Text; else, s = t.Cells{r}{c}.Text; end
        end
    end

    methods (Access = private)
        function rebuild(t, head, align)
            delete(t.Grid.Children);
            t.Cells = {}; t.Bg = {}; t.Rule = {}; t.Hit = {}; t.Txt = {};
            t.NRow = 0; t.Foot = 0; t.Active = 0;
            m = numel(head); t.NCol = m; t.Align = align;
            if numel(t.Widths) ~= m, t.Widths = {}; end
            t.Grid.RowHeight = {t.HEAD_H, 1};
            t.applyWidths();
            T = mns.ui.Theme;
            t.Head = cell(1, m);
            for c = 1:m
                t.Head{c} = t.label(1, c, T.INK2, 14, 'bold');
            end
            t.Rule{1} = t.rule(2, T.LINE);
        end
        function applyWidths(t)
            % as an HTML table: columns as wide as their content, the spare width
            % shared out between them, 16 px between columns and 8 px at the edges
            % (grid column spacing 8 on each side of a spacer column)
            m = t.NCol; w = cell(1, 2*m + 1);
            w{1} = 1; w{end} = 1;
            for c = 1:m
                if isempty(t.Widths), w{2*c} = 'fit'; else, w{2*c} = t.Widths{c}; end
                if c < m, w{2*c + 1} = '1x'; end
            end
            t.Grid.ColumnWidth = w;
        end
        function addRow(t)
            T = mns.ui.Theme; r = numel(t.Cells) + 1; gr = 2*r + 1;
            rh = t.Grid.RowHeight; rh(end+1:end+2) = {0, 0}; t.Grid.RowHeight = rh;
            bg = uipanel(t.Grid, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'Visible', 'off');
            bg.Layout.Row = gr; bg.Layout.Column = [1 2*t.NCol + 1];
            row = cell(1, t.NCol);
            for c = 1:t.NCol, row{c} = t.label(gr, c, T.INK, 14.5, 'normal'); row{c}.Visible = 'off'; end
            t.Bg{r} = bg; t.Cells{r} = row; t.Txt{r} = repmat({''}, 1, t.NCol);
            t.Rule{r + 1} = t.rule(gr + 1, T.LINE2);
            if ~isempty(t.OnRow)
                h = mns.ui.W.overlay(t.Grid, @() t.clicked(r));
                h.Layout.Row = gr; h.Layout.Column = [1 2*t.NCol + 1]; h.Visible = 'off';
                t.Hit{r} = h;
            else
                t.Hit{r} = [];
            end
        end
        function l = label(t, gr, c, color, size, weight)
            al = 'left'; if t.Align(c) == 'r', al = 'right'; end
            l = uilabel(t.Grid, 'Text', '', 'Interpreter', 'html', 'FontName', mns.ui.Theme.FONT, 'FontSize', size, ...
                'FontWeight', weight, 'FontColor', color, 'HorizontalAlignment', al, 'WordWrap', 'off');
            l.Layout.Row = gr; l.Layout.Column = 2*c;
        end
        function p = rule(t, gr, color)
            p = uipanel(t.Grid, 'BorderType', 'none', 'BackgroundColor', color);
            p.Layout.Row = gr; p.Layout.Column = [1 2*t.NCol + 1];
        end
        function text(t, labels, r, txt)
            for c = 1:numel(labels)
                s = txt{c}; if isnumeric(s), s = num2str(s); end
                if r == 0
                    if ~strcmp(labels{c}.Text, s), labels{c}.Text = s; end
                elseif ~strcmp(t.Txt{r}{c}, s)
                    labels{c}.Text = s; t.Txt{r}{c} = s;
                end
            end
        end
        function clicked(t, r)
            if r <= t.NRow - t.Foot && ~isempty(t.OnRow), t.OnRow(r); end
        end
    end
end
