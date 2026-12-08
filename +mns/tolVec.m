function a = tolVec(t, n)
%TOLVEC  Tolerance per element (percent), clamped to [0, 99.9].
if isscalar(t), a = repmat(t, 1, n); else, a = t(:)'; end
if numel(a) ~= n, error('mns:input', 'Tolerance list needs %d entries.', n); end
a = min(max(a, 0), 99.9);
end
