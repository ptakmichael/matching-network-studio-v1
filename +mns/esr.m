function R = esr(X, QL, QC)
%ESR  Series resistance of each element from the nominal model Rser = |X|/Q.
R = abs(X) ./ (QL*(X >= 0) + QC*(X < 0));
end
