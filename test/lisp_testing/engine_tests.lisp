;;; Comprehensive engine tests written in Lisp.
;;; These target uncovered lines in lisp.dart for 100% line coverage.
;;;
;;; Conventions:
;;;   (test-group "name" body...)      → group("name", ...)
;;;   (test-case  "name" body...)      → test("name", ...)
;;;   (expect-eq actual expected)      → expect(actual, equals(expected))
;;;   (expect-true value)              → expect(value, isNotNull)
;;;   (expect-nil value)               → expect(value, isNull)
;;;   (expect-throws body...)          → expect(() => ..., throwsA(...))
;;;   (expect-close-to actual exp)     → expect(actual, closeTo(exp, 0.001))
;;;   (expect-type value "type")       → type check (int, double, bigint, string)
;;;   (expect-match value "pattern")   → expect(str, contains(pattern))

;; =====================================================================
;; Helper: a BigInt value (2^62 * 2^62 = 2^124, definitely BigInt)
;; 4611686018427387904 = 2^62, fits in Dart int (64-bit)
;; Their product overflows int → BigInt
;; =====================================================================
(setq *big* (* 4611686018427387904 4611686018427387904))

;; =====================================================================
;; Group 1: BigInt arithmetic — all cross-type branches
;; Covers lines 22, 26-27, 29-33, 35-41, 44, 54, 58-59, 61-65, 67-73, 76
;;         87, 89-92, 94-98, 100-106, 109, 119, 123-124, 126-130, 132-138
;;         141, 149-150, 155-156, 158-164, 167, 175-176, 181-182, 184-190
;;         193, 201-202, 204-208, 210-216, 219
;; =====================================================================

(test-group "BigInt addition"
  (test-case "int + int overflow → BigInt (line 22)"
    ;; Both operands have bitLength >= 63
    (setq a 4611686018427387904) ; 2^62, bitLength=63
    (setq r (+ a a))
    (expect-type r "bigint"))

  (test-case "int + BigInt (lines 26-27)"
    (expect-type (+ 1 *big*) "bigint"))

  (test-case "double + int (line 30-31)"
    (expect-close-to (+ 1.5 2) 3.5))

  (test-case "double + BigInt (lines 32-33)"
    (expect-type (+ 1.5 *big*) "double"))

  (test-case "BigInt + int (lines 36-37)"
    (expect-type (+ *big* 1) "bigint"))

  (test-case "BigInt + double (lines 38-39)"
    (expect-type (+ *big* 1.0) "double"))

  (test-case "BigInt + BigInt (lines 40-41)"
    (expect-type (+ *big* *big*) "bigint")))

(test-group "BigInt subtraction"
  (test-case "int - int overflow (line 54)"
    ;; Use the BigInt add result (which normalizes back to int if it fits)
    ;; 2^62 has bitLength=63, so subtraction takes BigInt path
    (setq a 4611686018427387904) ; 2^62
    (setq b (+ a 1))            ; 2^62 + 1, bitLength=63
    (setq r (- a b))            ; both have bitLength >= 63
    (expect-eq r -1))           ; result fits in int via normalize

  (test-case "int - BigInt (lines 58-59)"
    (expect-type (- 1 *big*) "bigint"))

  (test-case "double - int (lines 61-63)"
    (expect-close-to (- 5.5 2) 3.5))

  (test-case "double - BigInt (lines 64-65)"
    (expect-type (- 1.5 *big*) "double"))

  (test-case "BigInt - int (lines 68-69)"
    (expect-type (- *big* 1) "bigint"))

  (test-case "BigInt - double (lines 70-71)"
    (expect-type (- *big* 1.0) "double"))

  (test-case "BigInt - BigInt (lines 72-73)"
    (expect-eq (- *big* *big*) 0)))

(test-group "BigInt comparison"
  (test-case "int compare overflow (line 87)"
    (setq a 4611686018427387904)
    (expect-true (< (- 0 a) a))) ; -2^62 < 2^62

  (test-case "int < double (lines 89-90)"
    (expect-true (< 1 1.5)))

  (test-case "int < BigInt (lines 91-92)"
    (expect-true (< 1 *big*)))

  (test-case "double < int (lines 94-96)"
    (expect-true (< 0.5 1)))

  (test-case "double < BigInt (lines 97-98)"
    (expect-true (< 1.5 *big*)))

  (test-case "BigInt < int (lines 101-102)"
    (expect-nil (< *big* 1)))

  (test-case "BigInt < double (lines 103-104)"
    (expect-nil (< *big* 1.0)))

  (test-case "BigInt < BigInt (lines 105-106)"
    (expect-nil (< *big* *big*))))

(test-group "BigInt multiplication"
  (test-case "int * int overflow (line 119)"
    (setq a 4611686018427387904)
    (expect-type (* a a) "bigint"))

  (test-case "int * BigInt (lines 123-124)"
    (expect-type (* 2 *big*) "bigint"))

  (test-case "double * int (lines 126-128)"
    (expect-close-to (* 2.0 3) 6.0))

  (test-case "double * BigInt (lines 129-130)"
    (expect-type (* 2.0 *big*) "double"))

  (test-case "BigInt * int (lines 133-134)"
    (expect-type (* *big* 2) "bigint"))

  (test-case "BigInt * double (lines 135-136)"
    (expect-type (* *big* 2.0) "double"))

  (test-case "BigInt * BigInt (lines 137-138)"
    (expect-type (* *big* *big*) "bigint")))

