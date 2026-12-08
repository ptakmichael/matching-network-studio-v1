function field(post, q)
%FIELD  Background job: the efficiency field over one window.
f = mns.fieldGrid(q.p, q.x0, q.x1, q.y0, q.y1, q.n);
f.view = q;
post('field', f);
end
