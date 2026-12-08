function o = metrics(QL, QC, ZL, Zs)
%METRICS  Closed-form quantities (port of mn_metrics).
rad = sqrt((QC*QC + 1)*(QL*QL + 1));
o.QL = QL; o.QC = QC;
o.q_plus = (QL - QC + rad)/(QC*QL + 1);
o.q_minus = (QL - QC - rad)/(QC*QL + 1);
o.kappa_min = (QC + QL)/rad;
o.delta = (QL - QC)/(QL*QC + 1);
o.loss_per_decade = 1 - 10^(-o.kappa_min);
RL = ZL(1); Rs = Zs(1); Xs = Zs(2); k = o.kappa_min;
if RL > Rs, o.Rin_star = Rs*(1 + k)/(1 - k); else, o.Rin_star = Rs*(1 - k)/(1 + k); end
o.Zin_star = [o.Rin_star, -Xs];
o.eta_match_star = 1 - k*k;
o.r_star = max(RL/o.Rin_star, o.Rin_star/RL);
o.eta_loss_ceiling = o.r_star^(-k);
o.eta_tot_star = o.eta_match_star*o.eta_loss_ceiling;
end
