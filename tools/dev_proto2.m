function dev_proto2()
f = uifigure('Position', [50 50 1000 700], 'Visible', 'off', 'Theme', 'light', 'Color', 'w');
g = uigridlayout(f, [2 2], 'RowHeight', {54, '1x'}, 'ColumnWidth', {160, '1x'}, 'Padding', 0, 'RowSpacing', 0, 'ColumnSpacing', 0);
L = uilabel(g, 'Text', 'Single load', 'BackgroundColor', [0.122 0.2 0.314], 'FontColor', 'w', 'FontSize', 15.5, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'FontName', 'Segoe UI');
L.Layout.Row = 1; L.Layout.Column = 1;
png = fullfile(tempdir, 'mns_clear.png'); imwrite(zeros(2, 2, 3, 'uint8'), png, 'Alpha', zeros(2, 2));
im = uiimage(g, 'ImageSource', png, 'ScaleMethod', 'stretch', 'ImageClickedFcn', @(~,~) disp('tab clicked'));
im.Layout.Row = 1; im.Layout.Column = 1;
ax = axes(g); ax.Layout.Row = 2; ax.Layout.Column = [1 2];
axis(ax, 'equal'); hold(ax, 'on'); ax.XLim = [-1.14 1.14]; ax.YLim = [-1.14 1.14]; axis(ax, 'off');
disableDefaultInteractivity(ax); ax.Toolbar.Visible = 'off';
im2 = image(ax, 'XData', [-1 1], 'YData', [-1 1], 'CData', rand(181, 181, 3));
ln = line(ax, nan, nan, 'Color', [1 1 1 0.42]);
th = linspace(0, 2*pi, 400);
line(ax, cos(th), sin(th), 'Color', [0.56 0.59 0.64], 'LineWidth', 1.4);
drawnow;
% zoom loop: limits + grid regeneration
N = 30; t = tic;
for k = 1:N
    s = 1.14*0.97^k;
    ax.XLim = [-s s]; ax.YLim = [-s s];
    X = []; Y = [];
    for r = [0.2 0.5 1 2 5]
        c = r/(1+r); rad = 1/(1+r); a = linspace(0, 2*pi, 57);
        X = [X, c + rad*cos(a), NaN]; Y = [Y, rad*sin(a), NaN]; %#ok<AGROW>
    end
    ln.XData = X; ln.YData = Y;
    drawnow limitrate
end
drawnow; fprintf('zoom step %.1f ms\n', toc(t)/N*1e3);
t = tic;
for k = 1:N
    im2.CData = rand(181, 181, 3); drawnow;
end
fprintf('181 bitmap update %.1f ms\n', toc(t)/N*1e3);
exportapp(f, fullfile(pwd, 'tests', 'qa', 'proto', 'proto3.png'));
delete(f);
end
