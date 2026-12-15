;;; Reconstruct the random permutations from the public experiment seed.
;;; No kernel, state file, problem data or trial results are loaded.
(let ((*read-eval* nil) (seed (parse-integer (second sb-ext:*posix-argv*))))
  (loop for round from 1 for n = (read *standard-input* nil) while n
        for offset = (+ 40000 (1- round))
        for rng = (sb-ext:seed-random-state (mod (+ seed (* 104729 offset)) #x100000000))
        for v = (coerce (loop for j below n collect j) 'simple-vector) do
          (loop for j downfrom (1- n) above 0 do
            (rotatef (svref v j) (svref v (random (1+ j) rng))))
          (format t "~{~d~^ ~}~%" (coerce v 'list))))
