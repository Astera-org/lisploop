;;; Cuts that the walker cannot derive, each from reading the code. One entry:
;;;   (CALLER CALLEE ((SPECIAL VALUE) ...) "why")
;;; While every SPECIAL still has VALUE (its load-time value) in the analysis, the reference from
;;; CALLER to CALLEE is dead. Each entry is checked by the dynamic run: CALLEE must not have run.
((initial-routes demand-route ((*refine-requirements* nil))
  "initial-routes has two references. The second is under (and *refine-requirements* ...). The first needs a problem with a variant-hole and no variants. Only make-probe-grid-fold (synth.lisp) makes a problem with :variant-hole, with one variant for each term of STARTS, and it returns nil before that when STARTS is empty unless *refine-requirements* is :joint or :select. Nothing removes variants."))
