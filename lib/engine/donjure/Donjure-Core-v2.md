# Donjure Core v2: Three Revolutionary Primitives

## Status

This is a FUTURE spec. Do NOT implement until the current Donjure
phases are stable. This document describes three new core primitives
to be added AFTER the existing core is working and tested.

These extend the existing five core primitives:
1. Effect System (Phase 2) — existing
2. Content-Addressable (Phase 3) — existing
3. Knowledge Graph (Phase 3b) — existing
4. Git Persistence (Phase 3b) — existing
5. Provenance (Phase 7) — existing
6. **Continuous Evaluation** — NEW (this doc)
7. **First-Class Diffs** — NEW (this doc)
8. **Bidirectional Evaluation** — NEW (this doc)

---

## Primitive 6: Continuous Evaluation (deflive)

### The Problem

Donjure has atoms and watches. But they're manual:

```clojure
;; You must explicitly set up reactivity
(def price (atom 100))
(def tax (atom 10))
(def total (atom 110))  ;; manually computed, manually maintained

;; If price changes, total is STALE
(reset! price 200)      ;; total is still 110. Wrong.

;; You need a manual watch to fix this
(add-watch price :update-total
  (fn [_ _ _ new-price]
    (reset! total (+ new-price @tax))))
;; Now total updates. But you wrote the wiring by hand.
;; For 50 atoms with 200 dependencies, this is unmaintainable.
;; An LLM generating this wiring WILL get it wrong.
```

### The Solution

`deflive` makes expressions that stay alive. They automatically
track their dependencies and re-evaluate when any dependency changes.

```clojure
(def price (atom 100))
(def tax (atom 10))

;; deflive: the expression is ALIVE. It re-evaluates automatically.
(deflive total (+ @price @tax))
;; total = 110

(reset! price 200)
;; total = 210. AUTOMATICALLY. No watch. No wiring. No manual anything.

(reset! tax 20)
;; total = 220. AUTOMATICALLY.
```

### How It Works

When `deflive` evaluates its body, it tracks every `deref` call.
Those become the dependency set. When any dependency changes,
the body re-evaluates and the live value updates.

```dart
class LiveExpression {
  final Function body;                  // the expression to evaluate
  final Set<Atom> dependencies;         // auto-detected on first eval
  Object? currentValue;                 // cached result
  final List<LiveExpression> dependents; // other lives that depend on this

  Object? evaluate(Environment env) {
    // 1. Start tracking derefs
    env.startTracking();

    // 2. Evaluate body
    currentValue = env.eval(body);

    // 3. Collect dependencies (every atom that was deref'd)
    dependencies = env.stopTracking();

    // 4. Register with each dependency
    for (final dep in dependencies) {
      dep.addDependent(this);
    }

    return currentValue;
  }

  void invalidate() {
    // A dependency changed. Re-evaluate.
    final oldValue = currentValue;
    currentValue = evaluate(env);

    // Only propagate if value actually changed
    if (currentValue != oldValue) {
      for (final dependent in dependents) {
        dependent.invalidate();
      }
    }
  }
}
```

### Dependency Graph = Knowledge Graph = Reactive Network

```clojure
(def users (atom []))
(def filter-text (atom ""))

(deflive active-users
  (filter :active @users))

(deflive filtered-users
  (if (empty? @filter-text)
    @active-users
    (filter #(includes? (:name %) @filter-text) @active-users)))

(deflive user-count
  (count @filtered-users))

(deflive summary
  (str @user-count " users found"))
```

This creates a dependency graph:

```
users ──→ active-users ──→ filtered-users ──→ user-count ──→ summary
                                ↑
filter-text ────────────────────┘
```

When `users` changes:
1. `active-users` re-evaluates
2. `filtered-users` re-evaluates (depends on active-users)
3. `user-count` re-evaluates (depends on filtered-users)
4. `summary` re-evaluates (depends on user-count)
5. Any UI watching `summary` re-renders

