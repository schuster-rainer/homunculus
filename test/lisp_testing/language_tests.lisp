;;; Language tests for nukata Lisp — ported from nukata_engine_test.dart.
;;;
;;; These test the Lisp language itself: atoms, arithmetic, lists,
;;; closures, macros, iteration, etc.

;; ── Atoms / Literals ────────────────────────────────────────────────

(test-group "atoms and literals"
  (test-case "nil"
    (expect-nil nil))

  (test-case "t"
    (expect-true t))

  (test-case "integer"
    (expect-eq 42 42))

  (test-case "negative integer"
    (expect-eq -7 -7))

  (test-case "float"
    (expect-close-to 3.14 3.14))

  (test-case "string"
    (expect-eq "hello" "hello"))

  (test-case "empty string"
    (expect-eq "" ""))

  (test-case "string with escape sequences"
    (expect-eq (length "line1\nline2") 11)))

;; ── Arithmetic ──────────────────────────────────────────────────────

(test-group "arithmetic"
  (test-case "addition"
    (expect-eq (+ 1 2) 3))

  (test-case "addition variadic"
    (expect-eq (+ 1 2 3 4 5) 15))

  (test-case "addition zero args"
    (expect-eq (+) 0))

  (test-case "subtraction"
    (expect-eq (- 10 3) 7))

  (test-case "unary negation"
    (expect-eq (- 5) -5))

  (test-case "subtraction variadic"
    (expect-eq (- 100 10 20 30) 40))

  (test-case "multiplication"
    (expect-eq (* 3 4) 12))

  (test-case "multiplication variadic"
    (expect-eq (* 2 3 4) 24))

  (test-case "multiplication zero args"
    (expect-eq (*) 1))

  (test-case "division"
    (expect-eq (/ 10 2) 5))

  (test-case "division float result"
    (expect-close-to (/ 7 2) 3.5))

  (test-case "modulo"
    (expect-eq (% 10 3) 1))

  (test-case "mod"
    (expect-eq (mod 10 3) 1))

  (test-case "truncate single arg"
    (expect-eq (truncate 7.8) 7))

  (test-case "truncate with divisor"
    (expect-eq (truncate 10 3) 3))

  (test-case "nested arithmetic"
    (expect-eq (+ (* 2 3) (- 10 4)) 12))

  (test-case "deeply nested"
    (expect-eq (+ 1 (* 2 (- 10 (/ 8 2)))) 13)))

;; ── Comparison ──────────────────────────────────────────────────────

(test-group "comparison"
  (test-case "< true"
    (expect-true (< 1 2)))

  (test-case "< false"
    (expect-nil (< 2 1)))

  (test-case "> true"
    (expect-true (> 5 3)))

  (test-case "> false"
    (expect-nil (> 3 5)))

  (test-case "<= true (less)"
    (expect-true (<= 1 2)))

  (test-case "<= true (equal)"
    (expect-true (<= 2 2)))

  (test-case ">= true"
    (expect-true (>= 5 5)))

  (test-case "= equal"
    (expect-true (= 42 42)))

  (test-case "= not equal"
    (expect-nil (= 42 43)))

  (test-case "/= not equal"
    (expect-true (/= 1 2)))

  (test-case "/= equal"
    (expect-nil (/= 1 1)))

  (test-case "eq identity"
    (expect-true (eq t t)))

  (test-case "eq nil"
    (expect-true (eq nil nil)))

  (test-case "eql numbers"
    (expect-true (eql 42 42)))

  (test-case "equal deep"
    (expect-true (equal (list 1 2 3) (list 1 2 3))))

  (test-case "equal different"
    (expect-nil (equal (list 1 2) (list 1 3)))))

;; ── Type Predicates ─────────────────────────────────────────────────

