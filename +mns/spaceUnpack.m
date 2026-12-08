function X = spaceUnpack(P, u)
%SPACEUNPACK  Reactances (row) of a point u of a ladder search space.
if P.lp < 0, X = P.Xlo*sinh(u(:).'); else, X = P.sgn.*exp(u(:).'); end
end
