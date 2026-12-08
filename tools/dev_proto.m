function dev_proto(name)
if nargin < 1, name = 'proto1'; end
t0 = tic;
f = uifigure('Position', [50 50 1100 640], 'Color', [0.933 0.941 0.953], 'Visible', 'off', 'Theme', 'light');
g = uigridlayout(f, [3 3], 'RowHeight', {54, 200, '1x'}, 'ColumnWidth', {312, '1x', 300}, 'Padding', 0, 'RowSpacing', 0, 'ColumnSpacing', 0);
hd = uipanel(g, 'BackgroundColor', hex('#14233a'), 'BorderType', 'none'); hd.Layout.Row = 1; hd.Layout.Column = [1 3];
uilabel(hd, 'Text', 'Matching Network Studio', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', 'w', 'Position', [18 15 300 24], 'FontName', 'Segoe UI');
b = uibutton(hd, 'Text', 'Single load', 'Position', [312 0 120 54], 'BackgroundColor', hex('#1f3350'), 'FontColor', 'w', 'FontSize', 15.5, 'FontWeight', 'bold');
try, b.Interpreter = 'html'; catch, end
uipanel(hd, 'Position', [312 0 120 3], 'BackgroundColor', hex('#6ea8ff'), 'BorderType', 'none');
s = uipanel(g, 'BackgroundColor', 'w', 'BorderType', 'none'); s.Layout.Row = [2 3]; s.Layout.Column = 1;
uilabel(s, 'Text', 'LOAD IMPEDANCE, Z<sub>L</sub>', 'Interpreter', 'html', 'Position', [16 540 280 20], 'FontSize', 13.5, 'FontWeight', 'bold', 'FontColor', hex('#434a55'));
uieditfield(s, 'Value', '0.2404', 'Position', [16 480 136 34], 'FontSize', 15);
nb = uibutton(s, 'Position', [16 380 280 54], 'BackgroundColor', hex('#e6eefa'), 'HorizontalAlignment', 'left');
try
    nb.Interpreter = 'html';
    nb.Text = '<table width="260"><tr><td><b>N = 2, Low-pass</b></td><td align="right"><b>47.76 %</b></td></tr><tr><td colspan=2><font color="#666e7a">Cp Ls</font></td></tr></table>';
catch e, disp(e.message); end
p = uipanel(s, 'Position', [16 300 280 54], 'BackgroundColor', 'w', 'ButtonDownFcn', @(~,~) disp('panel click'));
uilabel(p, 'Text', '<b>Panel item</b> <span style="float:right">72.64 %</span>', 'Interpreter', 'html', 'Position', [6 20 260 24]);
t = uitable(g, 'Data', {'<b>Network</b>', 'η<sub>tot</sub> (%)'; 'N = 2, Low-pass', '47.76'; 'N = 2, High-pass', '57.05'}, 'ColumnName', {}, 'RowName', {});
t.Layout.Row = 2; t.Layout.Column = 2;
try, addStyle(t, uistyle('Interpreter', 'html')); catch e, disp(['uistyle html: ' e.message]); end
addStyle(t, uistyle('BackgroundColor', hex('#e6eefa')), 'row', 3);
ax = axes(g); ax.Layout.Row = 3; ax.Layout.Column = [2 3];
text(ax, 0.1, 0.5, '\eta_{tot} = 72.64 %, Z_{in} = 50 + j0.1 \Omega', 'FontSize', 15, 'FontName', 'Segoe UI', 'BackgroundColor', 'w', 'EdgeColor', hex('#1baf7a'));
ln = uilabel(g, 'Text', 'Impedance trajectory, Z<sub>0</sub> = 50 Ω, η<sub>match</sub>', 'Interpreter', 'html', 'FontSize', 16); ln.Layout.Row = 2; ln.Layout.Column = 3;
fprintf('build %.2f s\n', toc(t0));
t1 = tic; drawnow; fprintf('first drawnow %.2f s\n', toc(t1));
exportapp(f, fullfile(pwd, 'tests', 'qa', 'proto', [name '.png']));
fprintf('total %.2f s\n', toc(t0));
delete(f);
end
function c = hex(h), c = sscanf(h(2:end), '%2x%2x%2x', [1 3])/255; end