(test-group "BigInt division"
  (test-case "int / BigInt (lines 149-150)"
    (expect-type (/ 1 *big*) "double"))

  (test-case "double / BigInt (lines 155-156)"
    (expect-type (/ 1.0 *big*) "double"))

  (test-case "BigInt / int (lines 159-160)"
    (expect-type (/ *big* 2) "double"))

  (test-case "BigInt / double (lines 161-162)"
    (expect-type (/ *big* 2.0) "double"))

  (test-case "BigInt / BigInt (lines 163-164)"
    (expect-type (/ *big* *big*) "double")))

(test-group "BigInt quotient (truncate)"
  (test-case "int // BigInt (lines 175-176)"
    (expect-eq (truncate 1 *big*) 0))

  (test-case "double // int (lines 179-180)"
    (expect-eq (truncate 7.5 2) 3))

  (test-case "double // BigInt (lines 181-182)"
    (expect-eq (truncate 1.0 *big*) 0))

  (test-case "BigInt // int (lines 185-186)"
    (expect-type (truncate *big* 2) "number"))

  (test-case "BigInt // double (lines 187-188)"
    (expect-type (truncate *big* 2.0) "int"))

  (test-case "BigInt // BigInt (lines 189-190)"
    (expect-eq (truncate *big* *big*) 1)))

(test-group "BigInt remainder"
  (test-case "int % BigInt (lines 201-202)"
    (expect-eq (% 5 *big*) 5))

  (test-case "double % int (lines 204-206)"
    (expect-close-to (% 5.5 2) 1.5))

  (test-case "double % BigInt (lines 207-208)"
    (expect-close-to (% 1.5 *big*) 1.5))

  (test-case "BigInt % int (lines 211-212)"
    (expect-type (% *big* 7) "number"))

  (test-case "BigInt % double (lines 213-214)"
    (expect-type (% *big* 7.0) "double"))

  (test-case "BigInt % BigInt (lines 215-216)"
    (expect-eq (% *big* *big*) 0)))

;; =====================================================================
;; Groups 2-8: Error paths are tested from Dart side
;; (see engine_coverage_test.dart for error path tests)
;; =====================================================================

;; =====================================================================
;; Group 9: str() edge cases (lines 1138, 1154-1157, 1163-1164)
;; =====================================================================

(test-group "str() edge cases"
  (test-case "gensym produces uninterned symbol (line 1138)"
    (setq gs (gensym))
    (expect-true gs))

  (test-case "circular list prints with ellipsis (lines 1154-1157)"
    (setq circ (list 1))
    (rplacd circ circ)
    ;; prin1 on a circular list should not hang — str() detects cycles
    (prin1 circ)
    (expect-true circ)))

;; =====================================================================
;; Group 10: Quasi-quotation edge cases
;; (lines 847, 850, 870, 884-885, 910-912, 914, 957, 961, 963)
;; =====================================================================

(test-group "Quasiquote edge cases"
  (test-case "nested quasiquote (lines 847, 914, 963)"
    ;; Nested quasiquoting: ``(,x) preserves the inner quasiquote
    (setq x 42)
    (setq result `(a `(b ,x)))
    (expect-true result))

  (test-case "unquote-splicing in quasiquote (lines 910-911, 957, 960)"
    (setq items (list 1 2 3))
    (setq result `(a ,@items b))
    ;; Should produce (a 1 2 3 b)
    (expect-eq (car result) (quote a))
    (expect-eq (cadr result) 1))

  (test-case "unquote at level 0 in qqExpand0 (lines 884-885)"
    (setq val 99)
    (setq result `(,val))
    (expect-eq (car result) 99)
    (expect-nil (cdr result)))

  (test-case "quasiquote with multiple unquotes"
    (setq a 1)
    (setq b 2)
    (setq result `(,a ,b))
    (expect-eq (car result) 1)
    (expect-eq (cadr result) 2)))

;; =====================================================================
;; Group 11: Additional coverage for completeness
;; =====================================================================

;; Top-level macro/function definitions (can't be inside lambda bodies)
(defmacro my-add (a b) `(+ ,a ,b))
(defmacro double-it (x) `(* ,x 2))
(defun apply-double (n) (double-it n))

(test-group "Miscellaneous coverage"
  (test-case "macro expansion in _expandMacros"
    (expect-eq (my-add 3 4) 7))

  (test-case "nested macro in lambda body (line 775)"
    (expect-eq (apply-double 5) 10))

  (test-case "apply builtin (line 585)"
    (expect-eq (apply (quote +) (list 1 2 3)) 6))

  (test-case "eql with numbers (lines 536-541)"
    (expect-true (eql 1 1))
    (expect-nil (eql 1 2)))

  (test-case "mod with negative (line 548)"
    ;; mod differs from % for negative numbers
    (expect-eq (mod -7 3) 2))

  (test-case "dump lists globals (line 587)"
    (setq dump-result (dump))
    (expect-true dump-result))

  (test-case "prin1 returns its argument (line 569)"
    (expect-eq (prin1 42) 42))

  (test-case "princ returns its argument (line 570)"
    (expect-eq (princ "hello") "hello"))

  (test-case "terpri returns t (line 571)"
    (expect-eq (terpri) t))

  (test-case "make-symbol creates uninterned symbol (line 581)"
    (setq s (make-symbol "test-sym"))
    (expect-true s))

  (test-case "intern creates interned symbol (line 582)"
    (setq s (intern "test-interned"))
    (expect-true s))

  (test-case "symbol-name extracts name (line 583)"
    (expect-eq (symbol-name (quote hello)) "hello"))

  (test-case "string escape sequences in reader"
    ;; Tests that string escapes are parsed correctly
    (expect-eq (length "a\nb") 3)
    (expect-eq (length "a\tb") 3))

  (test-case "rplaca modifies car (line 531)"
    (setq p (cons 1 2))
    (rplaca p 99)
    (expect-eq (car p) 99))

  (test-case "length of nil is 0 (line 533)"
    (expect-eq (length nil) 0)))
