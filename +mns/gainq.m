function g = gainq(X, kind, ZL, Zs, QL, QC)
%GAINQ  mns.gain with the nominal ESR model (port of mn_gainq).
g = mns.gain(X, kind, mns.esr(X, QL, QC), ZL, Zs);
end
