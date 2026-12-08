function out = netlistText(X, kind, Rser, ZL, Zs, f0, note)
%NETLISTTEXT  LTspice netlist of the network between source and load
%   (port of mn_netlist_text, with the changes measured in LTspice 24.1.7:
%   no 1e-12 ohm wire resistors, .options meascplxfmt=cartesian, and Rser=0
%   on ideal source and load inductors). out.lines is a cell array of lines.
if nargin < 7, note = ''; end
w0 = 2*pi*f0; Rs = Zs(1); RL = ZL(1);
g = mns.gain(X, kind, Rser, ZL, Zs); eta = g.eta_tot; Zin = g.Zin;
P = 1/(8*Rs);
e9 = @(v) mns.fmtE(v, 9);
zfmt = @(z, p) [mns.fmtG(z(1), p), mns.sgn(mns.fmtG(z(2), p), z(2)), 'j'];
L = {};
if isempty(note), L{end+1} = sprintf('* Matching network, %d element(s)', numel(X));
else, L{end+1} = sprintf('* Matching network, %d element(s)  --  %s', numel(X), note); end
L{end+1} = sprintf('* Z_L = %s   Z_s = %s   f0 = %s Hz', zfmt(ZL, 6), zfmt(Zs, 6), mns.fmtG(f0, 6));
L{end+1} = sprintf('* eta_tot = %s %%   Z_in = %s%sj', fx(eta*100, 4), fx(Zin(1), 4), mns.sgn(fx(Zin(2), 4), Zin(2)));
L{end+1} = '* Element ESR is written as Rser= on each part, matching the ABCD model.';
L{end+1} = ['.param f0 = ' e9(f0)];
L{end+1} = ['.param P_avail = ' e9(P)];
L{end+1} = '';
L{end+1} = 'V1 V_src 0 AC 1';
Xs = Zs(2); srcX = abs(Xs) > 1e-15;
if srcX, n1 = 'N_src'; else, n1 = 'N_in'; end
L{end+1} = sprintf('R_s V_src %s %s', n1, e9(Rs));
if Xs > 1e-15, L{end+1} = sprintf('L_s N_src N_in %s Rser=0', e9(Xs/w0));
elseif Xs < -1e-15, L{end+1} = sprintf('C_s N_src N_in %s', e9(1/(w0*abs(Xs)))); end
node = 'N_in'; nc = 0; names = mns.refdes(X, kind);
for i = numel(X):-1:1
    Xi = X(i); Ri = Rser(i); isL = Xi > 0;
    if isL, val = Xi/w0; else, val = 1/(w0*abs(Xi)); end
    if kind(i) == 1
        nc = nc + 1; nxt = sprintf('N_%d', nc);
        L{end+1} = sprintf('%s %s %s %s Rser=%s', names{i}, node, nxt, e9(val), e9(Ri)); %#ok<AGROW>
        node = nxt;
    else
        L{end+1} = sprintf('%s %s 0 %s Rser=%s', names{i}, node, e9(val), e9(Ri)); %#ok<AGROW>
    end
end
XL = ZL(2);
if abs(XL) > 1e-15, ld = 'N_ld'; else, ld = '0'; end
L{end+1} = sprintf('R_L %s %s %s', node, ld, e9(RL));
if XL > 1e-15, L{end+1} = sprintf('L_L N_ld 0 %s Rser=0', e9(XL/w0));
elseif XL < -1e-15, L{end+1} = sprintf('C_L N_ld 0 %s', e9(1/(w0*abs(XL)))); end
L{end+1} = '';
L{end+1} = '* --- results print as (real,imaginary), in linear units ---';
L{end+1} = '.options meascplxfmt=cartesian';
L{end+1} = sprintf('.meas AC I_re FIND re(I(R_L)) AT=%s', e9(f0));
L{end+1} = sprintf('.meas AC I_im FIND im(I(R_L)) AT=%s', e9(f0));
L{end+1} = sprintf('.meas AC P_load PARAM 0.5*(I_re*I_re+I_im*I_im)*%s', e9(RL));
L{end+1} = sprintf('.meas AC P_avs  PARAM %s', e9(P));
L{end+1} = sprintf('.meas AC Eta      PARAM (0.5*(I_re*I_re+I_im*I_im)*%s)/%s', e9(RL), e9(P));
L{end+1} = sprintf('.meas AC Eta_pct  PARAM 100*(0.5*(I_re*I_re+I_im*I_im)*%s)/%s', e9(RL), e9(P));
L{end+1} = sprintf('* expected: Eta = %s  (Eta_pct = %s)', fx(eta, 6), fx(eta*100, 4));
L{end+1} = sprintf('.ac dec 401 %s %s', e9(f0/10), e9(f0*10));
L{end+1} = '.end';
out = struct('lines', {L}, 'eta', eta, 'Zin', Zin);
end

function s = fx(v, d)
% JavaScript toFixed: negative zero prints without its sign
if v == 0, v = 0; end
s = sprintf('%.*f', d, v);
end
