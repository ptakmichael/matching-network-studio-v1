function [nu, nt] = geoGrid(n)
%GEOGRID  Dijkstra grid for a chart grid: n in ln R, 83 % of it in angle.
nu = n; nt = max(11, round(0.83*n));
end