(test-group "type predicates"
  (test-case "atom on number"
    (expect-true (atom 1)))

  (test-case "atom on nil"
    (expect-true (atom nil)))

  (test-case "atom on list"
    (expect-nil (atom (list 1 2))))

  (test-case "consp on list"
    (expect-true (consp (list 1))))

  (test-case "consp on atom"
    (expect-nil (consp 42)))

  (test-case "numberp on number"
    (expect-true (numberp 3)))

  (test-case "numberp on string"
    (expect-nil (numberp "a")))

  (test-case "stringp on string"
    (expect-true (stringp "abc")))

  (test-case "stringp on number"
    (expect-nil (stringp 1)))

  (test-case "not on nil"
    (expect-true (not nil)))

  (test-case "not on t"
    (expect-nil (not t)))

  (test-case "null on nil"
    (expect-true (null nil)))

  (test-case "listp on list"
    (expect-true (listp (list 1 2))))

  (test-case "listp on nil"
    (expect-true (listp nil)))

  (test-case "listp on atom"
    (expect-nil (listp 42))))

;; ── List Operations ─────────────────────────────────────────────────

(test-group "list operations"
  (test-case "cons"
    (setq lx (cons 1 2))
    (expect-eq (car lx) 1)
    (expect-eq (cdr lx) 2))

  (test-case "list"
    (expect-eq (car (list 10 20 30)) 10))

  (test-case "car of nil returns nil"
    (expect-nil (car nil)))

  (test-case "cdr of nil returns nil"
    (expect-nil (cdr nil)))

  (test-case "cadr"
    (expect-eq (cadr (list 1 2 3)) 2))

  (test-case "caddr"
    (expect-eq (caddr (list 1 2 3)) 3))

  (test-case "length"
    (expect-eq (length (list 1 2 3)) 3))

  (test-case "length of nil"
    (expect-eq (length nil) 0))

  (test-case "append"
    (expect-true (equal (append (list 1 2) (list 3 4)) (list 1 2 3 4))))

  (test-case "nreverse"
    (expect-true (equal (nreverse (list 1 2 3)) (list 3 2 1))))

  (test-case "last"
    (expect-eq (car (last (list 1 2 3))) 3))

  (test-case "mapcar"
    (defun test-double (x) (* x 2))
    (expect-true (equal (mapcar test-double (list 1 2 3)) (list 2 4 6))))

  (test-case "memq found"
    (expect-eq (car (memq 2 (list 1 2 3))) 2))

  (test-case "memq not found"
    (expect-nil (memq 9 (list 1 2 3))))

  (test-case "assoc"
    (setq test-al (list (list 1 "a") (list 2 "b")))
    (expect-eq (cadr (assoc 2 test-al)) "b"))

  (test-case "rplaca mutates car"
    (setq rp (cons 1 2))
    (rplaca rp 99)
    (expect-eq (car rp) 99))

  (test-case "rplacd mutates cdr"
    (setq rp2 (cons 1 2))
    (rplacd rp2 99)
    (expect-eq (cdr rp2) 99)))

;; ── Quote ───────────────────────────────────────────────────────────

