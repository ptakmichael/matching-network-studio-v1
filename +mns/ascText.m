function txt = ascText(X, kind, Rser, ZL, Zs, f0)
%ASCTEXT  LTspice schematic (.asc) of the network, as the web edition writes it.
w0 = 2*pi*f0; names = mns.refdes(X, kind);
W = {}; S = {}; F = {}; e9 = @(v) mns.fmtE(v, 9);
    function wire(x1, y1, x2, y2)
        if x1 ~= x2 || y1 ~= y2, W{end+1} = sprintf('WIRE %d %d %d %d', x1, y1, x2, y2); end
    end
    function x = hpart(sym, name, value, x, y, extra)
        pitch = 96;
        if strcmp(sym, 'cap'), top = 0; bot = 64; else, top = 16; bot = 96; end
        S{end+1} = sprintf('SYMBOL %s %d %d R90', sym, x + bot, y - 16);
        S{end+1} = 'WINDOW 0 0 56 VBottom 2';
        S{end+1} = 'WINDOW 3 32 56 VTop 2';
        S{end+1} = ['SYMATTR InstName ' name];
        S{end+1} = ['SYMATTR Value ' value];
        if ~isempty(extra), S{end+1} = ['SYMATTR SpiceLine ' extra]; end
        wire(x + bot - top, y, x + pitch + 32, y);
        x = x + pitch + 32;
    end
    function vpart(sym, name, value, x, y, extra)
        if strcmp(sym, 'cap'), top = 0; bot = 64; else, top = 16; bot = 96; end
        S{end+1} = sprintf('SYMBOL %s %d %d R0', sym, x - 16, y + 32 - top);
        S{end+1} = ['SYMATTR InstName ' name];
        S{end+1} = ['SYMATTR Value ' value];
        if ~isempty(extra), S{end+1} = ['SYMATTR SpiceLine ' extra]; end
        wire(x, y, x, y + 32);
        yb = y + 32 + (bot - top);
        wire(x, yb, x, yb + 16);
        F{end+1} = sprintf('FLAG %d %d 0', x, yb + 16);
    end
y0 = 0; x = 0;
S = {sprintf('SYMBOL voltage %d %d R0', x, y0 - 16), 'WINDOW 123 24 124 Left 2', 'WINDOW 39 0 0 Left 0', ...
    'SYMATTR InstName V1', 'SYMATTR Value 0', 'SYMATTR Value2 AC 1'};
F{end+1} = sprintf('FLAG %d %d 0', x, y0 + 96); wire(x, y0 + 80, x, y0 + 96);
x = hpart('res', 'Rs', e9(Zs(1)), x, y0, '');
if Zs(2) > 1e-15, x = hpart('ind', 'Ls', e9(Zs(2)/w0), x, y0, 'Rser=0');
elseif Zs(2) < -1e-15, x = hpart('cap', 'Cs', e9(1/(w0*abs(Zs(2)))), x, y0, ''); end
F{end+1} = sprintf('FLAG %d %d N_in', x, y0);
for i = numel(X):-1:1
    isL = X(i) > 0;
    if isL, sym = 'ind'; val = X(i)/w0; else, sym = 'cap'; val = 1/(w0*abs(X(i))); end
    extra = ['Rser=' e9(Rser(i))];
    if kind(i) == 1, x = hpart(sym, names{i}, e9(val), x, y0, extra);
    else, vpart(sym, names{i}, e9(val), x, y0, extra); wire(x, y0, x + 64, y0); x = x + 64; end
end
x = hpart('res', 'R_L', e9(ZL(1)), x, y0, '');
if abs(ZL(2)) > 1e-15, F{end+1} = sprintf('FLAG %d %d N_ld', x, y0); end
if ZL(2) > 1e-15, vpart('ind', 'L_L', e9(ZL(2)/w0), x, y0, 'Rser=0');
elseif ZL(2) < -1e-15, vpart('cap', 'C_L', e9(1/(w0*abs(ZL(2)))), x, y0, '');
else, wire(x, y0, x, y0 + 48); F{end+1} = sprintf('FLAG %d %d 0', x, y0 + 48); end
RLs = e9(ZL(1)); Pav = e9(1/(8*Zs(1))); fs = e9(f0);
dir = {'.options meascplxfmt=cartesian', ...
    sprintf('.ac dec 401 %s %s', e9(f0/10), e9(f0*10)), ...
    sprintf('.meas AC I_re FIND re(I(R_L)) AT=%s', fs), ...
    sprintf('.meas AC I_im FIND im(I(R_L)) AT=%s', fs), ...
    sprintf('.meas AC Eta_pct PARAM 100*(0.5*(I_re*I_re+I_im*I_im)*%s)/%s', RLs, Pav)};
for k = 1:numel(dir), dir{k} = sprintf('TEXT 0 %d Left 2 !%s', y0 + 176 + 32*(k-1), dir{k}); end
all = [{'Version 4', sprintf('SHEET 1 %d 480', max(880, x + 200))}, W, F, S, dir];
txt = [strjoin(all, newline) newline];
end