When `filter-text` changes:
1. `filtered-users` re-evaluates (depends on filter-text)
2. `user-count` re-evaluates
3. `summary` re-evaluates
4. `active-users` does NOT re-evaluate (doesn't depend on filter-text)

This IS the Knowledge Graph edges. The reactive network IS the
dependency graph. They're the same thing. No separate reactivity
system needed.

### Glitch-Free Propagation

Naive propagation can cause "glitches" — intermediate states that
are inconsistent:

```clojure
(def a (atom 1))
(deflive b (+ @a 1))     ;; b = 2
(deflive c (+ @a @b))    ;; c = 3

(reset! a 2)
;; Naive: b updates to 3, c sees a=2, b=2 (stale!) → c=4 (WRONG!)
;; Then c updates again with b=3 → c=5 (correct)
;; User briefly sees c=4. That's a glitch.
```

Solution: topological sort. Evaluate in dependency order.

```dart
void propagate(Set<LiveExpression> dirty) {
  // Topological sort: evaluate leaves before dependents
  final sorted = topologicalSort(dirty);
  for (final live in sorted) {
    live.evaluate(env);
    // Value is always consistent — all dependencies already updated
  }
  // Zero glitches. One pass. Correct.
}
```

### Integration with UI

`deflive` replaces `ui/derived` from Phase 9. It's more general
because it works on ANY expression, not just UI state:

```clojure
;; UI automatically re-renders when deflive values change
(defn user-screen []
  (ui/column
    (ui/text @summary :size 24)              ;; re-renders when summary changes
    (ui/text-field :value @filter-text        ;; re-renders when filter-text changes
                   :on-change #(reset! filter-text %))
    (ui/list :items @filtered-users           ;; re-renders when filtered-users changes
      (fn [user] (ui/text (:name user))))))

;; NO watches. NO subscriptions. NO setState.
;; deflive + watches on atoms = fully reactive system.
```

### For the LLM

The LLM doesn't need to think about reactivity. It defines data
relationships with `deflive` and the system handles the rest:

```clojure
;; LLM generates this. No manual wiring needed.
(deflive cart-total
  (reduce + 0 (map :price @cart-items)))

(deflive cart-with-tax
  (* @cart-total (+ 1.0 @tax-rate)))

(deflive can-checkout
  (and (pos? @cart-total)
       (some? @selected-address)
       (some? @payment-method)))
```

The LLM declares WHAT depends on WHAT. Donjure handles WHEN to
re-evaluate. This is impossible to get wrong.

### Tests

```dart
test('deflive auto-tracks dependencies', () {
  engine.eval('(def a (atom 1))');
  engine.eval('(deflive b (+ @a 10))');
  expect(engine.eval('@b'), equals(11));

  engine.eval('(reset! a 5)');
  expect(engine.eval('@b'), equals(15));  // auto-updated
});

test('deflive chains propagate', () {
  engine.eval('(def a (atom 1))');
  engine.eval('(deflive b (* @a 2))');
  engine.eval('(deflive c (+ @b 100))');
  expect(engine.eval('@c'), equals(102));

  engine.eval('(reset! a 5)');
  expect(engine.eval('@c'), equals(110));  // b=10, c=110
});

test('deflive glitch-free', () {
  engine.eval('(def a (atom 1))');
  engine.eval('(deflive b (+ @a 1))');
  engine.eval('(deflive c (+ @a @b))');
  // c should never see inconsistent state
  engine.eval('(def history (atom []))');
  engine.eval('(add-watch c :track (fn [_ _ _ v] (swap! history conj v)))');

  engine.eval('(reset! a 2)');
  // history should be [5], not [4, 5]
  expect(engine.eval('(count @history)'), equals(1));
  expect(engine.eval('(first @history)'), equals(5));
});

test('deflive only re-evaluates when dependencies change', () {
  engine.eval('(def a (atom 1))');
  engine.eval('(def b (atom 2))');
  engine.eval('(def eval-count (atom 0))');
  engine.eval('(deflive c (do (swap! eval-count inc) (+ @a 10)))');

  engine.eval('(reset! b 99)');  // b is NOT a dependency of c
  expect(engine.eval('@eval-count'), equals(1));  // c did NOT re-evaluate
});
```

---

## Primitive 7: First-Class Diffs

### What We Already Have (Implicit)

Persistent data + Content-Addressable + Git gives us implicit diffs:
two versions of a value share structure, and `env/diff` compares
content-hashes to find what changed. Git commits only the changed
blobs.

### What's New: Diffs as Explicit Values

A diff becomes a **first-class value** you can create, inspect,
compose, invert, serialize, and apply.

```clojure
;; Create a diff between two values
(def d (diff {:a 1 :b 2 :c 3}
             {:a 1 :b 99 :d 4}))
;; d = {:changed {:b {:from 2 :to 99}}
;;      :added   {:d 4}
;;      :removed {:c 3}}

;; A diff is a VALUE. You can store it, pass it, return it.
(type d)  ;; → :diff

;; Apply a diff
(apply-diff {:a 1 :b 2 :c 3} d)
;; → {:a 1 :b 99 :d 4}

;; Invert a diff
(def undo (invert-diff d))
(apply-diff {:a 1 :b 99 :d 4} undo)
;; → {:a 1 :b 2 :c 3}  — EXACT original

;; Compose diffs
(def d1 (diff v1 v2))
(def d2 (diff v2 v3))
(def d12 (compose-diff d1 d2))
(apply-diff v1 d12)  ;; → v3. Same as applying d1 then d2.

;; Diff on vectors
(def d (diff [1 2 3] [1 99 3 4]))
;; → {:changed {1 {:from 2 :to 99}}
;;    :appended [4]}

;; Diff on nested structures
(def d (diff {:user {:name "Alice" :age 30}}
             {:user {:name "Alice" :age 31}}))
;; → {:changed {:user {:changed {:age {:from 30 :to 31}}}}}
;; Minimal — only the path to the change.
```

### Why This Matters

#### 1. Git Commits as Diffs (smaller, faster)

```clojure
;; Instead of committing full snapshot trees:
(git/commit-snapshot full-state)  ;; writes all changed tree objects

;; Commit just the diff:
(git/commit-diff (diff @previous-state @current-state))
;; → only the changed paths. Tiny.

;; Reconstruct any state:
(reduce apply-diff initial-state (git/diff-log))
;; → Event Sourcing, naturally.
```

#### 2. Undo/Redo Stack (trivial)

```clojure
(def undo-stack (atom []))
(def redo-stack (atom []))

;; Every change automatically captured as a diff
(deflive auto-diff-tracker
  (let [d (diff @previous-state @current-state)]
    (when (seq d)
      (swap! undo-stack conj d)
      (reset! redo-stack []))))

;; Undo
(defn undo! []
  (when-let [d (peek @undo-stack)]
    (swap! undo-stack pop)
    (swap! redo-stack conj d)
    (swap! app-state #(apply-diff % (invert-diff d)))))

;; Redo
(defn redo! []
  (when-let [d (peek @redo-stack)]
    (swap! redo-stack pop)
    (swap! undo-stack conj d)
    (swap! app-state #(apply-diff % d))))
```

#### 3. Collaborative Merge

```clojure
;; Alice and Bob both modify the same state
(def alice-diff (diff base alice-state))
(def bob-diff (diff base bob-state))

;; Merge diffs — detect conflicts
(def merged (merge-diffs alice-diff bob-diff))
;; → {:merged {...} :conflicts [{:path [:users 3 :name]
;;                                :alice "Alice V2"
;;                                :bob "Robert"}]}

;; Auto-resolve or ask user
(if (empty? (:conflicts merged))
  (apply-diff base (:merged merged))
  (resolve-conflicts merged))
```

#### 4. Schema Migration

```clojure
;; Transform a diff to work with a new schema
(def old-diff (diff old-v1 old-v2))
;; old-diff talks about {:name "..."} (v1 schema)

(def migration {:name [:first-name :last-name]})

(def new-diff (transform-diff old-diff migration))
;; new-diff talks about {:first-name "..." :last-name "..."} (v2 schema)
;; Apply old changes to new schema
```

#### 5. Diff as Event (Event Sourcing, native)

```clojure
;; Every atom change produces a diff
;; The WAL is already a log of diffs
;; Replay = reduce apply-diff over the log

(defn replay-from [initial diffs]
  (reduce apply-diff initial diffs))

;; "Show me what happened between 3pm and 4pm"
(def changes (git/diffs-between "15:00" "16:00"))
;; → list of first-class diffs
;; Each one inspectable, invertible, composable
```

### Integration with Continuous Eval

```clojure
;; deflive produces diffs automatically
(deflive user-changes
  (diff @previous-users @users))
;; user-changes is always the latest diff
;; UI can show "what just changed" in real-time
```

### Tests

```dart
test('diff detects changes', () {
  final result = engine.eval('''
    (diff {:a 1 :b 2} {:a 1 :b 99 :c 3})
  ''');
  // changed: b, added: c
});

test('apply-diff produces correct result', () {
  engine.eval('(def d (diff {:a 1} {:a 2 :b 3}))');
  expect(engine.eval('(apply-diff {:a 1} d)'),
      equals({'a': 2, 'b': 3}));
});

test('invert-diff reverses change', () {
  engine.eval('(def old {:a 1 :b 2})');
  engine.eval('(def new {:a 1 :b 99})');
  engine.eval('(def d (diff old new))');
  expect(engine.eval('(apply-diff new (invert-diff d))'),
      equals({'a': 1, 'b': 2}));
});

test('compose-diff chains correctly', () {
  engine.eval('(def d1 (diff {:a 1} {:a 2}))');
  engine.eval('(def d2 (diff {:a 2} {:a 3}))');
  engine.eval('(def d12 (compose-diff d1 d2))');
  expect(engine.eval('(apply-diff {:a 1} d12)'),
      equals({'a': 3}));
});

test('nested diff is minimal', () {
  engine.eval('''
    (def d (diff {:user {:name "Alice" :age 30 :scores [1 2 3]}}
                 {:user {:name "Alice" :age 31 :scores [1 2 3]}}))
  ''');
  // Only age changed. Name and scores NOT in diff.
});
```

---

## Primitive 8: Bidirectional Evaluation

### The Concept

Normal eval: `code → result`
Bidirectional: `result → what code/input would produce this result?`

This is the most radical primitive. It combines Provenance (which
tells you where a value CAME from) with constraint solving (which
tells you what to CHANGE to get a different result).

### Basic: Pattern Matching + Constraint Solving

```clojure
;; "What inputs to + produce 10?"
(infer 10 '(+ ?a ?b))
;; → [{:a 0 :b 10} {:a 1 :b 9} {:a 2 :b 8} ...]
;; (infinite, lazy — returns solutions on demand)

;; "What input to inc produces 42?"
(infer 42 '(inc ?x))
;; → [{:x 41}]  — exactly one solution

;; "What map has :name = Alice and :active = true?"
(infer true '(:active {:name "Alice" :active ?x}))
;; → [{:x true}]
```

### Applied: UI Reverse Engineering

```clojure
;; The user sees a blue button. They want it red.
;; The system knows: this pixel came from render-button
;; Provenance says: render-button was called with {:color :blue}

;; Bidirectional eval:
(infer {:color :red}                    ;; desired output
       '(render-button ?params)         ;; the function that produced it
       {:constraints {:color :red}})    ;; what we want to change
;; → {:params {:color :red :label "Click me" :size :medium}}
;; → the system knows EXACTLY what to change

;; Even deeper:
;; WHERE did {:color :blue} come from?
(provenance (get-in @ui-tree [:button-3 :color]))
;; → (get theme :primary-color) in render-button, eval #234
;; → theme atom, set by (reset! theme dark-theme), eval #12
;; → dark-theme defined in themes.cljd, line 47

;; So "make the button red" = either:
;; a) change the button's :color directly (local)
;; b) change :primary-color in the theme (global)
;; c) add a conditional override for this button (specific)
;; The LLM gets ALL options with full provenance chains.
```

### Applied: Test Generation

```clojure
;; "What input to process-users produces an empty list?"
(infer []
       '(process-users ?input)
       {:within-spec UserList})
;; → [{:input [{:name "Alice" :active false}
;;              {:name "Bob" :active false}]}]
;; → automatically generated test case!

;; "What input causes this function to throw?"
(infer :throws
       '(validate-email ?input))
;; → [{:input ""} {:input nil} {:input "no-at-sign"}]
;; → edge cases found automatically
```

### Applied: Data Repair

```clojure
;; "This data fails validation. What's the minimal fix?"
(def broken-user {:name nil :age -5 :email "not-an-email"})

(infer true
       '(spec/valid? User ?fixed)
       {:minimize-diff broken-user})
;; → {:fixed {:name "" :age 1 :email "a@b.com"}}
;; → minimal changes to make it valid

;; With LLM assistance for better fixes:
(infer true
       '(spec/valid? User ?fixed)
       {:base broken-user
        :llm-assist true})
;; → {:fixed {:name "Unknown" :age 0 :email "unknown@placeholder.com"}}
```

### Implementation Levels

Not all of this needs to be built at once:

```
Level 1 (Pattern matching):
  (infer 42 '(+ ?a ?b) {:a 40})  → {:b 2}
  Simple unification. Prolog-style.
  Finite, deterministic solutions.

Level 2 (Provenance-guided):
  (infer :red '(:color ?widget))
  Uses provenance to trace WHERE values came from.
  Follows the chain backwards.
  No constraint solving — just lookup.

Level 3 (Constraint solving):
  (infer true '(spec/valid? User ?x) {:minimize-diff broken})
  Actual constraint propagation.
  Needs a solver (e.g. miniKanren embedded in Donjure).

Level 4 (LLM-assisted):
  (infer desired-output current-code {:llm-suggest true})
  LLM proposes code changes given the desired output.
  Uses provenance + constraints as context.
  This is where bidirectional eval meets the LLM loop.
```

### Integration with Continuous Eval

Bidirectional eval + deflive = reactive bidirectional constraints:

```clojure
(def a (atom 1))
(def b (atom 2))
(deflive c (+ @a @b))

;; Forward: change a → c updates
(reset! a 5)  ;; c = 7

;; BACKWARD: "I want c to be 10. What should a be?"
(infer 10 '(+ @a @b) {:solve-for :a :given {:b @b}})
;; → {:a 8}

;; Bidirectional binding (experimental):
(deflive-bidi c (+ @a @b)
  :inverse (fn [target] (reset! a (- target @b))))
;; Now: (reset! c 10) → a becomes 8, b stays 2
;; Spreadsheet-like bidirectional cells
```

### The miniKanren Connection

Bidirectional eval at Level 3 is essentially logic programming.
miniKanren is a minimal logic programming system (~300 lines)
that embeds perfectly in a Lisp/Clojure:

```clojure
;; miniKanren in Donjure
(run* [q]
  (fresh [a b]
    (== q [a b])
    (== (+ a b) 10)
    (>= a 0)
    (>= b 0)
    (integer? a)
    (integer? b)))
;; → ([0 10] [1 9] [2 8] ... [10 0])
```

miniKanren gives us `infer` for free. It's a natural fit because
Donjure is already a Lisp — miniKanren was designed to embed in
Lisp. ~300 lines of Dart for Level 3 bidirectional eval.

### Tests

```dart
test('infer basic unification', () {
  expect(engine.eval('(infer 42 \'(+ ?a ?b) {:a 40})'),
      equals({'b': 2}));
});

test('infer with provenance', () {
  engine.eval('(def color (atom :blue))');
  engine.eval('(deflive styled {:color @color :size 24})');
  // "what atom do I change to make :color = :red?"
  final result = engine.eval('''
    (infer :red '(:color @styled) {:trace true})
  ''');
  // Should trace back to the color atom
});

test('infer spec repair', () {
  engine.eval('(def-spec Pos pos-int?)');
  final result = engine.eval('''
    (infer true '(spec/valid? Pos ?x) {:minimize-diff -5})
  ''');
  expect(result['x'], equals(1));  // minimal valid value
});

test('bidirectional deflive', () {
  engine.eval('(def a (atom 3))');
  engine.eval('(def b (atom 4))');
  engine.eval('''
    (deflive-bidi hypotenuse
      (Math/sqrt (+ (* @a @a) (* @b @b)))
      :inverse (fn [target]
                 (reset! a (Math/sqrt (- (* target target) (* @b @b))))))
  ''');
  expect(engine.eval('@hypotenuse'), closeTo(5.0, 0.01));

  // Backward: set hypotenuse to 10, a adjusts
  engine.eval('(reset! hypotenuse 10)');
  // a should adjust so that sqrt(a² + 16) = 10 → a = sqrt(84) ≈ 9.16
  expect(engine.eval('@a'), closeTo(9.165, 0.01));
});
```

---

## How They Connect

```
           deflive                    diff                 infer
        (continuous)              (first-class)        (bidirectional)
             │                        │                      │
   ┌─────────┴─────────┐    ┌───────┴───────┐     ┌───────┴────────┐
   │ Auto-dependency    │    │ Values you can │     │ Reverse:       │
   │ tracking.          │    │ create, apply, │     │ result → code  │
   │ Re-eval on change. │    │ invert, merge. │     │ Uses provenance│
   │ Glitch-free.       │    │ Event sourcing.│     │ + constraints. │
   │ IS the reactive    │    │ Undo/redo.     │     │ LLM-assisted.  │
   │ network.           │    │ Collaboration. │     │                │
   └─────────┬──────────┘    └───────┬────────┘     └───────┬────────┘
             │                       │                       │
             └───────────────────────┼───────────────────────┘
                                     │
                              ┌──────┴──────┐
                              │ Together:    │
                              │             │
                              │ User says:  │
                              │ "make it red"│
                              │             │
                              │ 1. infer:   │
                              │    traces   │
                              │    color to │
                              │    source   │
                              │             │
                              │ 2. diff:    │
                              │    creates  │
                              │    {:color  │
                              │     :blue   │
                              │     → :red} │
                              │             │
                              │ 3. deflive: │
                              │    propagates│
                              │    change   │
                              │    through  │
                              │    reactive │
                              │    graph    │
                              │             │
                              │ UI updates. │
                              │ Git commits │
                              │ the diff.   │
                              │ Undo =      │
                              │ invert diff.│
                              └─────────────┘
```

---

## Implementation Order

```
When to build (AFTER existing phases are stable):

1. First-Class Diffs
   Simplest. Pure functions on persistent data.
   diff, apply-diff, invert-diff, compose-diff.
   No new eval machinery. ~200 lines Dart.
   Enables: explicit undo/redo, event sourcing, collaboration merge.

2. Continuous Evaluation (deflive)
   Requires: modifying the evaluator to track deref calls.
   Topological sort for glitch-free propagation.
   Replaces ui/derived, add-watch for most use cases.
   ~500 lines Dart.
   Enables: automatic reactivity, spreadsheet-style computation.

3. Bidirectional Evaluation (infer)
   Level 1 (pattern matching): ~200 lines, Prolog-style unification.
   Level 2 (provenance-guided): uses existing provenance system.
   Level 3 (constraint solving): embed miniKanren, ~300 lines.
   Level 4 (LLM-assisted): connects to agent system.
   Enables: reverse engineering UI, auto-test generation, data repair.
```

---

## Success Criteria

1. `deflive` auto-tracks dependencies and re-evaluates correctly
2. `deflive` chains propagate without glitches (topological order)
3. `deflive` only re-evaluates when actual dependencies change
4. `(diff a b)` produces minimal diff for maps, vectors, nested structures
5. `(apply-diff a (diff a b))` equals `b` for all persistent data types
6. `(apply-diff b (invert-diff (diff a b)))` equals `a`
7. `(compose-diff d1 d2)` equivalent to applying d1 then d2
8. `(infer result pattern)` finds correct solutions (Level 1)
9. `(infer value source {:trace true})` follows provenance chain (Level 2)
10. miniKanren integration solves constraint problems (Level 3)

---

## Beyond v2: Emergent Capabilities

Everything below emerges from combining the existing primitives.
No new core machinery needed — just new combinations.

### Dreaming: Background Evolution While the App Sleeps

The app is idle 23 hours a day. What if it evolves during that time?

```clojure
;; Background isolate runs while app is closed/idle

;; 18:01 — Performance optimization
;; "What was slow today?"
(let [slow-fns (filter #(> (:avg-time %) 16) (env/function-stats))]
  (doseq [f slow-fns]
    (let [snap (env/snapshot)
          variants (repeatedly 3
                     #(agent/ask optimizer {:fn f :target-ms 8}))]
      (let [best (max-by :score (map score-variant variants))]
        (git/commit-branch (str "dream/optimize-" (:name f)) best)))))

;; 18:15 — Unused code detection
;; "Which UI paths did the user NEVER visit?"
(let [unvisited (filter #(zero? (:visit-count %)) (env/screen-stats))]
  (doseq [screen unvisited]
    (let [redesigns (repeatedly 5
                      #(agent/ask ui-designer {:redesign screen}))]
      (git/commit-branch (str "dream/redesign-" (:name screen))
                         redesigns))))

;; 18:30 — Dependency updates
;; "Any new package versions available?"
;; → auto-update, test, commit if green

;; 19:00 — Learn from marketplace
;; "What do similar apps do better?"
(let [similar (market/search-similar (env/snapshot) :k 5)]
  (doseq [app similar]
    (let [ideas (agent/ask learner {:from app :improve (env/snapshot)})]
      (git/commit-branch "dream/marketplace-ideas" ideas))))

;; User opens app at 08:00:
;; "3 improvements overnight. Review?"
;; → user sees diffs, approves 2 of 3
;; → merged. App is better than yesterday.
;; → WITHOUT the user writing a single line.
```

This is not a cron job. This is an app that **forms hypotheses
about itself and tests them**.

Requires: Snapshots (branching), Agents (generation), Scoring
(evaluation), Git (persistence). All existing primitives.

---

### Swarm Intelligence: Homunculi That Talk to Each Other

Multiple Homunculi evolving the same app. Each learns something
different. They share through git.

```
Your Homunculus:     "I made login 15% faster"
                     → git push snapshot + LoRA

Their Homunculus:    "I built a dark mode"
                     → git push snapshot + LoRA

Both Homunculi:      "We both improved things. Merge?"
                     → git merge
                     → conflict: both changed header
                     → agent resolves, OR:
                     → generates 3 merge variants
                     → both users vote → winner merged
```

At scale:

```clojure
;; 100 Homunculi build 100 login screens
(def variants
  (pmap (fn [seed]
          (let [engine (DonjureEngine.fromSnapshot base)]
            (engine/eval (llm/generate "Build login" :seed seed))
            (engine/snapshot)))
        (range 100)))

;; Cross-score: each Homunculus rates the others
(def scores
  (for [v variants]
    {:snapshot v
     :score (mean (pmap #(agent/ask reviewer {:compare v %}) variants))}))

;; Top 10 merged via TIES
(def best (take 10 (sort-by :score > scores)))
(def merged (reduce model/merge best))
;; Result: a login screen better than any single Homunculus
;; could have built alone.
```

LoRAs are shareable too. A Homunculus that learns something pushes
its LoRA. All others pull it and become better. Knowledge propagates
through the swarm like genes through a population.

Requires: Git (sharing), PersistentModel (LoRA merge), Agents
(generation + scoring). All existing primitives.

---

### Behavioral Observation: The App Learns from Usage

The app observes HOW the user uses it. Not creepy — structural.
Which screens, how long, what patterns.

```clojure
;; Every interaction is an event in the stream
;; Transducer pipeline extracts patterns
(deflive usage-patterns
  (transduce
    (comp
      (partition-by :screen)
      (map (fn [events]
             {:screen   (:screen (first events))
              :duration (- (:time (last events)) (:time (first events)))
              :taps     (count (filter #(= :tap (:type %)) events))
              :scrolls  (count (filter #(= :scroll (:type %)) events))})))
    conj []
    @event-stream))

;; Homunculus observes:
;; "User spends 45s on user-list but only 2s on detail"
;; → "User-list needs more info so user doesn't drill into detail"
;; → generates variant with preview cards
;; → A/B tests next session

;; The provenance graph now flows BOTH directions:
;; Forward:  Code → UI → Pixels
;; Backward: User behavior → Usage patterns → Code changes
;; The feedback loop closes.
```

Requires: deflive (continuous eval on event stream), Provenance
(tracing the chain), Agents (generating improvements), A/B testing
(Phase 24). All existing primitives.

---

### Spatial Code: Walk Through Your Program in 3D

Knowledge Graph + scene3d = code as a navigable space.

```clojure
;; The Knowledge Graph rendered as a 3D space
(viz/knowledge-space
  {:nodes     (env/defs)
   :edges     (graph/all-edges)
   :layout    :force-directed-3d
   :color-by  :namespace          ;; each namespace a color cluster
   :size-by   :call-frequency     ;; popular functions are bigger
   :glow-if   :recently-modified  ;; recent changes glow
   :pulse-if  :has-error})        ;; errors pulse red

;; You SEE patterns invisible in text:
;; - render-home is a massive glowing node with 15 connections
;; - utils/format-date is tiny, called by one function
;; - there's a cluster of functions all reading @users — a hotspot
;; - two namespaces have no connections — dead code?

;; You grab a node and pull it apart
;; → Homunculus refactors: splits the function
;; → dependencies reroute visually
;; → you SEE the architecture improve

;; Bret Victor's "Seeing Spaces":
;; Code is not text. It's a space you inhabit.
;; Patterns that are invisible in text are OBVIOUS in space.
```

Requires: Knowledge Graph (nodes + edges), scene3d (3D rendering),
Agents (refactoring on user gesture). All existing primitives.

---

### Self-Hosting: Donjure Interprets Itself

Donjure is written in Dart. What if Donjure becomes mature enough
to host its own interpreter?

```
Step 1: Donjure interpreter written in Dart (current plan)
Step 2: Write the Donjure interpreter IN Donjure
Step 3: The new interpreter interprets itself
Step 4: Homunculus can now evolve its own interpreter

;; The interpreter is just Donjure code
(ns donjure.core.eval)

(defn eval [env form]
  (cond
    (symbol? form) (env/lookup env form)
    (keyword? form) form
    (vector? form) (into [] (map #(eval env %) form))
    (seq? form) (apply-form env form)
    :else form))

(defn apply-form [env [op & args]]
  (case op
    'def  (eval-def env args)
    'fn   (eval-fn env args)
    'if   (eval-if env args)
    'let  (eval-let env args)
    ;; ...
    (let [f (eval env op)
          evaluated-args (map #(eval env %) args)]
      (apply f evaluated-args))))

;; Now the Homunculus can modify its OWN eval.
;; "Add a new special form" → LLM edits donjure.core.eval
;; "Optimize pattern matching" → LLM rewrites apply-form
;; The language evolves itself.
```

This is true self-improvement — not just the app, but the
LANGUAGE ITSELF evolves.

Requires: Effect System (so self-modification is testable),
Snapshots (rollback if self-modification breaks the interpreter),
Specs (validate the interpreter still passes all tests).

---

### Genetic Crossover: Apps That Have Children

Two evolved apps "reproduce" through snapshot + LoRA merging.

```clojure
;; App A: a todo-list Homunculus (great at lists, data modeling)
;; App B: a calendar Homunculus (great at time, scheduling, UI)

;; Crossover:
(def child-snapshot
  (evolve/crossover
    {:parent-a (git/clone "alice/todo-app")
     :parent-b (git/clone "bob/calendar-app")
     :strategy :take-best-of-each
     :resolver (agent/ask merge-agent)}))
;; → Child C has A's data model + B's UI patterns
;; → A todo-calendar better than either parent

;; LoRA crossover:
(def child-model
  (model/merge
    (model/snapshot-of parent-a)
    (model/snapshot-of parent-b)
    :strategy :ties))
;; → Child's model has capabilities of both parents

;; Natural selection:
;; 100 children generated from top-10 parents
;; Scored against benchmark suite
;; Top performers become next generation's parents
;; Repeat.
;; This is evolution. Literally.
```

Requires: Git (clone/merge), PersistentModel (LoRA merge),
Scoring (fitness function), Marketplace (sharing parents).

---

---

### Seeds: Apps That Grow From Usage

Not generated. Grown.

```clojure
;; Plant a seed — minimal spec, not code
(seed :todo-app
  {:purpose "manage tasks"
   :data    {:task {:title string? :done boolean?}}
   :actions [:add :toggle :delete]})

;; Day 1:  CRUD works. Ugly but correct.
;; Day 3:  Observation → user sorts manually → auto-sort grows
;; Day 7:  Dark mode grows (user uses app in evenings)
;; Day 14: Categories grow (user writes "work:" before titles)
;; Day 30: The app looks like nothing a human designed.
;;         It GREW from usage. Adapted to its user
;;         like an organism to its environment.
```

The seed is a Spec. The environment is the user. Evolution is
the mechanism. Selection is usage frequency. Requires: observation
(opt-in), dreaming (background evolution), specs (the seed).

### Adaptive Scheduling: The Nervous System

The Knowledge Graph + deflive chains + usage frequency =
a system that learns which computations matter.

```clojure
;; deflive expressions that are read often → eager evaluation
;; deflive expressions that are rarely read → lazy evaluation
;; The system adapts automatically.

;; Hot path: active-users is read 60 times per second (UI)
;; → evaluated eagerly, result cached, flushed to git frequently

;; Cold path: export-csv is called once per month
;; → evaluated lazily, only on demand, low flush priority

;; Like a brain strengthening synapses it uses often.
;; Not caching. Adaptive scheduling based on the live graph.
```

### Evolving Specs: Schemas That Crystallize From Data

```clojure
;; Static spec (today):
(def-spec User {:name string? :age pos-int?})

;; Evolving spec (v2, requires consent :observation):
(def-spec User :evolving)

;; After 1000 observations:
(doc User)
;; → {:inferred {:name    string?
;;               :age     (and pos-int? #(< % 150))
;;               :email   #(re-matches #".+@.+" %)
;;               :created inst?
;;               :tags    (coll-of keyword?)}
;;    :confidence 0.94
;;    :outliers [{:age -5 :count 1}]     ;; probably a bug
;;    :suggestion "Add :email to required fields?"}

;; The spec is not written. It CRYSTALLIZES from data.
;; Outliers are probably bugs. The spec finds them for you.
```

### System Health: The App Has a Pulse

```clojure
(env/health)
;; → {:energy    0.7   ;; 70% of deflive chains under 1ms
;;    :stress    0.3   ;; 3/10 last LLM generations needed retry
;;    :growth    0.8   ;; 12 new definitions this week
;;    :decay     0.1   ;; 2 functions unused for 30 days
;;    :coherence 0.9   ;; knowledge graph has few isolated nodes
;;    :mood      :calm}

;; Not consciousness. System metrics as metaphor.
;; "The system is stressed" is more actionable than
;; "p95 eval latency exceeded threshold"
;; High stress → too many retries → retrain model
;; High decay → dead code → trigger cleanup dream tonight
```

### Story: Every Value Can Narrate Its Origin

```clojure
(story @cart-total)
;; → "cart-total is 149.99€. It consists of 3 items
;;    added between 14:30 and 14:45. The most expensive
;;    item (headphones, 89.99€) was found after searching
;;    'bluetooth headphones'. The user viewed 2 alternatives
;;    and chose this one for its ratings.
;;    
;;    cart-total is read by 3 UI elements: the cart badge,
;;    checkout page, and footer summary.
;;    When cart-total changes, all three re-render in ~61µs."

;; Provenance + Knowledge Graph + Observation + LLM narrative.
;; Every value tells its story. Not debug output. Narrative.
```

Requires consent: stories that include user behavior need
`:observation` enabled. Stories based purely on code structure
and provenance work without any consent.

### Probabilistic Futures

```clojure
;; The app doesn't just know its past (git log).
;; It can estimate its probable futures.

(env/likely-futures :k 3)
;; → [{:probability 0.7
;;     :description "User clicks Buy"
;;     :pre-actions [(prefetch-payment) (pre-render-confirmation)]}
;;    {:probability 0.2
;;     :description "User scrolls down"
;;     :pre-actions [(prefetch-more-items)]}
;;    {:probability 0.1
;;     :description "User closes app"
;;     :pre-actions [(save-cart-state)]}]

;; Not prediction. PREPARATION.
;; Based on observation data (opt-in) + knowledge graph patterns.
;; Pre-render the most likely next screen.
;; Pre-fetch the most likely next data.
;; The app feels instant because it started before you asked.
```

---

### Natural Language as Syntax (configurable, off by default)

```clojure
(donjure/configure {:reader {:nl-fallback true
                             :nl-cache true
                             :nl-confirm false}})

(zeig mir alle user über 30 sortiert nach name)
;; Reader can't parse → NL handler → LLM generates:
;; (into [] (comp (filter #(> (:age %) 30)) (sort-by :name)) @users)
;; Cached. Next time same phrase: instant. No LLM call.
;; After 6 months: the user has EXTENDED the language through use.
;; :nl-confirm true → shows generated code before eval (safety)
```

### Temporal Queries: Time as a Dimension

```clojure
(store/where {:user "Alice" :time [between "2025-01" "2025-03"] :field :age})
;; → [{:time "2025-01-15" :age 30} {:time "2025-03-01" :age 31}]

(store/when-changed :user/alice :email)
;; → ["2025-01-15T10:30" "2025-03-22T14:00"]

(store/snapshot-at "2025-03-08T15:00")
;; → complete state + indexes. Instant. No rebuild.
;; Because persistent indexes are versioned WITH the data.
```

### Gravitational Memory: Values Have Mass

```clojure
(env/mass :users)       ;; → 0.95 (heavy: read 60x/s, many dependents)
(env/mass :export-csv)  ;; → 0.02 (light: leaf node, called 1x/month)

;; Heavy: eager eval, hot cache, frequent flush
;; Light: lazy eval, cold storage, low priority
;; Memory self-organizes by usage. Not caching. Gravitation.
;; The heart of the system = heaviest node. It migrates with activity.
```

### Dreams as Parallel Worktrees

```clojure
;; NOT branches (sequential). WORKTREES (parallel).
;; 5 worktrees = 5 parallel realities, shared object store.
(defn dream-cycle [world]
  (let [hypotheses (agent/ask dreamer {:count 5 :world world})
        results (pmap #(dream-in-worktree world %) hypotheses)]
    (when-let [best (first (filter #(= :better (:status %)) results))]
      (git/merge (:worktree best)))))
;; Five speculative improvements in parallel. Best one merges.
```

### The Breathing Graph

```
INHALE: Leaves → Root (perceive, aggregate, understand)
EXHALE: Root → Leaves (decide, generate, render, act)

RESTING:   shallow breaths, but DREAMING (deep cycles, minutes)
ACTIVE:    60 breaths/s, events in, pixels out
STRESSED:  panting, buffer input, prioritize output
DEEP:      evolution cycle, one breath = 5-30 minutes
```

```clojure
(env/breath)
;; → {:rhythm :active :frequency 60 :inhale-ms 5 :exhale-ms 11
;;    :depth 0.6 :heart :users :heart-mass 0.95}
```

### Code Hardening Through Use

```
Stage 0: Fluid      (just generated, interpreted)
Stage 1: Setting    (used often, bytecoded)
Stage 2: Hard       (used heavily, optimized)
Stage 3: Crystal    (stable months, native compiled)
Reverse:  modified → fluid, errors → softer, unused → dissolving
```

### Living Specs

```clojure
(def-spec User :evolving)
;; After 1000 observations → spec crystallizes from data
;; Outliers found automatically. Probably bugs.
```

---

### The Meta-Pattern

Every idea above is a COMBINATION of existing primitives:

```
Dreaming:        Snapshots + Agents + Scoring + Worktrees
Swarm:           Git + LoRA-Sharing + TIES-Merge
Observation:     deflive + Provenance + Agents + A/B
Spatial Code:    Knowledge Graph + scene3d + Agents
Self-Hosting:    Effect System + Snapshots + Specs
Reproduction:    Git + PersistentModel + Scoring + Marketplace
NL Syntax:       Reader + LLM + Cache + Effects (safety)
Temporal Query:  Git Commits + Persistent Indexes (already versioned)
Gravitation:     Knowledge Graph + reference counters + exponential decay
Breathing:       Eval loop + Knowledge Graph + env/health metrics
Code Hardening:  donjure/bc auto-promotion + usage stats
Living Specs:    Observation + spec/gen + confidence scoring
```

No new core machinery. Just new combinations of what we already
designed. The primitives are complete. The emergent behaviors
are infinite.

---

## Privacy & Consent: Everything Is Opt-In

Every emergent capability that observes, learns, or acts autonomously
MUST be explicitly enabled and individually controllable.

### The Consent Primitive

```clojure
;; Global consent configuration — stored in user-controlled config, NOT in app state
(donjure/configure
  {:consent
   {:dreaming        false    ;; background evolution while idle
    :observation     false    ;; track user behavior patterns
    :swarm           false    ;; share snapshots/LoRAs with other Homunculi
    :reproduction    false    ;; allow crossover with other apps
    :auto-evolve     false    ;; LLM modifies code without explicit request
    :marketplace     false    ;; publish/discover shared snapshots
    :telemetry       false}   ;; send any data off-device

   :data-boundaries
   {:observe-screens true     ;; which screens visited (not content)
    :observe-taps    false    ;; where user taps
    :observe-text    false    ;; what user types (NEVER default on)
    :observe-timing  true     ;; how long on each screen
    :store-locally   true     ;; all observation data stays on device
    :store-remote    false}}) ;; nothing leaves without explicit consent

;; Check consent before ANY autonomous action
(defn dream-cycle []
  (when (consent? :dreaming)
    (optimize-slow-functions)
    (cleanup-dead-code)))

(defn observe-interaction [event]
  (when (consent? :observation)
    (when (consent? :observe-taps)
      (record-tap event))
    (when (consent? :observe-timing)
      (record-screen-time event))))
```

### Rules

```
1. ALL emergent capabilities default to OFF
2. User enables them ONE BY ONE with clear explanation
3. Observation data NEVER leaves the device unless :store-remote is true
4. User can DELETE all observation data at any time: (consent/purge!)
5. User can SEE all collected data at any time: (consent/show-data)
6. Disabling a capability STOPS it immediately and purges its data
7. No capability depends on another being enabled
   (you can have dreaming without observation)
8. Consent config lives OUTSIDE the Donjure state repo
   (in OS-level user preferences, not in git)
9. git push NEVER includes observation data
   (observation data is device-local, period)
10. The LLM NEVER sees raw user input text unless :observe-text is true
```

### Transparency UI

```clojure
;; Built-in transparency screen
(consent/dashboard)
;; → shows:
;;   Dreaming: OFF
;;   Observation: ON (screens + timing only, NO taps, NO text)
;;     Data collected: 847 screen visits, 12.3 hours total
;;     Storage: 2.1 MB (local only)
;;     [View Data] [Purge Data] [Disable]
;;   Swarm: OFF
;;   Auto-evolve: OFF
;;   ...

;; What the app learned (if observation is on)
(consent/insights)
;; → "You spend most time on the user list (avg 45s)"
;; → "You never visit Settings"
;; → "You use the app mostly between 8-10am"
;; → all derived from LOCAL data, NOTHING sent anywhere

;; Export your data (GDPR-style)
(consent/export :format :edn :path "my-data.edn")

;; Nuclear option
(consent/purge-everything!)
;; → deletes ALL observation data, ALL learned patterns
;; → resets ALL consent to OFF
;; → the app forgets everything about you
```

### For Developers Building on Homunculus

```clojure
;; If you build an app on Homunculus and want observation:
;; You MUST declare what you observe in your app manifest

(ns my.app
  (:require [donjure.consent :as consent]))

;; This is visible to the user BEFORE they enable anything
(consent/declare
  {:observation
   {:purpose "Improve UI layout based on your usage patterns"
    :collects [:screen-visits :screen-duration]
    :does-not-collect [:text-input :tap-positions :personal-data]
    :storage :device-only
    :retention "30 days, then auto-deleted"
    :opt-out "Settings → Privacy → Observation → Off"}})
```

Every emergent capability in this document — dreaming, swarm,
observation, reproduction — is powerful AND dangerous. The consent
system ensures the user is ALWAYS in control. The default is silence.
The app does NOTHING autonomous until the user says yes.
