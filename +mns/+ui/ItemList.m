classdef ItemList < handle
    %ITEMLIST  The side panel's list of networks (.nets of the web edition):
    %   each item a name and a value on one line, the elements below, the
    %   active item tinted with an accent border. Items are made once and
    %   reused; set() changes only what differs.
    %
    %   l = mns.ui.ItemList(parent, @(k) ...);   % parent: a grid row of 'fit'
    %   l.set(names, values, descs, active)

    properties (SetAccess = private)
        Grid
        N = 0
        Active = 0
    end
    properties (Access = private)
        OnPick
        Box = {}; In = {}; Name = {}; Val = {}; Desc = {}; Hit = {}
    end

    methods
        function l = ItemList(parent, onPick)
            l.OnPick = onPick;
            l.Grid = uigridlayout(parent, [1 1], 'RowHeight', {0}, 'ColumnWidth', {'1x'}, 'RowSpacing', 3, ...
                'Padding', 0, 'BackgroundColor', [1 1 1]);
        end

        function set(l, names, values, descs, active)
            n = numel(names);
            while numel(l.Box) < n, l.add(); end
            rh = l.Grid.RowHeight;
            for k = 1:numel(l.Box)
                on = k <= n;
                if on
                    l.txt(l.Name{k}, names{k}); l.txt(l.Val{k}, values{k}); l.txt(l.Desc{k}, descs{k});
                end
                if strcmp(l.Box{k}.Visible, 'on') ~= on, l.Box{k}.Visible = on; l.Hit{k}.Visible = on; end
                rh{k} = 52*on;
            end
            if ~isequal(rh, l.Grid.RowHeight), l.Grid.RowHeight = rh; end
            l.N = n;
            l.setActive(active);
        end

        function setActive(l, k)
            T = mns.ui.Theme;
            if l.Active >= 1 && l.Active <= numel(l.Box)
                set(l.Box{l.Active}, 'BackgroundColor', [1 1 1], 'BorderColor', [1 1 1]); l.In{l.Active}.BackgroundColor = [1 1 1];
            end
            l.Active = k;
            if k >= 1 && k <= numel(l.Box)
                set(l.Box{k}, 'BackgroundColor', T.ACCENT_SOFT, 'BorderColor', T.ACCENT); l.In{k}.BackgroundColor = T.ACCENT_SOFT;
            end
        end
        function s = text(l, k)
            % name, value and elements of item k (tests read them)
            s = {l.Name{k}.Text, l.Val{k}.Text, l.Desc{k}.Text};
        end
    end

    methods (Access = private)
        function add(l)
            T = mns.ui.Theme; k = numel(l.Box) + 1;
            rh = l.Grid.RowHeight; rh{k} = 0; l.Grid.RowHeight = rh;
            p = uipanel(l.Grid, 'BorderType', 'line', 'BorderColor', [1 1 1], 'BackgroundColor', [1 1 1], 'BorderWidth', 1);
            p.Layout.Row = k; p.Layout.Column = 1;
            g = uigridlayout(p, [2 2], 'RowHeight', {20, 18}, 'ColumnWidth', {'1x', 'fit'}, 'Padding', [8 5 8 5], ...
                'RowSpacing', 0, 'ColumnSpacing', 8, 'BackgroundColor', [1 1 1]);
            lab = @(varargin) uilabel(g, 'Text', '', 'Interpreter', 'html', 'FontName', T.FONT, 'WordWrap', 'off', varargin{:});
            l.Name{k} = lab('FontSize', 14.5, 'FontWeight', 'bold', 'FontColor', T.INK);
            l.Val{k} = lab('FontSize', 14.5, 'FontWeight', 'bold', 'FontColor', T.INK, 'HorizontalAlignment', 'right');
            l.Desc{k} = lab('FontSize', 13.5, 'FontColor', T.INK3);
            l.Desc{k}.Layout.Row = 2; l.Desc{k}.Layout.Column = [1 2];
            h = mns.ui.W.overlay(l.Grid, @() l.OnPick(k)); h.Layout.Row = k; h.Layout.Column = 1;
            l.Box{k} = p; l.In{k} = g; l.Hit{k} = h;
        end
        function txt(~, h, s)
            if ~strcmp(h.Text, s), h.Text = s; end
        end
    end
end
