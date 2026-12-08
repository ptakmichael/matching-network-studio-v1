function s = lsig(X, kind)
%LSIG  Signature of a two-element section, such as '21CL'.
t = repmat('C', 1, numel(X)); t(X > 0) = 'L';
s = [sprintf('%d', kind) t];
end
