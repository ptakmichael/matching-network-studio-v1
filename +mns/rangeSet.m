function S = rangeSet(Rmin, Rmax, Xmin, Xmax, nR, nX, nominal)
%RANGESET  A rectangular range of loads as a regular grid of states.
if ~(Rmin > 0), error('mns:input', 'Minimum resistance must be above 0 %s.', char(937)); end
if Rmin > Rmax, error('mns:input', 'Minimum resistance exceeds maximum resistance.'); end
if Xmin > Xmax, error('mns:input', 'Minimum reactance exceeds maximum reactance.'); end
if Rmax > Rmin, a = max(2, nR); else, a = 1; end
if Xmax > Xmin, b = max(2, nX); else, b = 1; end
R = zeros(1, a*b); X = R; q = 0;
for i = 0:a-1
    for j = 0:b-1
        q = q + 1;
        if a > 1, R(q) = Rmin + (Rmax - Rmin)*i/(a - 1); else, R(q) = Rmin; end
        if b > 1, X(q) = Xmin + (Xmax - Xmin)*j/(b - 1); else, X(q) = Xmin; end
    end
end
J = @mns.jsnum; O = char(937);
S = mns.makeSet(R, X, [], sprintf('Range: R %s to %s %s, X %s to %s %s', J(Rmin), J(Rmax), O, J(Xmin), J(Xmax), O));
if nargin >= 7 && ~isempty(nominal), S.nominal = nominal;
else, S.nominal = [0.5*(Rmin + Rmax), 0.5*(Xmin + Xmax)]; end
end
