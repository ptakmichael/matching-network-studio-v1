function s = topoShort(t)
%TOPOSHORT  LP, HP or FR, the short name of a topology.
switch t
    case 'lowpass', s = 'LP';
    case 'highpass', s = 'HP';
    otherwise, s = 'FR';
end
end
