function s = topoName(t)
switch t
    case 'lowpass', s = 'Low-pass';
    case 'highpass', s = 'High-pass';
    otherwise, s = 'Unconstrained';
end
end
