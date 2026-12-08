function dev_dbg_pool()
app = dev_app('', 40);
c = app.WS{1}.views(1).view.Chart;
ax = c.Ax;
for h = ax.Children'
    if isa(h, 'matlab.graphics.primitive.Line') || isa(h, 'matlab.graphics.chart.primitive.Line')
        fprintf('%-6s n=%4d vis=%s ls=%s mk=%s col=%s lw=%.2f\n', class(h), numel(h.XData), h.Visible, h.LineStyle, h.Marker, mat2str(h.Color, 3), h.LineWidth);
    else
        fprintf('%s vis=%s\n', class(h), h.Visible);
    end
end
d = c.Data.traces;
for t = d, fprintf('trace mode=%s n=%d dash=%s color=%s alpha=%g w=%g name=%s\n', t.mode, numel(t.x), t.dash, mat2str(t.lineColor,3), t.lineAlpha, t.lineWidth, t.name); end
end
