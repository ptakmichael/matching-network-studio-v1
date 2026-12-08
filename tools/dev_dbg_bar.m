function dev_dbg_bar()
app = dev_shot('maps1', 'single', 'maps');
c = app.WS{1}.views(2).view.Chart;
ax = c.BarAx; p = ax.Parent;
fprintf('fig %s\n', mat2str(app.Fig.Position));
fprintf('panel Position %s pixpos %s\n', mat2str(p.Position), mat2str(getpixelposition(p)));
fprintf('ax Units %s Position %s Inner %s Outer %s XLim %s YLim %s PC %s\n', ax.Units, mat2str(ax.Position), mat2str(ax.InnerPosition), mat2str(ax.OuterPosition), mat2str(ax.XLim), mat2str(ax.YLim), ax.PositionConstraint);
fprintf('DataAspectRatio %s mode %s PlotBoxAspectRatioMode %s\n', mat2str(ax.DataAspectRatio), ax.DataAspectRatioMode, ax.PlotBoxAspectRatioMode);
fprintf('chart Ax Position %s XLim %s W %g H %g\n', mat2str(c.Ax.Position), mat2str(c.Ax.XLim), c.W, c.H);
fprintf('root col widths %s\n', strjoin(cellfun(@(x) char(string(x)), c.Root.ColumnWidth, 'UniformOutput', false), ' '));
fprintf('screen %s\n', mat2str(get(groot, 'ScreenSize')));
end
