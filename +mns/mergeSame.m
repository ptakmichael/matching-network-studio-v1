function [X, kind] = mergeSame(X, kind, QL, QC)
%MERGESAME  Merge neighbouring elements of the same kind into one.
k = 1;
while k < numel(X)
    if kind(k) == kind(k+1)
        a = X(k); b = X(k+1);
        z1 = [abs(a)/(QL*(a >= 0) + QC*(a < 0)), a]; z2 = [abs(b)/(QL*(b >= 0) + QC*(b < 0)), b];
        if kind(k) == 1
            xi = z1(2) + z2(2);
        else
            d1 = z1(1)^2 + z1(2)^2; d2 = z2(1)^2 + z2(2)^2;
            yr = z1(1)/d1 + z2(1)/d2; yi = -z1(2)/d1 - z2(2)/d2;
            xi = -yi/(yr*yr + yi*yi);
        end
        X(k) = xi; X(k+1) = []; kind(k+1) = [];
    else
        k = k + 1;
    end
end
end
