classdef CircuitView < handle
    %CIRCUITVIEW  The circuit of the network a workflow has selected: KPIs, the
    %   schematic with its exports, the element table and the netlist (port of
    %   tab_circuit.js).
    %
    %   Exports write the same files as the web edition: the LTspice netlist
    %   and schematic, the schematic as SVG and PNG, and the bill of materials.
    %   SaveFcn(defaultName) returns the path to write to, or '' to cancel; it
    %   asks with a dialog unless a test replaces it.

    properties
        App
        GetNet                  % @() the network shown, or []
        Ws = ''                 % workflow id, for the page key
        SaveFcn = @mns.ui.CircuitView.askPath
        Cur = []                % the network shown and its texts (tests read it)
    end
    properties (Access = private)
        K = {}; Title; SchBox; SchIn; SchAx; SchRow; ElTab; NetText; CopyBtn; Grid; LastKey = ''; Scale = 1
    end

    methods
        function v = CircuitView(app, getNet, ws)
            v.App = app; v.GetNet = getNet;
            if nargin > 2, v.Ws = ws; end
        end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme;
            g = uigridlayout(page, [3 1], 'RowHeight', {74, 'fit', 'fit'}, 'ColumnWidth', {'1x'}, 'Padding', 14, ...
                'RowSpacing', 12, 'BackgroundColor', T.BG, 'Scrollable', 'on');
            v.Grid = g;
            kg = W.grid(g, {'1x'}, repmat({'1x'}, 1, 5), 'ColumnSpacing', 10, 'BackgroundColor', T.BG);
            for i = 1:5, v.K{i} = W.kpi(kg); end
            % schematic
            [~, c] = W.cardGrid(g, {22, 340, 34}, {'1x'}, 'RowSpacing', 10);
            v.SchRow = c;
            v.Title = W.h3(c, 'Schematic');
            v.SchBox = uipanel(c, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'Scrollable', 'on', 'AutoResizeChildren', 'off', ...
                'SizeChangedFcn', @(~, ~) v.rescale());
            % a scrollable panel measures its children by their outer box, which for
            % an axes reaches past the drawing: the axes sits in an exact panel
            v.SchIn = uipanel(v.SchBox, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'Units', 'pixels', ...
                'Position', [1 1 10 10], 'AutoResizeChildren', 'off');
            v.SchAx = axes(v.SchIn, 'Units', 'pixels', 'Position', [1 1 10 10], 'Visible', 'off', 'HitTest', 'off', 'PickableParts', 'none');
            v.SchAx.Toolbar = []; disableDefaultInteractivity(v.SchAx);
            b = W.grid(c, {34}, {'fit', 'fit', 'fit', 'fit', 'fit', '1x', 'fit'}, 'ColumnSpacing', 8);
            W.primary(b, 'LTspice netlist (.cir)', @() v.export('cir'));
            W.button(b, 'LTspice schematic (.asc)', @() v.export('asc'));
            W.button(b, 'Schematic (.svg)', @() v.export('svg'));
            W.button(b, 'Schematic (.png)', @() v.export('png'));
            W.button(b, 'Bill of materials (.csv)', @() v.export('csv'));
            t = W.button(b, 'Analyse component tolerance', @() v.tolerance()); t.Layout.Column = 7;
            % elements and netlist
            g2 = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 12, 'BackgroundColor', T.BG);
            [~, e] = W.cardGrid(g2, {22, 'fit', 'fit'}, {'1x'});
            W.h3(e, 'Elements');
            v.ElTab = mns.ui.Table(e);
            W.note(e, 'Position 1 is at the source port.');
            [~, n] = W.cardGrid(g2, {34, 'fit'}, {'1x'});
            h = W.grid(n, {34}, {'1x', 'fit'});
            W.h3(h, 'Netlist');
            v.CopyBtn = W.button(h, 'Copy', @() v.copy());
            v.NetText = uitextarea(n, 'Editable', 'off', 'FontName', T.MONO, 'FontSize', 14, 'FontColor', T.INK, ...
                'BackgroundColor', T.hex('#f7f8fa'), 'WordWrap', 'off');
        end

        function render(v)
            n = v.GetNet();
            if isempty(n)
                for i = 1:5, v.K{i}.panel.Visible = 'off'; end
                v.Cur = []; v.LastKey = ''; return;
            end
            p = n.p; p.ZL = n.ZL;
            net = n;
            if ~isfield(n, 'comps') || isempty(n.comps), net.comps = mns.comps(n.X, n.kind, n.Rser, p.f0); end
            key = mat2str([n.X n.kind n.Rser n.ZL p.Zs p.f0 n.eta_tot], 17);
            if strcmp(key, v.LastKey) && strcmp(v.Title.Text, ['Schematic: ' n.name]), return; end
            v.LastKey = key;
            text = mns.netlistText(n.X, n.kind, n.Rser, n.ZL, p.Zs, p.f0, n.name);
            sch = mns.ui.Schematic(net, p);
            v.Cur = struct('n', net, 'src', n, 'p', p, 'text', text, 'sch', sch, 'svg', sch.svg());
            W = mns.ui.W; O = char(937);
            v.Title.Text = ['Schematic: ' n.name];
            for i = 1:5, v.K{i}.panel.Visible = 'on'; end
            v.K{1}.set('Elements', num2str(numel(n.X)), false);
            v.K{2}.set('&eta;<sub>tot</sub> (%)', W.pc(n.eta_tot), false);
            v.K{3}.set('&eta;<sub>loss</sub> (%)', W.pc(n.eta_loss), false);
            v.K{4}.set('&eta;<sub>match</sub> (%)', W.pc(n.eta_match), false);
            v.K{5}.set(['Z<sub>in</sub> (' O ')'], W.zfmt(n.Zin), true);
            v.Scale = 0; v.rescale();
            v.NetText.Value = text.lines;
            nl = numel(text.lines); v.NetText.Parent.RowHeight{2} = min(460, 21*nl + 20);
            cs = net.comps(end:-1:1); rows = cell(numel(cs), 7);
            for i = 1:numel(cs)
                c = cs(i);
                if c.type == 'L', el = 'inductor'; else, el = 'capacitor'; end
                rows(i, :) = {num2str(i), ['<b>' c.ref '</b>'], [c.place ' ' el], mns.eng(c.value, c.unit), ...
                    mns.toFixed(c.X, 3), mns.toFixed(c.Rser, 4), mns.toPrecisionStr(c.Q, 4)};
            end
            v.ElTab.set({'Position', 'Ref.', 'Element', 'Value', ['X (' O ')'], ['ESR (' O ')'], 'Q'}, rows, 'align', 'lllrrrr');
        end

        function scrollTo(v, where)
            % scroll the page (tests take screenshots of each part)
            scroll(v.Grid, where);
        end
        function f = export(v, kind, file)
            % write one export; file given (tests) or asked for
            f = '';
            if isempty(v.Cur), return; end
            c = v.Cur; n = c.n; p = c.p;
            stem = mns.ui.CircuitView.safeName(['mn_' n.name]);
            names = struct('cir', [stem '.cir'], 'asc', [stem '.asc'], 'svg', [stem '.svg'], 'png', [stem '.png'], 'csv', [stem '_bom.csv']);
            if nargin < 3, file = v.SaveFcn(names.(kind)); end
            if isempty(file) || isequal(file, 0), return; end
            switch kind
                case 'cir', mns.ui.CircuitView.writeText(file, [strjoin(c.text.lines, newline) newline]);
                case 'asc', mns.ui.CircuitView.writeText(file, mns.ascText(n.X, n.kind, n.Rser, n.ZL, p.Zs, p.f0));
                case 'svg', mns.ui.CircuitView.writeText(file, c.svg);
                case 'csv', mns.ui.CircuitView.writeText(file, mns.ui.CircuitView.bom(n));
                case 'png', mns.ui.CircuitView.writePng(c.sch, file);
            end
            f = file;
        end
    end

    methods (Access = private)
        function rescale(v)
            % enlarged to fill the panel when there is room; never reduced, a long
            % ladder scrolls
            if isempty(v.Cur), return; end
            s = v.Cur.sch; pos = getpixelposition(v.SchBox);
            k = max(1, min(1.35, (pos(3) - 8)/s.W));      % a few pixels short of the edge, or the panel scrolls
            if abs(k - v.Scale) < 1e-3, return; end
            v.Scale = k;
            wpx = round(s.W*k); hpx = round(s.H*k);
            v.SchIn.Position = [1 1 wpx hpx]; v.SchAx.Position = [1 1 wpx hpx];
            sb = 4; if wpx > pos(3) - 4, sb = 20; end      % room for the scroll bar
            if ~isequal(v.SchRow.RowHeight{2}, hpx + sb), v.SchRow.RowHeight{2} = hpx + sb; end
            s.draw(v.SchAx, k);
        end
        function copy(v)
            if isempty(v.Cur), return; end
            clipboard('copy', strjoin(v.Cur.text.lines, newline));
            v.CopyBtn.Text = 'Copied';
            t = timer('StartDelay', 1.2, 'TimerFcn', @(tm, ~) reset(tm), 'Name', 'MNStudioCopied');
            start(t);
            function reset(tm)
                if isvalid(v) && isvalid(v.CopyBtn), v.CopyBtn.Text = 'Copy'; end
                stop(tm); delete(tm);
            end
        end
        function tolerance(v)
            if isempty(v.Cur), return; end
            w = v.App.ws('tol');
            if ismethod(w, 'open'), w.open(v.Cur.src); end
        end
    end

    methods (Static)
        function s = safeName(s)
            s = regexprep(s, '[^A-Za-z0-9]+', '_'); s = regexprep(s, '^_|_$', '');
        end
        function t = bom(n)
            rows = {'Position,Reference,Placement,Type,Value,Unit,Reactance (ohm),ESR (ohm),Q'};
            cs = n.comps(end:-1:1);
            for i = 1:numel(cs)
                c = cs(i);
                rows{end+1} = strjoin({num2str(i), c.ref, c.place, c.type, mns.private_toExp(c.value, 6), c.unit, ...
                    mns.toFixed(c.X, 5), mns.toFixed(c.Rser, 6), mns.toFixed(c.Q, 2)}, ','); %#ok<AGROW>
            end
            t = [strjoin(rows, newline) newline];
        end
        function writeText(file, txt)
            fid = fopen(file, 'w', 'n', 'UTF-8');
            if fid < 0, error('mns:io', 'Cannot write %s.', file); end
            c = onCleanup(@() fclose(fid));
            fwrite(fid, unicode2native(txt, 'UTF-8'));
        end
        function writePng(sch, file)
            % three pixels per drawing unit, as the web edition's export
            f = figure('Visible', 'off', 'Units', 'pixels', 'Position', [1 1 sch.W sch.H], 'Color', [1 1 1]);
            c = onCleanup(@() close(f));
            ax = axes(f, 'Units', 'pixels', 'Position', [1 1 sch.W sch.H]);
            sch.draw(ax, 1);
            exportgraphics(ax, file, 'Resolution', 3*get(groot, 'ScreenPixelsPerInch'), 'BackgroundColor', [1 1 1]);
        end
        function f = askPath(name)
            [fn, pn] = uiputfile(['*' regexp(name, '\.\w+$', 'match', 'once')], 'Save as', name);
            if isequal(fn, 0), f = ''; else, f = fullfile(pn, fn); end
        end
    end
end