(test-group "quote"
  (test-case "quote prevents evaluation"
    (expect-eq (car '(1 2 3)) 1))

  (test-case "quote symbol"
    (setq qx 'hello)
    (expect-eq (symbol-name qx) "hello")))

;; ── Quasiquote ──────────────────────────────────────────────────────

(test-group "quasiquote"
  (test-case "basic quasiquote with unquote"
    (setq qqx 42)
    (expect-eq (car `(,qqx 2 3)) 42))

  (test-case "quasiquote without unquote"
    (expect-eq (cadr `(1 2 3)) 2))

  (test-case "splicing unquote"
    (setq qqxs (list 2 3))
    (expect-true (equal `(1 ,@qqxs 4) (list 1 2 3 4)))))

;; ── Special Forms ───────────────────────────────────────────────────

(test-group "special forms"
  (test-case "setq defines global variable"
    (setq sf-foo 42)
    (expect-eq sf-foo 42))

  (test-case "setq multiple assignments"
    (setq sf-a 1 sf-b 2 sf-c 3)
    (expect-eq sf-a 1)
    (expect-eq sf-b 2)
    (expect-eq sf-c 3))

  (test-case "progn returns last value"
    (expect-eq (progn 1 2 3) 3))

  (test-case "progn with side effects"
    (progn (setq sf-x 10) (setq sf-y 20))
    (expect-eq (+ sf-x sf-y) 30))

  (test-case "cond first true clause"
    (expect-eq (cond (nil 1) (t 2) (t 3)) 2))

  (test-case "cond no match returns nil"
    (expect-nil (cond (nil 1) (nil 2))))

  (test-case "cond with multi-expression body"
    (expect-eq (cond (t (setq sf-z 10) (+ sf-z 5))) 15)))

;; ── Conditionals ────────────────────────────────────────────────────

(test-group "conditionals"
  (test-case "if true branch"
    (expect-eq (if t 1 2) 1))

  (test-case "if false branch"
    (expect-eq (if nil 1 2) 2))

  (test-case "if no else returns nil"
    (expect-nil (if nil 1)))

  (test-case "when true"
    (expect-eq (when t 42) 42))

  (test-case "when false"
    (expect-nil (when nil 42))))

;; ── Logic ───────────────────────────────────────────────────────────

(test-group "logic"
  (test-case "and all true"
    (expect-eq (and 1 2 3) 3))

  (test-case "and short-circuits on nil"
    (expect-nil (and 1 nil 3)))

  (test-case "or first truthy"
    (expect-eq (or nil nil 3) 3))

  (test-case "or all nil"
    (expect-nil (or nil nil nil)))

  (test-case "or short-circuits"
    (expect-eq (or 1 2 3) 1)))

;; ── Lambda / Closures ──────────────────────────────────────────────

;; Definitions at top level (can't be inside lambda bodies)
(defun make-adder (n) (lambda (x) (+ x n)))
(defun fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))
(defun my-list (&rest xs) xs)
(defun is-even (n) (if (= n 0) t (is-odd (- n 1))))
(defun is-odd (n) (if (= n 0) nil (is-even (- n 1))))
(defun apply-twice (f x) (f (f x)))
(defun inc (x) (+ x 1))

(test-group "lambda and closures"
  (test-case "basic lambda"
    (expect-eq ((lambda (x) (+ x 1)) 5) 6))

  (test-case "lambda multiple params"
    (expect-eq ((lambda (a b c) (+ a b c)) 1 2 3) 6))

  (test-case "lambda closure captures env"
    (setq add5 (make-adder 5))
    (expect-eq (add5 10) 15))

  (test-case "lambda rest args"
    (expect-eq (length ((lambda (x &rest y) y) 1 2 3 4)) 3))

  (test-case "defun factorial"
    (expect-eq (fact 5) 120))

  (test-case "defun with rest args"
    (expect-true (equal (my-list 1 2 3) (list 1 2 3))))

  (test-case "mutual recursion"
    (expect-true (is-even 4))
    (expect-true (is-odd 3))
    (expect-nil (is-even 3)))

  (test-case "higher-order function"
    (expect-eq (apply-twice inc 5) 7)))

;; ── Let / Letrec ───────────────────────────────────────────────────

(test-group "let and letrec"
  (test-case "let basic binding"
    (expect-eq (let ((x 10)) x) 10))

  (test-case "let multiple bindings"
    (expect-eq (let ((x 1) (y 2)) (+ x y)) 3))

  (test-case "let does not leak into outer scope"
    (setq let-x 100)
    (let ((let-x 1)) let-x)
    (expect-eq let-x 100))

  (test-case "let nested"
    (expect-eq (let ((x 1)) (let ((y 2)) (+ x y))) 3))

  (test-case "letrec allows recursive binding"
    (expect-eq
      (letrec ((lr-fact (lambda (n)
                 (if (<= n 1) 1 (* n (lr-fact (- n 1)))))))
        (lr-fact 6))
      720)))

;; ── Macros ──────────────────────────────────────────────────────────

(defmacro my-when (test body) `(if ,test ,body nil))
(defmacro my-begin (&rest body) `(progn ,@body))

(test-group "macros"
  (test-case "defmacro basic"
    (expect-eq (my-when t 42) 42)
    (expect-nil (my-when nil 42)))

  (test-case "defmacro with rest"
    (expect-eq (my-begin (setq mq 10) (+ mq 5)) 15)))

;; ── Iteration ──────────────────────────────────────────────────────

(test-group "iteration"
  (test-case "while loop"
    (setq wi 0)
    (setq wsum 0)
    (while (< wi 5) (setq wsum (+ wsum wi)) (setq wi (+ wi 1)))
    (expect-eq wsum 10))

  (test-case "dolist"
    (setq dl-result 0)
    (dolist (x (list 1 2 3 4)) (setq dl-result (+ dl-result x)))
    (expect-eq dl-result 10))

  (test-case "dolist with result form"
    (expect-eq
      (let ((s 0)) (dolist (x (list 1 2 3) s) (setq s (+ s x))))
      6))

  (test-case "dotimes"
    (setq dt-acc 0)
    (dotimes (i 5) (setq dt-acc (+ dt-acc i)))
    (expect-eq dt-acc 10))

  (test-case "dotimes with result form"
    (expect-eq
      (let ((s 0)) (dotimes (i 4 s) (setq s (+ s i))))
      6)))

;; ── Symbol Operations ──────────────────────────────────────────────

(test-group "symbol operations"
  (test-case "gensym creates unique symbols"
    (setq g1 (gensym))
    (setq g2 (gensym))
    (expect-nil (eq g1 g2)))

  (test-case "intern"
    (setq si (intern "hello"))
    (expect-eq (symbol-name si) "hello"))

  (test-case "make-symbol creates uninterned symbol"
    (setq su (make-symbol "foo"))
    (expect-eq (symbol-name su) "foo")))

;; ── Lisp Apply ──────────────────────────────────────────────────────

(defun test-add (a b) (+ a b))

(test-group "lisp apply"
  (test-case "apply built-in"
    (expect-eq (apply + (list 1 2 3)) 6))

  (test-case "apply lambda"
    (expect-eq (apply test-add (list 3 4)) 7)))

;; ── Multi-expression source ────────────────────────────────────────

(test-group "multi-expression source"
  (test-case "progn returns last"
    (expect-eq (progn (setq me-a 1) (setq me-b 2) (+ me-a me-b)) 3)))

;; ── Edge Cases ─────────────────────────────────────────────────────

(defun fib (n)
  (if (<= n 1) n
    (+ (fib (- n 1)) (fib (- n 2)))))

(defun compose (f g)
  (lambda (x) (f (g x))))

(defun dbl (x) (* x 2))

(test-group "edge cases"
  (test-case "deeply nested list"
    (expect-eq (car (car (car (list (list (list 42)))))) 42))

  (test-case "large number"
    (expect-eq (* 1000000 1000000) 1000000000000))

  (test-case "identity function"
    (expect-eq (identity 42) 42)
    (expect-eq (identity "hi") "hi")
    (expect-nil (identity nil)))

  (test-case "recursive fibonacci"
    (expect-eq (fib 10) 55))

  (test-case "higher-order with closure"
    (setq inc-then-dbl (compose dbl inc))
    (expect-eq (inc-then-dbl 3) 8))

  (test-case "nconc"
    (setq nc-a (list 1 2))
    (setq nc-b (list 3 4))
    (nconc nc-a nc-b)
    (expect-eq (length nc-a) 4))

  (test-case "comments in source are ignored"
    ;; This is a comment
    (expect-eq (+ 1 2) 3))

  (test-case "dotted pair"
    (setq ec-dp '(1 . 2))
    (expect-eq (car ec-dp) 1)
    (expect-eq (cdr ec-dp) 2))

  (test-case "print returns its argument"
    (expect-eq (print 42) 42)))
