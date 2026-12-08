function s = private_toExp(v, p)
%PRIVATE_TOEXP  JavaScript v.toExponential(p): exponent without zero padding.
s = sprintf('%.*e', p, v);
s = regexprep(s, 'e([+-])0*(\d)', 'e$1$2');
end
