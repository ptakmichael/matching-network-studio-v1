classdef W
    %W  Widget factory: components styled as the web edition's stylesheet.
    %   Every component gets the application font, so nothing falls back to
    %   the platform default.

    methods (Static)
        function g = grid(parent, rows, cols, varargin)
            g = uigridlayout(parent, [numel(rows) numel(cols)], 'RowHeight', rows, 'ColumnWidth', cols, ...
                'Padding', 0, 'RowSpacing', 0, 'ColumnSpacing', 0, 'BackgroundColor', mns.ui.Theme.PANEL, varargin{:});
        end
        function place(c, r, k)
            c.Layout.Row = r; c.Layout.Column = k;
        end
        function show(c, on)
            % show or hide a component; hidden, its grid row takes no height
            on = logical(on);
            if strcmp(c.Visible, 'on') ~= on, c.Visible = on; end
            g = c.Parent;
            if isa(g, 'matlab.ui.container.GridLayout') && ~isempty(c.Layout.Row)
                r = c.Layout.Row(1); h = 0; if on, h = 'fit'; end
                if numel(g.RowHeight) >= r && ~isequal(g.RowHeight{r}, h), g.RowHeight{r} = h; end
            end
        end
        function l = label(parent, txt, varargin)
            l = uilabel(parent, 'Text', txt, 'FontName', mns.ui.Theme.FONT, 'FontSize', mns.ui.Theme.SZ_BODY, ...
                'FontColor', mns.ui.Theme.INK, 'Interpreter', 'html', 'WordWrap', 'on', varargin{:});
        end
        function l = h2(parent, txt)
            % section heading of the side panel: small capitals in ink2
            l = mns.ui.W.label(parent, upper(txt), 'FontSize', mns.ui.Theme.SZ_LABEL, 'FontWeight', 'bold', ...
                'FontColor', mns.ui.Theme.INK2, 'WordWrap', 'off');
        end
        function l = lab(parent, txt, varargin)
            l = mns.ui.W.label(parent, txt, 'FontSize', mns.ui.Theme.SZ_LABEL, 'FontColor', mns.ui.Theme.INK2, 'WordWrap', 'off', varargin{:});
        end
        function l = note(parent, txt, varargin)
            l = mns.ui.W.label(parent, txt, 'FontSize', 14, 'FontColor', mns.ui.Theme.INK2, 'VerticalAlignment', 'top', varargin{:});
        end
        function e = edit(parent, val, varargin)
            e = uieditfield(parent, 'text', 'Value', char(string(val)), 'FontName', mns.ui.Theme.FONT, 'FontSize', mns.ui.Theme.SZ_BODY, ...
                'FontColor', mns.ui.Theme.INK, varargin{:});
        end
        function [g, e, l] = field(parent, label, val, varargin)
            % a labelled text field: label above, field below (.fld)
            g = mns.ui.W.grid(parent, {20, 34}, {'1x'}, 'RowSpacing', 3);
            l = mns.ui.W.lab(g, label);
            e = mns.ui.W.edit(g, val, varargin{:});
        end
        function [g, d, l] = select(parent, label, items, data, val, varargin)
            g = mns.ui.W.grid(parent, {20, 34}, {'1x'}, 'RowSpacing', 3);
            l = mns.ui.W.lab(g, label);
            d = uidropdown(g, 'Items', items, 'ItemsData', data, 'FontName', mns.ui.Theme.FONT, 'FontSize', mns.ui.Theme.SZ_BODY, ...
                'BackgroundColor', [1 1 1], 'FontColor', mns.ui.Theme.INK, varargin{:});
            if ~isempty(val), d.Value = val; end
        end
        function b = button(parent, txt, cb, varargin)
            b = uibutton(parent, 'Text', txt, 'ButtonPushedFcn', @(~, ~) cb(), 'FontName', mns.ui.Theme.FONT, ...
                'FontSize', 14.5, 'BackgroundColor', [1 1 1], 'FontColor', mns.ui.Theme.INK, varargin{:});
        end
        function b = primary(parent, txt, cb, varargin)
            b = mns.ui.W.button(parent, txt, cb, 'BackgroundColor', mns.ui.Theme.ACCENT, 'FontColor', [1 1 1], 'FontWeight', 'bold', varargin{:});
        end
        function [c, g] = checkHtml(parent, txt, val, cb)
            % a check box whose label carries subscripts: an empty box and an HTML label
            g = mns.ui.W.grid(parent, {22}, {20, '1x'}, 'ColumnSpacing', 4);
            c = mns.ui.W.check(g, '', val, cb);
            mns.ui.W.label(g, txt, 'FontSize', 14.5, 'WordWrap', 'off');
        end
        function c = check(parent, txt, val, cb)
            c = uicheckbox(parent, 'Text', txt, 'Value', val, 'FontName', mns.ui.Theme.FONT, 'FontSize', 14.5, ...
                'FontColor', mns.ui.Theme.INK, 'ValueChangedFcn', @(s, ~) cb(s.Value));
        end
        function p = card(parent, varargin)
            p = uipanel(parent, 'BackgroundColor', mns.ui.Theme.PANEL, 'BorderType', 'line', ...
                'BorderColor', mns.ui.Theme.LINE, 'BorderWidth', 1, varargin{:});
        end
        function [p, g] = cardGrid(parent, rows, cols, varargin)
            % a card with padding 12 x 14 and a grid inside
            p = mns.ui.W.card(parent);
            g = uigridlayout(p, [numel(rows) numel(cols)], 'RowHeight', rows, 'ColumnWidth', cols, ...
                'Padding', [14 12 14 12], 'RowSpacing', 8, 'ColumnSpacing', 12, 'BackgroundColor', mns.ui.Theme.PANEL, varargin{:});
        end
        function l = h3(parent, txt)
            l = mns.ui.W.label(parent, txt, 'FontSize', 16, 'FontWeight', 'bold', 'WordWrap', 'off');
        end
        function k = kpi(parent)
            % KPI card: a small label over a large number; k.set(label, value, small)
            p = mns.ui.W.card(parent);
            g = uigridlayout(p, [2 1], 'RowHeight', {19, '1x'}, 'Padding', [12 8 12 6], 'RowSpacing', 1, 'BackgroundColor', [1 1 1]);
            l = mns.ui.W.label(g, '', 'FontSize', mns.ui.Theme.SZ_LABEL, 'FontColor', mns.ui.Theme.INK2, 'WordWrap', 'off');
            n = mns.ui.W.label(g, '', 'FontSize', 23, 'FontWeight', 'bold', 'WordWrap', 'off', 'VerticalAlignment', 'top');
            k = struct('panel', p, 'l', l, 'n', n, 'set', @(a, b, small) setk(l, n, a, b, small));
            function setk(l, n, a, b, small)
                l.Text = a; n.Text = b;
                if nargin > 4 && small, n.FontSize = 18; else, n.FontSize = 23; end
            end
        end
        function s = seg(parent, labels, values, val, cb, varargin)
            % segmented control: a row of joined buttons, one of them on
            n = numel(labels);
            % buttons as wide as their text and 14 px on each side
            wd = cellfun(@(t) round(6.9*numel(regexprep(regexprep(t, '<sub>.*?</sub>', 'xx'), '<[^>]*>|&\w+;', 'x')) + 28), labels, 'UniformOutput', false);
            g = mns.ui.W.grid(parent, {34}, wd, 'ColumnSpacing', 0, varargin{:});
            b = gobjects(1, n);
            for i = 1:n
                b(i) = uibutton(g, 'Text', labels{i}, 'Interpreter', 'html', 'FontName', mns.ui.Theme.FONT, 'FontSize', 14.5, ...
                    'ButtonPushedFcn', @(~, ~) pick(i, true));
            end
            s = struct('grid', g, 'buttons', b, 'values', {values}, 'set', @(v) pick(find(strcmp(values, v), 1), false), ...
                'click', @(v) pick(find(strcmp(values, v), 1), true));
            pick(find(strcmp(values, val), 1), false);
            function pick(i, fire)
                for q = 1:n
                    if q == i, b(q).BackgroundColor = mns.ui.Theme.ACCENT; b(q).FontColor = [1 1 1];
                    else, b(q).BackgroundColor = [1 1 1]; b(q).FontColor = mns.ui.Theme.INK; end
                end
                if fire, cb(values{i}); end
            end
        end
        function s = vseg(parent, labels, values, val, cb)
            % segmented control stacked vertically (.seg.vseg): full-width buttons
            n = numel(labels);
            g = mns.ui.W.grid(parent, repmat({40}, 1, n), {'1x'}, 'RowSpacing', 0);
            b = gobjects(1, n);
            for i = 1:n
                b(i) = uibutton(g, 'Text', labels{i}, 'Interpreter', 'html', 'FontName', mns.ui.Theme.FONT, 'FontSize', 14.5, ...
                    'HorizontalAlignment', 'left', 'ButtonPushedFcn', @(~, ~) pick(i, true));
            end
            s = struct('grid', g, 'buttons', b, 'values', {values}, 'set', @(v) pick(find(strcmp(values, v), 1), false), ...
                'click', @(v) pick(find(strcmp(values, v), 1), true));
            pick(find(strcmp(values, val), 1), false);
            function pick(i, fire)
                for q = 1:n
                    if q == i, b(q).BackgroundColor = mns.ui.Theme.ACCENT; b(q).FontColor = [1 1 1];
                    else, b(q).BackgroundColor = [1 1 1]; b(q).FontColor = mns.ui.Theme.INK; end
                end
                if fire, cb(values{i}); end
            end
        end
        function im = overlay(parent, cb)
            % transparent clickable layer over a label: a flat button
            persistent png
            if isempty(png) || ~isfile(png)
                png = fullfile(tempdir, 'mns_clear.png');
                imwrite(zeros(2, 2, 3, 'uint8'), png, 'Alpha', zeros(2, 2));
            end
            im = uiimage(parent, 'ImageSource', png, 'ScaleMethod', 'stretch', 'ImageClickedFcn', @(~, ~) cb());
        end
        function p = rule(parent, color)
            p = uipanel(parent, 'BackgroundColor', color, 'BorderType', 'none');
        end
        function s = pc(v)
            % percent with two decimals, '–' when not finite
            if isempty(v) || ~isfinite(v), s = char(8211); else, s = sprintf('%.2f', 100*v); end
            if strcmp(s, '-0.00'), s = '0.00'; end
        end
        function s = zfmt(z, d)
            % web edition's zfmt: '50 + j0.1', with a typographic minus
            if nargin < 2, d = 3; end
            s = [mns.ui.W.minus(z(1) < 0) sig(z(1)) ' ' char(43*(z(2) >= 0) + 8722*(z(2) < 0)) ' j' sig(z(2))];
            function t = sig(v)
                a = abs(v);
                if a == 0, t = '0'; return; end
                if a >= 1000, t = sprintf('%.0f', a); return; end
                t = mns.jsnum(mns.toPrecision(a, max(d + 1, 3)));   % trailing zeros dropped
            end
        end
        function s = minus(neg)
            if neg, s = char(8722); else, s = ''; end
        end
    end
end
