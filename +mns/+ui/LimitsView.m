classdef LimitsView < handle
    %LIMITSVIEW  The Limits map: one Smith chart filling the page. The
    %   workflow (mns.ui.LimitsWs) computes and paints it.

    properties
        Ws
        Chart
    end

    methods
        function v = LimitsView(ws), v.Ws = ws; end
        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme;
            g = W.grid(page, {'1x'}, {'1x'}, 'Padding', 14, 'BackgroundColor', T.BG);
            [~, c] = W.cardGrid(g, {'1x'}, {'1x'});
            ws = v.Ws;
            v.Chart = mns.ui.SmithChart(c, ws.App, 'PageKey', 'limits__map', 'OnView', @(~) ws.viewChanged(), ...
                'OnPick', @(gx, gy) ws.select(gx, gy), 'OnLeave', @() ws.left());
        end
        function render(~), end
    end
end
