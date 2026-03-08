# Donjure: An LLM-Native Language for Dart

## What Is Donjure

Donjure is a Clojure-inspired language that runs on Dart. It is designed
from the ground up for a world where LLMs generate, modify, and evolve
code at runtime.

It is NOT a Clojure port. It takes Clojure's best ideas — persistent data
structures, immutability, homoiconicity, data-first design — and adds
capabilities no Clojure dialect has: snapshots, rollback, introspection,
execution budgets, and parallel evolution.

Donjure is the language. Homunculus is the platform built on it.

## The Foundational Insight

Clojure's persistent data structures and LLM weight management solve
the same problem with the same solution. A PersistentVector updates by
copying only the path from root to the changed leaf — everything else
is shared. A LoRA adapter creates only a small delta on the base model —
everything else is shared. These are the same pattern at different scales.

This insight extends beyond code. In Homunculus, BOTH the code environment
AND the model evolve together as persistent, snapshotable, branchable,
rollbackable values. The same principles that make `(conj v 5)` safe
make `train(base, new-data)` safe.

Deeper: Donjure has four architectural separations that together enable
substrate-independent computation:

```
Transducer:          TRANSFORMATION ≠ TRANSPORT
Effect System:       INTENT ≠ EXECUTION
Content-Addressable: VALUE ≠ LOCATION
Persistent Data:     IDENTITY ≠ STATE
```

Code doesn't know where it runs, how effects execute, where data lives,
or when data was written. It only knows WHAT to transform and WHAT to
request. Everything else is infrastructure. The same code runs locally,
distributed, or over quantum-verified channels. See **Donjure-Fabric.md**.

See **Donjure-LLM.md** for the complete architecture of how persistent
data principles apply to LLM weight management, LoRA composition,
burning prevention, and the hardware vision.

## Package Structure

```
donjure/core       ← the language. Runs everywhere Dart runs.
donjure/git        ← Git object store as persistence layer. libgit2 FFI.
donjure/store      ← Persistent indexes + HNSW. No SQLite. Versioned in git.
donjure/flonj      ← Flutter bindings. Reactive UI, defshader. (uses Flutter widgets)
donjure/render     ← Custom rendering directly on Impeller. (bypasses Flutter widgets)
donjure/scene2d    ← 2D scene graph. Sprites, physics, particles, tilemaps.
donjure/scene3d    ← 3D scene graph. Meshes, cameras, lighting, instancing.

See **Donjure-Graphics.md** for the complete graphics stack architecture,
from raw GPU shaders up to 3D scene graphs. Every layer operates on
persistent data. Every visual state is time-travelable through Git.
donjure/shelf      ← Shelf/HTTP server bindings.
donjure/model      ← LLM model management. LoRA as persistent data.
donjure/compute    ← GPU compute. defcompute → Metal/Vulkan/WebGPU.
donjure/gpu        ← Direct Metal/Vulkan access. Bypasses Impeller entirely.
donjure/ml         ← ML inference + full ML library (Apple Silicon).
donjure/spec       ← Schemas, contracts, generative testing.
donjure/data       ← Embedded Datalog database (backed by donjure/store).
donjure/agent      ← Multi-agent LLM orchestration.
donjure/fabric     ← Distributed computation. Route transducers + effects across nodes.
donjure/bc         ← Bytecode compiler + VM. Stage 0→3 auto-promotion.
donjure/test       ← Test framework (clojure.test-style).
donjure/repl       ← Interactive REPL with introspection.
```

`donjure/core` has ZERO Flutter dependency. It's pure Dart.
You can use it for CLI tools, backend services, or anything else.
Core includes seven primitives no other language has together:
- **Effect System** — separate what code wants from how it executes (Phase 2)
- **Structured Docs** — docs as data, auto-derived, cannot lie (Phase 2)
- **Gradual Specs** — validate at boundaries, errors say WHAT not THAT (Phase 2)
- **Content-Addressable Storage** — every value has a hash, dedup is automatic (Phase 3)
- **Knowledge Graph** — every def, atom, function, and relationship forms an implicit graph. Memory is not a feature, it IS the environment. (Phase 3b)
- **Provenance Tracking** — every value knows where it came from (Phase 7)

`donjure/git` is the persistence layer. Donjure values ARE Git objects.
PersistentHashMap IS a Git tree. Snapshot IS a Git commit. Three-tier
storage: in-memory → mmap'd packfiles → full git repo. Zero-loss
persistence, automatic background flush. See **Donjure-Git.md**.

`donjure/store` is the query layer. Indexes ARE persistent data structures
(PersistentSortedMap for ranges, PersistentHashMap for inverted index) —
versioned in Git alongside the data. Time-travel restores data AND indexes
instantly. HNSW for vector similarity (in-memory, rebuilt on start).
No SQLite. No external dependencies beyond libgit2.

No separate key-value store needed. PersistentHashMap IS the KV store.
donjure/git persists it. donjure/store indexes it. Together they are
a complete database that happens to also be a programming language.

## Feature Activation: Namespaces Are Toggles

No feature flags. No if/else in the hot path. Capabilities are
namespaces you load or don't. Not loaded = doesn't exist = zero overhead.

```clojure
;; Basis — always present
(ns my.app
  (:require [donjure.core :as d]))

;; Opt-in: continuous evaluation
(ns my.app
  (:require [donjure.core :as d]
            [donjure.live :as live]))
(live/deflive total (+ @a @b))

;; Opt-in: temporal queries
(ns my.app
  (:require [donjure.store.temporal :as temporal]))
(temporal/where {:user "Alice" :time [between "2025-01" "2025-03"]})

;; Opt-in: dreams
(ns my.app
  (:require [donjure.dream :as dream]))
(dream/start {:count 5 :schedule :nightly})
```

Backend swapping is a namespace alias change:

```clojure
;; Phase 9:  (:require [donjure.flonj  :as ui])  → Flutter widgets
;; Phase 29: (:require [donjure.render :as ui])   → Impeller direct
;; Phase 33: (:require [donjure.gpu    :as ui])   → Metal/Vulkan direct
;; Same code. One line changed. Different backend.
```

Organic concepts (NL syntax, gravitation, breathing, dreams) are
controlled via donjure/configure — a single config map:

```clojure
(donjure/configure
  {:reader     {:nl-fallback false :nl-cache true :nl-confirm true}
   :scheduling {:gravitation false}
   :metrics    {:breathing false}
   :evolution  {:dreams false :code-hardening false}
   :specs      {:living false}
   :consent    {:observation false :swarm false}})
```

## Testing Strategy: Git Branches + Worktrees

No feature-flag-based A/B testing. Git IS the testing infrastructure.

```
Testing a new phase:
  git branch feature/deflive
  → implement, test isoliert, merge wenn grün

Testing a concept (e.g. gravitation):
  git worktree add worktrees/gravity feature/gravity
  → second isolate runs with gravity enabled
  → both versions parallel: main (without) + worktree (with)
  → score both, compare
  → better? merge. worse? delete worktree.

Testing a backend swap:
  git worktree add worktrees/impeller-direct feature/render-v29
  → app runs with Flutter widgets on main
  → app runs with Impeller direct in worktree
  → same input, compare output + performance
  → pixel-diff to verify visual correctness
```

This IS A/B testing. But with git, not feature flags. Worktrees
share the object store — overhead is minimal. And the test results
are git commits with provenance: which version, which test, which score.

`donjure/flonj` adds the reactive UI layer and `defshader` (s-expr → GLSL
fragment shaders). This is where Flutter widgets, state watches, and
the LLM-driven UI pipeline live.

`donjure/model` treats LLM weights as persistent data structures.
LoRAs are `conj`, consolidation is `persistent!`, merging is
`merge-with`. See the Model Evolution section and Donjure-LLM.md.

`donjure/compute` compiles pure numerical functions to GPU compute
shaders via dart:ffi → Metal/Vulkan. Experimental.

`donjure/ml` wraps ONNX Runtime for on-device inference and provides
Donjure-native similarity search. Training happens on the server.

---

## The LLM-Native Difference

### What existing languages give you

```
Code → Eval → Result → Done
```

### What Donjure gives you

```
Code → Eval → Living Environment
                ├── query:      "what is defined? what is the state?"
                ├── snapshot:   freeze entire environment to a value
                ├── restore:    rollback to any snapshot
                ├── patch:      redefine anything, watches auto-fire
                ├── budget:     max ops, max time, max memory
                ├── persist:    snapshot → git / SQLite / NATS
                └── evolve:     branch → mutate → score → select
```

The environment is not a side effect. It IS the product.

### Snapshots

A snapshot captures the complete state of a Donjure environment:
- All namespace definitions (functions, macros, vars)
- All atom values
- All watches and their connections
- All loaded packages/namespaces

```dart
// Before LLM changes anything
final snap = engine.snapshot();   // → Snapshot (serializable)

// LLM generates code
try {
  engine.eval(llmCode);
} catch (e) {
  engine.restore(snap);           // instant rollback
  llm.send('Error: $e. Try again.');
}
```

Snapshots are **values** (immutable, serializable, comparable):

```dart
// Persist to git
final edn = snap.toEdn();          // → String (EDN format)
git.commit(edn, message: 'v47: added user profile screen');

// Restore from git
final oldSnap = Snapshot.fromEdn(git.show('v42'));
engine.restore(oldSnap);           // app is now at v42

// Compare
final diff = Snapshot.diff(snapA, snapB);
// → {:added [render-profile], :changed [render-home], :removed []}
```

### Parallel Evolution

Because snapshots are values, you can branch, evolve, and merge:

```dart
final base = engine.snapshot();

// Strategy 1: Sequential tries, best wins
final results = <Snapshot>[];
for (var i = 0; i < 5; i++) {
  engine.restore(base);
  engine.eval(await llm.generate('Build a login screen'));
  results.add(engine.snapshot());
}
final best = await scoreAndRank(results);  // LLM or user scores
engine.restore(best);

// Strategy 2: Parallel evolution (isolates)
final futures = List.generate(5, (i) async {
  final fork = DonjureEngine.fromSnapshot(base);
  fork.eval(await llm.generate('Build a login screen', seed: i));
  return fork.snapshot();
});
final variants = await Future.wait(futures);

// Strategy 3: User picks
showVariantPicker(variants);  // user sees 5 live versions
// user taps their favorite → engine.restore(chosen)

// Strategy 4: Time travel
final history = git.log();  // all snapshots ever committed
showTimeline(history);       // scrub through evolution
// "go back to when the login worked" → restore that snapshot
```

### Introspection

The LLM can query the living environment:

```clojure
(env/defs)              ;; → all defined symbols + arities
(env/defs :ns my.app)   ;; → defs in specific namespace
(env/state)             ;; → all atoms and current values
(env/watches)           ;; → all watches and their targets
(env/history 5)         ;; → last 5 evaluations + results
(env/source render-home);; → source code of a function
(env/deps render-home)  ;; → functions render-home calls
(env/errors)            ;; → recent errors with context
```

This means the LLM doesn't guess. It KNOWS what exists, what the
current state is, and what recently went wrong.

### Execution Budgets

LLM-generated code can loop forever. Donjure prevents that:

```dart
engine.eval(llmCode, budget: Budget(
  maxOps: 100000,       // max interpreter steps
  maxTime: Duration(seconds: 5),
  maxDepth: 100,        // max recursion depth
  maxAlloc: 10000,      // max new persistent collections
));
// throws BudgetExceededException if any limit hit
```

### Self-Healing Eval

```dart
final result = engine.tryEval(
  llmCode,
  snapshot: currentSnap,     // auto-restore on failure
  retries: 3,                // ask LLM to fix up to 3 times
  onError: (error, attempt) async {
    return await llm.generate(
      'Fix this error: $error\n'
      'Environment: ${engine.introspect()}\n'
      'Original code: $llmCode'
    );
  },
);
```

---

## Why Persistent Data Matters Today

These are not theoretical benefits. They are measurable, today,
on a phone running Flutter.

### Zero Intermediate Allocations (Transducers)

```clojure
;; Without transducers — 3 intermediate lists, 3 passes
(->> users
     (filter :active)      ;; allocates list (1000 → 400)
     (map :name)           ;; allocates list (400)
     (take 10))            ;; allocates list (10)
;; 3 allocations, 1410 elements, 1400 immediately garbage

;; With transducers — 0 intermediate lists, 1 pass
(into []
  (comp (filter :active) (map :name) (take 10))
  users)
;; 1 allocation, ~25 elements examined, stops early
;; Not 3x faster. 40x LESS WORK because take stops the pipeline.
```

In a Flutter frame budget of 16ms, this is smooth vs. jank.

### Free Undo History

```
Dart:     10 undo steps = 10 deep copies = O(10n) memory
Donjure:  10 undo steps = 10 pointers to shared structure
          Each version shares 99.9% with all others
          Rollback = swap pointer. O(1).
```

### Efficient Parallel Branching

```
Dart:     5 variants = 5 complete copies = ~10MB
Donjure:  5 variants sharing 99% = ~2.1MB
          Because persistent data shares structure.
```

This makes parallel evolution practical on a phone with 4GB RAM.

### Free Thread Safety

Persistent data is immutable. Dart isolates can share snapshots
with zero synchronization. No mutex, no lock, no race condition.

### LLM Response Streaming via Transducers

```clojure
;; Process LLM output AS IT STREAMS, not after
(transduce
  (comp
    (map parse-sexp)           ;; parse as soon as complete
    (filter valid-expression?) ;; only pass valid ones
    (map eval-safe)            ;; evaluate immediately
    (take-while no-error?))    ;; stop at first error
  render-reducer
  initial-ui
  llm-token-stream)
```

UI builds up while the LLM is still generating. On error, pipeline
stops instantly — no wasted generation.

### Fast Map Lookups via Interned Keywords

Keywords are interned — exactly ONE `:name` object in the system.
Map lookup is pointer comparison, not string hashing. ~3-5x faster
for the thousands of map lookups per frame.

---

## Model Evolution Architecture

Homunculus doesn't just evolve code. It evolves the model itself,
using the same persistent data principles.

### LoRA as Persistent Data

```
Clojure:    (def v2 (conj v1 5))       ;; v1 unchanged, shares 99.99%
Homunculus:  model-v2 = train(v1, data) ;; v1 unchanged, shares 99.97%
             The delta is a LoRA: two small matrices A × B
```

### The PersistentModel

```dart
class PersistentModel {
  final String baseModelRef;            // hash/pointer to base weights
  final List<LoRAAdapter> adapterStack; // ordered LoRA deltas
  final ModelMetadata metadata;

  // "conj" — add a new capability
  PersistentModel train(Dataset data, {int rank = 16}) {
    final newLora = LoRATrainer.train(base: this, data: data, rank: rank);
    return PersistentModel(
      baseModelRef: baseModelRef,               // SHARED
      adapterStack: [...adapterStack, newLora],  // append
    );
  }

  // "persistent!" — bake LoRAs into base
  PersistentModel consolidate() {
    final merged = LoRAMerger.merge(baseModelRef, adapterStack);
    return PersistentModel(baseRef: merged.hash, adapterStack: []);
  }

  // "snapshot" — tiny: just refs + small matrices
  ModelSnapshot snapshot();

  // "merge-with" — TIES/DARE merging of two branches
  static PersistentModel merge(PersistentModel a, PersistentModel b);
}
```

### Burning Prevention

Burning = LoRA deltas overwhelm the base model, destroying general
capability. Three types: catastrophic forgetting, interference between
stacked LoRAs, rank saturation from deep stacks.

Persistent data principles prevent all three:

| Principle | Prevention |
|-----------|-----------|
| Immutability | Base never changes — always recoverable |
| Snapshot/Restore | Burned? Instant rollback |
| Budget | `maxRank`, `maxDeltaNorm` cap delta magnitude |
| Branching | Try multiple ranks in parallel, pick safest |
| Consolidation | Bake stack periodically → keep shallow |
| merge-with | TIES/DARE resolves interference |
| Validators | Burn-tests before every commit |

A burned model is a failed `conj` that never gets committed.

### Recursive Self-Improvement

```
1. Homunculus generates Donjure code (using current model)
2. Code executes, user interacts
3. Interactions become training data
4. Training data → new LoRA → better model
5. Better model → better code → step 1
Both loops versioned. Both rollbackable. Both branchable.
```

### Co-Evolution Snapshot

A Homunculus snapshot captures BOTH code AND model:

```
Donjure Env (~50KB EDN)  +  Model State (~200MB base-ref + LoRAs)
= One git commit. Roll back BOTH. Branch BOTH. Merge BOTH.
```

See **Donjure-LLM.md** for complete model evolution architecture,
burning analysis, operation mapping, and hardware vision.

---

## Language Spec

### Phase 1: Reader & Core Types (Week 1)

Copy nukata into `lib/donjure/`, verify it works, then refactor from there.

#### Step 0: Fork Nukata

```bash
# Copy the working engine
cp lib/engine/nukata/lisp.dart lib/donjure/evaluator.dart

# Create DonjureEngine wrapping the copied code
# Verify: DonjureEngine().eval('(+ 1 2)') → 3
# Verify: DonjureEngine().eval('(defn f (x) (* x x))') works
# At this point Donjure IS nukata under a new name.
# All nukata functionality works. We refactor from here.
```

The nukata source at `lib/engine/nukata/` is NEVER touched.
It keeps running with its 100% test coverage.
All changes happen in `lib/donjure/`.

#### Step 1: Extract Reader

Pull the reader logic out of `evaluator.dart` into `reader.dart`.
This is pure refactoring — behavior doesn't change.
Run tests after: everything that worked before still works.

#### Step 2: Extend Reader

Add these to the extracted reader. Each one gets tests FIRST.

| Syntax | Produces | Notes |
|--------|----------|-------|
| `[1 2 3]` | PersistentVector | not Dart List |
| `{:a 1}` | PersistentHashMap | not Dart Map |
| `#{1 2}` | PersistentHashSet | not Dart Set |
| `:foo` | Keyword | self-evaluating |
| `:ns/name` | Keyword (namespaced) | |
| `@expr` | `(deref expr)` | reader macro |
| `#(+ % 1)` | `(fn [%1] (+ %1 1))` | anon fn shorthand |
| `#_form` | skip next form | form comment |
| `#"pattern"` | RegExp | regex literal |
| `; text` | skip to newline | line comment |

#### Step 3: Add Types

```dart
class Keyword {
  final String? namespace;
  final String name;
  // Self-evaluating
  // Callable: (:key map) → (get map :key)
  // Callable: (:key map default) → (get map :key default)
}

class MultiFn {
  // Dispatches by argument count
  // Supports variadic with &
  // Throws ArityException on mismatch
}

class Atom {
  // Wraps a value (should be persistent)
  // deref, swap!, reset!, compare-and-set!
  // Watch system: (add-watch atom :key fn)
}
```

#### Tests (test/donjure/phase1/)

```dart
// reader_test.dart — vectors, maps, sets, keywords, deref, anon fn, comments
// types_test.dart — Keyword equality/hashCode/callable, MultiFn dispatch, Atom basics
// See SPEC-TESTS.md for complete test listings
```

#### Gate

- All phase1 tests green
- All existing nukata tests still green (we never touched nukata)
- DonjureEngine passes basic nukata functionality PLUS new syntax
- Reader handles `[]`, `{}`, `#{}`, `:keyword`, `@`, `#()`, `#_`
- Keyword is self-evaluating and callable as map lookup
- Multi-arity `fn` dispatches correctly, throws ArityException on mismatch

---

### Phase 2: Special Forms & Core Functions (Week 2)

The forms and functions that make it feel like Clojure.

#### Special Forms

| Form | Notes |
|------|-------|
| `def` | binds in current namespace |
| `fn` | multi-arity: `(fn ([x] x) ([x y] (+ x y)))` |
| `defn` | macro over def + fn |
| `let` | vector binding: `(let [x 1 y 2] ...)` |
| `do` | evaluates forms, returns last |
| `if` | only `nil` and `false` are falsy |
| `when` / `when-not` | |
| `cond` | `:else` as default |
| `if-let` / `when-let` | |
| `loop` / `recur` | explicit tail recursion |
| `->` / `->>` | threading macros |
| `and` / `or` | short-circuit, return last value |
| `quote` / `'` | |
| `do` | |

#### Core Functions (~80 functions)

**Arithmetic:** `+`, `-`, `*`, `/`, `mod`, `rem`, `inc`, `dec`, `max`, `min`, `abs`

**Comparison:** `=`, `not=`, `<`, `<=`, `>`, `>=`

**Logic:** `not`, `true?`, `false?`

**Collections:** `count`, `empty?`, `conj`, `first`, `rest`, `next`,
`last`, `butlast`, `nth`, `get`, `assoc`, `dissoc`, `merge`,
`merge-with`, `keys`, `vals`, `contains?`, `vec`, `set`, `disj`,
`peek`, `pop`, `subvec`, `select-keys`, `find`, `update`

**Sequences:** `map`, `filter`, `remove`, `reduce`, `take`, `drop`,
`take-while`, `drop-while`, `concat`, `mapcat`, `distinct`, `sort`,
`sort-by`, `group-by`, `frequencies`, `partition`, `partition-all`,
`partition-by`, `interleave`, `interpose`, `zipmap`, `flatten`,
`reverse`, `range`, `repeat`, `repeatedly`, `into`, `some`, `every?`,
`not-any?`, `not-every?`, `map-indexed`, `keep`, `keep-indexed`

**Nested:** `get-in`, `assoc-in`, `update-in`

**Strings:** `str`, `subs`, `name`, `keyword`, `symbol`, `pr-str`

**Predicates:** `nil?`, `some?`, `number?`, `integer?`, `float?`,
`string?`, `keyword?`, `symbol?`, `vector?`, `map?`, `set?`, `fn?`,
`coll?`, `sequential?`, `associative?`, `pos?`, `neg?`, `zero?`,
`even?`, `odd?`

**Functional:** `apply`, `partial`, `comp`, `complement`, `juxt`,
`identity`, `constantly`, `fnil`, `memoize`

**Atoms:** `atom`, `deref`, `swap!`, `reset!`, `compare-and-set!`,
`add-watch`, `remove-watch`

#### Effect System (Core Primitive)

Effects separate WHAT code wants to do from HOW it does it.
This is revolutionary for LLM-generated code: you can test it
without executing real side effects.

```clojure
;; An effect is DATA describing a desired side effect
(effect :http/get {:url "https://api.example.com/users/1"})
;; → {:type :http/get :data {:url "..."}}
;; Does NOTHING. Just a description.

;; do-effects collects multiple effects
(defn create-order [user items]
  (do-effects
    (let [order-id (effect :db/insert {:table :orders :data {...}})
          _        (effect :email/send {:to (:email user) :subject "Confirmed"})
          _        (effect :analytics/track {:event :order-created})]
      order-id)))

;; HANDLERS decide what actually happens:

;; Production — real IO
(run-with-effects (create-order user items)
  {:db/insert      (fn [data] (real-db-insert data))
   :email/send     (fn [data] (real-send-email data))
   :analytics/track (fn [data] (real-track data))})

;; Testing — no IO, just record
(test-effects (create-order test-user test-items)
  :assert (fn [effects]
            (= 1 (count (filter #(= :db/insert (:type %)) effects)))))

;; Replay — reproduce from recorded effects
(run-with-effects (create-order user items)
  {:http/get (fn [data] (replay-log/lookup (:url data) timestamp))})
```

Why this matters for Homunculus: The LLM generates code that calls
APIs, writes to databases, sends emails. With the effect system, we
can **test that code safely** before executing it. No sandbox can do
this — the code doesn't even ATTEMPT the side effect. It describes
the intent as data. The handler decides if it's safe to execute.

Same code, three modes: production (real), test (mock), replay (time-travel).
This makes every LLM-generated function automatically testable.

#### Structured Docs (Core Primitive)

Not Clojure's dumb docstrings. Donjure docs are **data** — queryable,
indexable, and most importantly: **auto-derived from the code itself.**

Three levels:

```clojure
;; Level 1: Manual (optional, like Clojure but structured)
(defn greet
  {:doc     "Returns a personalized greeting"
   :args    {:name "The person's name"}
   :returns "A greeting string"
   :examples [["Alice" "Hello, Alice"]
              ["Bob"   "Hello, Bob"]]
   :tags    [:ui :string :pure]}
  [name]
  (str "Hello, " name))

;; Level 2: Auto-derived (FREE, always correct, cannot lie)
;; Donjure extracts from Knowledge Graph + Effect System:
(doc process-users)
;; → {:args       [users]
;;    :calls      [into filter map update upper-case take]
;;    :reads      []              ;; no atoms deref'd
;;    :effects    []              ;; no side effects
;;    :pure       true            ;; auto-detected
;;    :live-deps  []              ;; deflive dependencies
;;    :impacts    [...]           ;; what re-evaluates if this changes
;;    :provenance {:defined-by :llm :eval-id 47}}

;; Level 3: LLM-generated / spec-generated
;; Auto-generate examples from specs:
(def-spec User {:name string? :age pos-int? :active boolean?})
(defn process-users
  {:spec-in  (coll-of User)
   :spec-out (coll-of User)}
  [users]
  ...)
;; Donjure auto-generates examples by running spec/gen + eval
;; → {:examples [([[{:name "xK" :age 3 :active true}]]
;;                → [{:name "XK" :age 3 :active true}])]}
```

Why this matters for the LLM:

```clojure
;; LLM asks: "What do I need to know to modify render-home?"
(doc render-home)
;; → {:calls      [ui/column ui/text ui/list]
;;    :reads      [:users :filter-text :theme]
;;    :pure       true
;;    :impacts    [:user-count :summary]
;;    :defined-by :llm
;;    :last-modified "eval #234"}
;; LLM sees EVERYTHING it needs WITHOUT reading the source.
;; Faster, cheaper, fewer tokens, more accurate.

;; Search docs by content
(find-doc "greeting")  ;; → all fns with "greeting" in docs
(find-doc {:tags :pure :reads :users})  ;; → all pure fns that read users
```

Level 2 docs cannot become stale — they are derived from live code.
If the function changes, the docs change with it. No maintenance.

#### Gradual Specs (Not Static Typing)

Donjure is dynamically typed. No static type system. But specs
validate at boundaries — what goes in, what comes out:

```clojure
;; NOT static typing — rigid, one shape forever
;; User user = new User("Alice", 30);

;; Gradual specs — validate at boundaries, flexible inside
(defn process-user
  {:spec-in  User
   :spec-out ProcessedUser}
  [user]
  ;; Inside: user is just a map. Full flexibility.
  (assoc user :processed true))

;; When instrumented, Donjure validates on entry and exit.
;; Error messages tell WHAT is wrong, not just THAT something is wrong:
;; → {:name failed string? (got nil)
;;    :age  failed pos-int? (got -5)}
;; The LLM reads this and knows exactly what to fix.
```

Static types say THAT something is wrong.
Specs say WHAT is wrong.
For an LLM fixing its own code, WHAT is 10x more useful.

Strict typing can be added LATER as an optional layer (compile-time
spec checking) without changing the language. The dynamic core stays.

#### Gate: All phase1-2 tests green.

---

### Phase 3: Persistent Data Structures (Week 3-4)

Ported from Clojure's Java source. The foundation of immutability.

#### PersistentVector

32-way branching trie with tail optimization.
- O(log32 N) ≈ O(1) for nth, conj, assoc
- O(1) count
- Structural sharing between versions

#### PersistentHashMap

HAMT (Hash Array Mapped Trie).
- PersistentArrayMap for ≤ 8 entries (array-based, fast)
- BitmapIndexedNode for sparse branching
- ArrayNode for dense branching (≥16 children)
- HashCollisionNode for hash collisions
- Auto-promotes ArrayMap → HashMap at threshold

#### PersistentHashSet

Built on PersistentHashMap (values as keys).

#### PersistentSortedMap (for donjure/store indexes)

Red-Black tree as persistent data structure. Port from Clojure's
PersistentTreeMap. O(log n) insert, lookup, range queries.
Structural sharing between versions. This becomes the foundation
for donjure/store range indexes — no SQLite needed.

#### Transients

Mutable escape hatch for bulk construction.
- `(transient [])` → TransientVector
- `(conj! tv 1)` → mutates in place
- `(persistent! tv)` → back to persistent, revokes mutation
- ~4x faster for bulk construction

#### Dart Porting Notes

| Java | Dart |
|------|------|
| `Object[]` | `List<Object?>` |
| `System.arraycopy(s,sp,d,dp,l)` | `d.setRange(dp, dp+l, s, sp)` |
| `Integer.bitCount(x)` | Custom (no native popcount) |
| `x >>> n` | `(x >> n) & ((1 << (32-n)) - 1)` |
| `synchronized` | Not needed (single-threaded isolate) |
| `int` (32-bit) | `int` (64-bit) — mask `& 0xFFFFFFFF` |
| `IObj` / metadata | Skip |
| `Sorted*` types | Skip |

#### Gate: All phase1-3 tests green. Benchmark: within 3x of Dart native.

#### Content-Addressable Storage (Core Primitive)

Every persistent value can compute its content hash. Two structurally
equal values always have the same hash. This is Git for data.

```clojure
(content-hash [1 2 3])          ;; → "sha256:abc123..."
(content-hash [1 2 3])          ;; → "sha256:abc123..." (same!)
(content-hash [1 2 4])          ;; → "sha256:xyz789..." (different)

(content-hash {:a 1 :b 2})     ;; → "sha256:def456..."
(content-hash {:b 2 :a 1})     ;; → "sha256:def456..." (same! order-independent)
```

Why this is revolutionary:

```
Without content-addressable:
  100 snapshots × 2MB = 200MB storage
  Diff = deep comparison of all values = O(n)
  Dedup = manual

With content-addressable:
  100 snapshots, 95% overlap = ~12MB storage (auto-dedup)
  Diff = compare hashes = O(1) per symbol
  Dedup = automatic, guaranteed by hash

  Snapshots ARE Git objects.
  Not "serialize to EDN then commit."
  The Donjure value store IS content-addressable.
```

Implementation: hashes are computed lazily and cached. Structural
sharing means most sub-trees keep their cached hash. Only the
path from root to changed leaf recomputes.

```dart
abstract class ContentAddressable {
  late final String _hash;  // lazy, cached

  String get contentHash {
    _hash ??= _computeHash();
    return _hash;
  }

  // PersistentVector: hash(child-hashes + tail-hash)
  // PersistentHashMap: hash(sorted key-value pair hashes)
  // Atom: hash of current value
  // Snapshot: hash of {namespace-hashes + atom-hashes}
  String _computeHash();
}
```

---

### Phase 3b: donjure/git + donjure/store — Persistence & Query Layer (Week 4-5)

Git's object store IS a content-addressable store with structural
sharing. Donjure values ARE Git objects. See **Donjure-Git.md**
for the complete architecture.

Three layers:
- **donjure/git** — Git object store via libgit2 FFI. Three-tier storage.
- **donjure/store** — Query & index layer. B-tree, FTS5, HNSW vector search.
- **Knowledge Graph** — implicit, emergent from the environment itself.

#### Knowledge Graph (Core Primitive)

Every `def`, every `atom`, every function call automatically creates
nodes and edges in a graph. Memory is not a feature you add — it IS
the environment. No explicit "remember this" needed.

```clojure
;; Every definition creates a node
(def users (atom []))
;; → Node: {:id :users :type :atom :ns :my.app :hash "sha:..."}

(defn render-home []
  (ui/list :items @users ...))
;; → Node: {:id :render-home :type :fn :ns :my.app}
;; → Edges automatically derived:
;;   :render-home --reads--> :users
;;   :render-home --calls--> :ui/list

;; Query the graph
(graph/connected :render-home)
;; → everything render-home touches: users, ui/list, ...

(graph/impact :users)
;; → what breaks if users changes?
;; → render-home, user-count-aggregate, export-csv, ...

(graph/path :user-click :rendered-pixel)
;; → the chain: event → handler → swap! → watch → render → paint

;; For the LLM — "what do I need to understand to change X?"
(graph/context :render-home :depth 2)
;; → render-home + everything 2 hops away
;; → perfect context window for LLM modifications

;; Combined with provenance — full causal graph
(graph/causal-chain @broken-value)
;; → which eval → which LLM call → which LoRA → caused this
```

The graph is derived from:
- `env/deps` — function dependency edges
- `env/watches` — atom → watcher edges  
- Provenance — eval → value creation edges
- Namespace containment — ns → symbol edges
- Type relationships — protocol implementation edges

No separate graph database needed. The environment IS the graph.
The store indexes it for fast traversal.

#### Store Layer

Indexes ARE persistent data structures. Not SQLite. A B-tree index
is a PersistentSortedMap. An inverted index is a PersistentHashMap.
Versioned in Git alongside the data. Time-travel restores data AND
indexes — no rebuilds ever.

```clojure
;; Range queries — PersistentSortedMap, ~10µs, pure memory
(store/where {:active true :age [> 30]})

;; Full-text — persistent inverted index, ~100µs
(store/search "login screen error")

;; Vector similarity — HNSW in-memory, ~2ms
(store/similar "user profile page" :k 5)

;; Aggregates — materialized atoms, O(1)
@:stats/active-users
```

No separate KV store needed. `PersistentHashMap` IS the KV store.
No SQLite dependency. Indexes are persistent data in Git.

Isolate architecture: Main Isolate handles swap! (~61µs sync: 5µs
data + 5µs persistent index + 50µs WAL + 1µs delta send). Persist
Isolate receives 32-byte structural deltas, writes git objects,
updates HNSW and embeddings. Main Isolate is NEVER blocked by IO.

**Critical: The Donjure state git repo is SEPARATE from your source
code repo.** State goes to `getApplicationSupportDirectory()/homunculus/state/`.
Your code is never touched. See Donjure-Git.md for details.

#### Write-Ahead Log — Zero-Loss Guarantee

Git flushes every 1-5 seconds. The WAL ensures zero state loss:

```
swap! → memory (5µs) → WAL append (50µs) → index (500µs)
     → git flush later (async) → WAL truncate

Crash? → restart from git commit + replay WAL = exact state
Loss: ZERO. Ever.
```

#### Atom Persistence Flags

```clojure
(def users (atom []))                         ;; always persisted (default)
(def scroll-pos (atom 0 :persist true))       ;; UI state, persisted
(def animation (atom 0.0 :persist false))     ;; ephemeral, not persisted
```

Persist what users expect after restart. Skip ephemeral UI state.

#### Gate: Git round-trip identical, WAL guarantees zero-loss on crash,
mmap reads <10µs, persistent sorted-map range query <10µs,
persistent inverted index search <100µs, vector similarity <5ms,
cold start <50ms, swap! total sync <100µs, zero SQLite dependency.

---

### Phase 4: Transducers (Week 5-6)

Transducers are THE universal computation primitive in Donjure.
Not a performance optimization — the foundation of everything.

A transducer separates WHAT transformation to apply from WHERE
data comes from and WHERE it goes. This single separation enables:
composable themes (transducers on UI data), LLM stream processing
(transducers on token streams), distributed computation (transducers
across nodes), and self-modifying cognition (transducers as thought).

See **Donjure-Fabric.md** for the full vision of transducers as
substrate-independent computation.

Clojure's composable data transformation pipeline.

#### Transducer-producing functions

Each of these, when called with no collection argument, returns a transducer:

`map`, `filter`, `remove`, `take`, `drop`, `take-while`, `drop-while`,
`mapcat`, `cat`, `dedupe`, `partition-all`, `partition-by`,
`map-indexed`, `keep`, `keep-indexed`, `distinct`, `interpose`,
`take-nth`, `random-sample`, `replace`

#### Driving functions

`transduce`, `into` (3-arity), `sequence`, `completing`

#### Early termination

`reduced`, `reduced?`, `unreduced` — wrapping a value signals
the transduction to stop.

#### Gate: All phase1-4 tests green.

---

### Phase 5: Destructuring, Protocols, Multimethods (Week 6-7)

#### Destructuring

Vector: `[a b & rest :as all]`
Map: `{:keys [name age] :or {age 0} :as m}`
Nested: `[[a] {:keys [b]}]`
Works in: `let`, `fn`, `defn`, `loop`, `for`

#### Protocols

```clojure
(defprotocol Renderable
  (render [this])
  (update-props [this props]))

(extend-type :map Renderable
  (render [this] ...)
  (update-props [this props] ...))

(satisfies? Renderable {:type :button})
```

Type dispatch keys: `:keyword`, `:string`, `:number`, `:vector`,
`:map`, `:set`, `:fn`, `:atom`, `:default`

#### Multimethods

```clojure
(defmulti area :shape)
(defmethod area :circle [{:keys [r]}] (* 3.14159 r r))
(defmethod area :rect [{:keys [w h]}] (* w h))
(defmethod area :default [_] 0)
```

#### Gate: All phase1-5 tests green.

---

### Phase 6: Namespaces, Errors, Regex (Week 8)

#### Namespaces

```clojure
(ns my.app
  (:require [donjure.string :as str]
            [donjure.set :refer [union intersection]]))
```

`donjure.core` always available. Qualified access without require:
`(donjure.string/upper-case "hi")`

#### Error Handling

```clojure
(try
  (risky-operation)
  (catch Exception e
    (println (ex-message e))
    (println (ex-data e)))
  (finally
    (cleanup)))

(throw (ex-info "boom" {:code 42}))
(throw (ex-info "outer" {:x 1} cause))
```

#### Regex

```clojure
(re-find #"\d+" "abc123")       ;; → "123"
(re-matches #"\d+" "123")       ;; → "123"
(re-seq #"\d+" "a1b2c3")        ;; → ["1" "2" "3"]
(re-find #"(\w+)@(\w+)" "u@h") ;; → ["u@h" "u" "h"]
```

#### Gate: All phase1-6 tests green.

---

### Phase 7: LLM-Native Layer (Week 9-10)

THIS IS WHAT MAKES DONJURE UNIQUE. No other language has this.

#### Snapshots

```dart
// Dart API
abstract class DonjureEngine {
  Snapshot snapshot();
  void restore(Snapshot snap);
  static Snapshot diff(Snapshot a, Snapshot b);
}

class Snapshot {
  final Map<String, Namespace> namespaces;
  final Map<String, Object?> atoms;
  final Map<String, List<Watch>> watches;
  final int evalCount;
  final DateTime timestamp;

  String toEdn();                        // serialize
  static Snapshot fromEdn(String edn);   // deserialize

  // Persistence targets
  Future<void> toGit(GitRepo repo, String message);
  Future<void> toSqlite(Database db);
  static Future<Snapshot> fromGit(GitRepo repo, String ref);
  static Future<Snapshot> fromSqlite(Database db, int version);
}
```

```clojure
;; Donjure API (available to LLM)
(env/snapshot)                  ;; → snapshot value
(env/restore snap)              ;; → restores environment
(env/diff snap1 snap2)          ;; → {:added [...] :changed [...] :removed [...]}
```

#### Introspection

```clojure
(env/defs)                      ;; → all defined symbols
(env/defs :ns my.app)           ;; → defs in namespace
(env/state)                     ;; → all atoms + values
(env/watches)                   ;; → active watches
(env/history 5)                 ;; → last 5 evals + results
(env/source my-fn)              ;; → source code string
(env/deps my-fn)                ;; → set of called functions
(env/errors)                    ;; → recent errors
(env/stats)                     ;; → eval count, memory, timing
```

#### Provenance Tracking (Core Primitive)

Every value knows where it came from. In a self-evolving system,
this is the difference between "something is broken" and "I know
exactly which LLM call, which LoRA, which user action caused this."

```clojure
;; Every eval gets an ID. Every result carries provenance.
(def x 42)
(provenance x)
;; → {:eval-id    47
;;    :source     :llm           ;; :user, :llm, :system, :repl
;;    :llm-call   "call-abc123"  ;; which LLM generation
;;    :timestamp  #inst "2025-03-07T18:30:00"
;;    :snapshot   "commit-def456"
;;    :expression '(def x 42)}

;; Provenance chains — trace through transformations
(def y (+ x 1))
(provenance y)
;; → {:eval-id  48
;;    :op       :+
;;    :inputs   [{:symbol x :eval-id 47 :source :llm ...}
;;               {:literal 1}]
;;    :parent   47}

;; The killer feature: trace a bug to its root cause
(provenance @broken-widget)
;; → Chain: user clicked button (#eval 30)
;;          → swap! on users (#eval 31, from LLM v2)
;;          → map transform (#eval 32, from LLM v2)
;;          → BUG: LLM v2 generated (map :Name users)
;;                 instead of (map :name users)
;;          → Typo from LLM call "call-xyz"
;;          → LoRA:v2 was responsible
;;          → Rollback to LoRA:v1 would fix it

;; Query provenance
(env/find-by-source :llm)       ;; → all values from LLM
(env/find-by-eval-range 30 35)  ;; → evals 30-35
(env/blame 'render-home)        ;; → who defined this and when
```

Why no other system has this: Provenance requires immutability.
In a mutable system, when you overwrite a value, its origin is lost.
In Donjure, every version persists, every eval is recorded, and
the provenance chain is never broken.

Implementation: each eval increments a counter. Each result gets
a ProvenanceRecord attached as metadata. Because structural sharing,
provenance metadata is tiny relative to the data it describes.

```dart
class ProvenanceRecord {
  final int evalId;
  final String source;         // 'user', 'llm', 'system', 'repl'
  final String? llmCallId;
  final List<int> parentEvals;
  final DateTime timestamp;
  final String? snapshotRef;   // content-hash of env at eval time
  final Object? expression;    // the s-expression that was evaluated
}
```

#### Content-Addressable Snapshots

Snapshots use the content-addressable hashes from Phase 3.
Diffing is O(number of changes), not O(total size).
Storage deduplicates automatically.

```clojure
(def snap1 (env/snapshot))
(content-hash snap1)  ;; → "sha256:aaa..."

(def x 42)
(def snap2 (env/snapshot))
(content-hash snap2)  ;; → "sha256:bbb..." (different — x was added)

;; Diff compares hashes, not values
(env/diff snap1 snap2)
;; Only examines symbols whose hashes differ
;; Everything with same hash is skipped instantly

;; Git storage: snapshots ARE content-addressable objects
;; Two snapshots sharing 99% structure share 99% storage
```

#### Execution Budgets

```clojure
(env/with-budget {:max-ops 100000 :max-time-ms 5000 :max-depth 100}
  (some-potentially-expensive-operation))
;; throws :budget-exceeded if any limit hit
```

```dart
// Dart API
engine.eval(code, budget: Budget(
  maxOps: 100000,
  maxTime: Duration(seconds: 5),
  maxDepth: 100,
));
```

#### Self-Healing Eval

```dart
// Dart API
final result = await engine.tryEval(
  code,
  retries: 3,
  onError: (error, attempt, snap) async {
    // Auto-restores snapshot before each retry
    return await llm.fix(error, code, engine.introspect());
  },
);
```

#### Sandbox

```dart
engine.eval(code, sandbox: Sandbox(
  allow: {'donjure.core', 'donjure.string', 'my.app.ui'},
  deny: {'env/restore', 'env/snapshot'},  // LLM can't mess with snapshots
  readOnly: {'config'},                     // LLM can read but not modify
));
```

#### Gate: All phase1-7 tests green. Snapshot round-trip test: snapshot → EDN → restore → snapshot → EDN must be identical.

---

### Phase 8: Standard Library (Week 11)

#### donjure.string

`join`, `split`, `replace`, `replace-first`, `upper-case`,
`lower-case`, `capitalize`, `trim`, `triml`, `trimr`, `blank?`,
`starts-with?`, `ends-with?`, `includes?`, `reverse`, `escape`

#### donjure.set

`union`, `intersection`, `difference`, `subset?`, `superset?`,
`rename-keys`, `map-invert`, `index`, `select`, `project`

#### donjure.walk

`walk`, `postwalk`, `prewalk`, `postwalk-replace`,
`prewalk-replace`, `stringify-keys`, `keywordize-keys`

#### donjure.edn

`read-string`, `write-string` — EDN is Donjure's serialization format.
Snapshots serialize to EDN. Config files are EDN. Data exchange is EDN.

#### Gate: All tests green. jank conformance >80%.

---

### Phase 9: donjure/flonj — Flutter Bindings (Week 12-13)

The reactive UI layer. This is a PACKAGE, not part of the core language.

#### Reactive State Graph

```clojure
(ns my.app
  (:require [donjure.flonj :as ui]))

;; Atoms with watches auto-trigger UI rebuild
(def users (atom []))
(def filter-text (atom ""))

;; Derived state (computed from other atoms, auto-updates)
(def filtered-users
  (ui/derived [users filter-text]
    (fn [users text]
      (if (empty? text)
        users
        (filter #(includes? (:name %) text) users)))))

;; UI is a pure function of state
(defn user-list []
  (ui/column
    (ui/text-field :value @filter-text
                   :on-change #(reset! filter-text %))
    (ui/list :items @filtered-users
      (fn [{:keys [name age]}]
        (ui/card
          (ui/text name :style :bold)
          (ui/text (str age " years")))))))
```

#### Widget Bindings

The LLM doesn't need to know Flutter APIs. It describes WHAT, not HOW:

```clojure
;; High-level (LLM-friendly)
(ui/screen {:title "Home"}
  (ui/scroll
    (ui/column
      (ui/text "Welcome" :size 24 :weight :bold)
      (ui/button "Click me" :on-tap #(swap! counter inc))
      (ui/list :items @items
        (fn [item] (ui/card (ui/text (:name item))))))))

;; These map to Flutter widgets internally:
;; ui/screen   → Scaffold + AppBar
;; ui/scroll   → SingleChildScrollView
;; ui/column   → Column
;; ui/text     → Text + TextStyle
;; ui/button   → ElevatedButton
;; ui/list     → ListView.builder
;; ui/card     → Card + Padding
```

#### Navigation

```clojure
(ui/navigator
  {:home   user-list
   :detail user-detail
   :settings settings-screen})

(ui/navigate :detail {:user-id 42})
(ui/go-back)
```

#### Error Boundaries

```clojure
(ui/safe-render
  (fn [] (potentially-broken-ui))
  :fallback (fn [error] (ui/text (str "Error: " error))))
```

When the LLM generates broken UI code, the error boundary catches it,
shows the fallback, and the LLM gets the error for self-healing.

#### defshader — S-Expression → GLSL Compiler

Fragment shaders are pure functions: `(position, uniforms) → color`.
That maps perfectly to Donjure's philosophy. The LLM writes shader
logic in s-expressions, Donjure compiles to GLSL.

```clojure
(defshader ripple
  {:uniforms [time :float
              center :vec2
              resolution :vec2
              color :vec4]}
  (let [uv (/ (frag-coord) resolution)
        d  (distance uv center)
        wave (sin (- (* d 40.0) (* time 6.0)))
        intensity (* wave (/ 1.0 (+ 1.0 (* d 20.0))))]
    (+ color (vec4 intensity intensity intensity 0.0))))
```

Compiles to:
```glsl
#include <flutter/runtime_effect.glsl>
uniform float time;
uniform vec2 center;
uniform vec2 resolution;
uniform vec4 color;
out vec4 fragColor;
void main() {
  vec2 uv = FlutterFragCoord().xy / resolution;
  float d = distance(uv, center);
  float wave = sin(d * 40.0 - time * 6.0);
  float intensity = wave * (1.0 / (1.0 + d * 20.0));
  fragColor = color + vec4(intensity, intensity, intensity, 0.0);
}
```

The compilation table:
```
(+ a b)              → (a + b)
(let [x expr] body)  → float x = expr; body
(if c t e)           → c ? t : e
(vec2 x y)           → vec2(x, y)
(.xy v)              → v.xy
(sin x)              → sin(x)
(distance a b)       → distance(a, b)
(mix a b t)          → mix(a, b, t)
(smoothstep e0 e1 x) → smoothstep(e0, e1, x)
(texture sampler uv) → texture(sampler, uv)
(frag-coord)         → FlutterFragCoord().xy
```

Shader effects compose via `comp`, and the compiler fuses them
into a single shader pass:

```clojure
(def blur (shader/gaussian-blur 3.0))
(def vignette (shader/vignette 0.8 0.2))
(defshader post-process
  {:uniforms [resolution :vec2 texture :sampler2D]}
  (comp blur vignette))
;; → one GLSL shader, no intermediate render targets
```

Uniforms are controlled by Donjure atoms — the shader reacts to
state changes automatically:

```clojure
(def shader-state (atom {:time 0.0 :center [0.5 0.5]}))

(ui/shader-canvas :shader "ripple"
                  :uniforms @shader-state
                  :on-tap #(swap! shader-state assoc :center %))
```

---

### Phase 10: donjure/shelf — Backend Bindings (Week 14)

Dart backend services written in Donjure.

```clojure
(ns my.api
  (:require [donjure.shelf :as http]
            [donjure.edn :as edn]))

(defn handle-users [request]
  {:status 200
   :headers {"content-type" "application/edn"}
   :body (edn/write-string @users)})

(defn handle-create-user [request]
  (let [user (edn/read-string (:body request))]
    (swap! users conj user)
    {:status 201
     :body (edn/write-string user)}))

(http/serve
  {:port 8080
   :routes [[:get  "/users"     handle-users]
            [:post "/users"     handle-create-user]
            [:get  "/health"    (fn [_] {:status 200})]]})
```

Ring-style request/response maps. Pure functions.
The same persistent data structures on backend and frontend.
Share schemas between donjure/flonj and donjure/shelf.

---

### Phase 11: donjure/model — Model Evolution (Week 15-16)

PersistentModel, LoRA management, burn detection.
See Model Evolution Architecture section and Donjure-LLM.md.

---

### Phase 12: defcompute — GPU Compute (Week 17, experimental)

Bulk numerical operations on GPU via compute shaders.
Accessed through dart:ffi → Metal (macOS/iOS) / Vulkan (Android).

#### What GPU Can and Cannot Do

```
CAN:  f(numbers) → numbers, applied to 10,000 elements in parallel
      Particle physics, image transforms, audio DSP, vector math

CANNOT: eval, dynamic dispatch, recursion, string ops, persistent
        data traversal, anything that needs variable types or heap
```

A fragment shader is read-only per-pixel. A compute shader can read
AND write buffers. That's the difference.

#### defcompute

```clojure
;; Pure function on typed buffers → compiled to Metal/Vulkan compute
(defcompute physics-step
  [positions :buffer<vec2>
   velocities :buffer<vec2>
   dt :float
   gravity :vec2]
  (fn [i :uint]
    (let [vel (+ (nth velocities i) (* gravity dt))
          pos (+ (nth positions i) (* vel dt))]
      (set! (nth positions i) pos)
      (set! (nth velocities i) vel))))

;; Donjure auto-dispatches:
;; < 1000 elements → CPU (GPU dispatch overhead not worth it)
;; > 1000 elements → GPU via defcompute
```

Same s-expression compiler as defshader, different targets:

```
Donjure s-expr → GLSL fragment  (defshader, Flutter FragmentProgram)
Donjure s-expr → MSL compute    (defcompute, Metal via FFI on macOS/iOS)
Donjure s-expr → Vulkan compute (defcompute, Vulkan via FFI on Android)
Donjure s-expr → WGSL compute   (defcompute, WebGPU on web, future)
```

Use cases: particle systems, image processing, audio synthesis,
physics simulation, nearest-neighbor search on embeddings.

---

### Phase 13: donjure/ml — ML Inference (Week 18)

On-device ML inference via ONNX Runtime FFI. Donjure orchestrates,
ONNX Runtime computes. Start with inference, expand later.

#### donjure/ml API — Inference

```clojure
(ns my.app
  (:require [donjure.ml :as ml]))

;; Load model (ONNX, runs on Metal/CoreML/NNAPI)
(def classifier (ml/load-model "assets/sentiment.onnx"))

;; Inference
(ml/predict classifier {:text "Great app!"})
;; → {:label :positive :confidence 0.94}

;; Embeddings
(def embedding (ml/embed classifier "Hello world"))
;; → [0.12 -0.34 0.56 ...] (384-dim vector)

;; Similarity search (pure Donjure transducers)
(defn find-similar [query-emb all-embs k]
  (into []
    (comp
      (map (fn [{:keys [id emb]}]
             {:id id :score (ml/cosine-similarity query-emb emb)}))
      (top-k k :score))
    all-embs))

;; With defcompute (GPU-accelerated on >10k vectors):
(defcompute batch-cosine-sim
  [query :buffer<float32>[384]
   corpus :buffer<float32>[n 384]
   scores :buffer<float32>[n]]
  (fn [i :uint]
    (set! (nth scores i)
          (dot (nth-row corpus i) query))))

;; Server communication for model evolution
(ml/upload-training-data server-url interaction-logs)
(ml/download-lora server-url "donjure-v3")
(ml/swap-lora! model-atom new-lora)  ;; hot-swap on device
```

#### Gate: ONNX model loads, inference returns correct results,
similarity search matches brute-force CPU baseline.

---

### Phase 14: donjure/ml — Full ML Library (Week 20+, ambitious)

A Donjure-native ML library. Not a PyTorch clone — a functional,
immutable, Donjure-idiomatic approach to machine learning.

#### Why This Is Possible on Apple Silicon

Apple Silicon has **unified memory** — CPU and GPU share the same
RAM with zero-copy access. An M4 Pro has 48GB, an M4 Max has 128GB.
A 7B parameter model at fp16 needs ~14GB. It fits. You can train on it.

Metal Performance Shaders (MPS) provides optimized kernels for matmul,
convolution, attention, and other ML primitives. PyTorch already uses
MPS as a backend. We can too, via dart:ffi → Metal.

The Apple Neural Engine (ANE) accelerates inference further for
CoreML-compatible models.

This means: on Apple Silicon desktop/laptop, Donjure can do real ML.
On mobile (iPhone/Android), stick to inference-only (Phase 13).

#### Architecture: Tensors as Persistent Data

```clojure
;; A Tensor in donjure/ml is an immutable value
;; Like PersistentVector but for n-dimensional numerical data
;; Backed by a flat buffer, with shape and stride metadata

(def t1 (ml/tensor [[1 2 3] [4 5 6]]))  ;; shape: [2 3]
(def t2 (ml/reshape t1 [3 2]))           ;; shape: [3 2], shares buffer
(def t3 (ml/transpose t1))               ;; shape: [3 2], shares buffer

;; Tensors are immutable — operations return new tensors
(def t4 (ml/add t1 (ml/tensor [[10 20 30] [40 50 60]])))
;; t1 unchanged, t4 is new

;; But the backing buffer can be shared (structural sharing!)
;; reshape, transpose, slice — zero copy, just new metadata
;; add, matmul, etc — new buffer, computed on GPU
```

#### Core Operations (backed by Metal via defcompute)

```clojure
;; Tensor creation
(ml/tensor data)              ;; from nested vectors
(ml/zeros shape)              ;; zero tensor
(ml/ones shape)               ;; ones tensor
(ml/rand shape)               ;; random uniform
(ml/randn shape)              ;; random normal
(ml/arange start end step)    ;; range tensor
(ml/eye n)                    ;; identity matrix

;; Shape operations (zero-copy, new metadata only)
(ml/reshape t shape)
(ml/transpose t)
(ml/permute t dims)
(ml/squeeze t)
(ml/unsqueeze t dim)
(ml/slice t dim start end)
(ml/cat tensors dim)          ;; concatenate

;; Element-wise (GPU via defcompute)
(ml/add t1 t2)
(ml/sub t1 t2)
(ml/mul t1 t2)                ;; element-wise multiply
(ml/div t1 t2)
(ml/pow t n)
(ml/sqrt t)
(ml/exp t)
(ml/log t)
(ml/abs t)
(ml/neg t)
(ml/clamp t min max)

;; Reduction (GPU via defcompute)
(ml/sum t)                    ;; sum all
(ml/sum t dim)                ;; sum along dimension
(ml/mean t dim)
(ml/max t dim)
(ml/min t dim)
(ml/argmax t dim)
(ml/argmin t dim)

;; Linear algebra (Metal Performance Shaders)
(ml/matmul t1 t2)             ;; matrix multiplication
(ml/dot t1 t2)                ;; dot product
(ml/norm t)                   ;; L2 norm

;; Activation functions
(ml/relu t)
(ml/sigmoid t)
(ml/tanh t)
(ml/softmax t dim)
(ml/gelu t)
(ml/silu t)

;; Comparison (returns boolean tensor)
(ml/gt t1 t2)
(ml/lt t1 t2)
(ml/eq t1 t2)
(ml/where cond t1 t2)         ;; conditional select
```

#### Neural Network Building Blocks

```clojure
;; A layer is a pure function: tensor → tensor
;; With parameters stored as a map of tensors

(defn linear [in-features out-features]
  {:weight (ml/randn [out-features in-features])
   :bias   (ml/zeros [out-features])
   :forward (fn [params x]
              (ml/add (ml/matmul x (ml/transpose (:weight params)))
                      (:bias params)))})

(defn layer-norm [features]
  {:gamma (ml/ones [features])
   :beta  (ml/zeros [features])
   :forward (fn [params x]
              (let [mean (ml/mean x -1)
                    var  (ml/mean (ml/pow (ml/sub x mean) 2) -1)
                    norm (ml/div (ml/sub x mean) (ml/sqrt (ml/add var 1e-5)))]
                (ml/add (ml/mul (:gamma params) norm) (:beta params))))})

;; Compose layers — just function composition
(defn mlp [in-dim hidden-dim out-dim]
  (let [l1 (linear in-dim hidden-dim)
        l2 (linear hidden-dim out-dim)]
    {:params {:l1 (dissoc l1 :forward)
              :l2 (dissoc l2 :forward)}
     :forward (fn [params x]
                (->> x
                     ((:forward l1) (:l1 params))
                     (ml/relu)
                     ((:forward l2) (:l2 params))))}))
```

#### Autograd (Automatic Differentiation)

```clojure
;; Donjure-native autograd — functional, no mutation
;; Each operation records a backward function
;; grad returns a map of parameter → gradient

(defn mse-loss [predicted target]
  (ml/mean (ml/pow (ml/sub predicted target) 2)))

;; Compute gradients — returns a map of tensor → gradient tensor
(def grads (ml/grad mse-loss params input target))

;; Update step — pure function, returns new params
(defn sgd-step [params grads lr]
  (into {}
    (map (fn [[k v]]
           [k (ml/sub v (ml/mul (get grads k) lr))]))
    params))

;; Training loop — functional, uses loop/recur
(defn train [model data epochs lr]
  (loop [params (:params model)
         epoch 0]
    (if (= epoch epochs)
      params
      (let [loss-sum (atom 0.0)]
        (doseq [{:keys [input target]} data]
          (let [pred   ((:forward model) params input)
                loss   (mse-loss pred target)
                grads  (ml/grad mse-loss params input target)]
            (swap! loss-sum + (ml/item loss))
            ;; params is rebound, not mutated
            (set! params (sgd-step params grads lr))))
        (println (str "Epoch " epoch " loss: " @loss-sum))
        (recur params (inc epoch))))))
```

#### LoRA in Donjure

```clojure
;; LoRA adapter — just two small tensors
(defn lora-adapter [in-dim out-dim rank]
  {:A (ml/randn [rank in-dim])
   :B (ml/zeros [out-dim rank])})    ;; B starts at zero → no initial change

;; Apply LoRA to a linear layer
(defn lora-linear [base-params lora-params x]
  (let [base-out (ml/matmul x (ml/transpose (:weight base-params)))
        lora-out (ml/matmul (ml/matmul x (ml/transpose (:A lora-params)))
                            (ml/transpose (:B lora-params)))]
    (ml/add (ml/add base-out lora-out) (:bias base-params))))

;; Freeze base, train only LoRA
(defn train-lora [model lora-params data epochs lr]
  ;; Only LoRA params get gradients — base model frozen
  (loop [lora lora-params epoch 0]
    (if (= epoch epochs) lora
      (let [grads (ml/grad loss-fn {:lora lora} data)]
        (recur (sgd-step lora (:lora grads) lr) (inc epoch))))))

;; Consolidate: merge LoRA into base (persistent! analog)
(defn consolidate-lora [base-weight lora]
  (ml/add base-weight (ml/matmul (:B lora) (:A lora))))
```

#### The Key Insight: Parameters are Persistent Data

```clojure
;; Model params are a map of tensors — immutable values
(def model-v1 (load-pretrained "model.onnx"))

;; Training returns NEW params, v1 unchanged
(def model-v2 (train model-v1 data 10 0.001))

;; Snapshot works because params are values
(def snap (env/snapshot))  ;; includes model params in atoms

;; Rollback restores previous params
(env/restore snap)

;; Diff shows which tensors changed
(env/diff snap1 snap2)
;; → {:changed [:layer3.weight :layer3.bias]}
```

This is where Donjure's persistent data philosophy meets ML directly.
Model parameters are just data. Training is a pure function that
takes data in and returns new data out. Snapshots, rollbacks, branching,
merging — all work because tensors are values.

#### Platform-Specific Backends

```
Operation          Apple Silicon         Android/Other        Web
═══════════        ═════════════         ═════════════        ═══
matmul             Metal MPS             Vulkan Compute       WebGPU
element-wise       Metal Compute         Vulkan Compute       WebGPU
reduction          Metal MPS             Vulkan Compute       WebGPU
attention          Metal MPS             ONNX Runtime         ONNX.js
conv2d             Metal MPS             Vulkan Compute       WebGPU
autograd           CPU (tape-based)      CPU (tape-based)     CPU
LoRA train         Metal MPS (unified)   Server only          Server only
Full train         Metal MPS (unified)   Server only          Server only
```

Apple Silicon is the primary development target because unified
memory means zero-copy between CPU and GPU. A 7B model at fp16
fits in 14GB — an M4 Pro has 48GB.

#### What NOT to Build (even in this ambitious phase)

- Distributed training (multi-GPU/multi-node)
- Custom CUDA kernels (Metal only)
- Full transformer training from scratch (use pre-trained + LoRA)
- Compiler optimizations (XLA/TVM level)
- Quantization (use existing tools, import quantized weights)

#### Gate: Tensor ops correct against NumPy reference, matmul matches
Metal MPS performance, autograd produces correct gradients for simple
networks, LoRA training converges on toy task.

---

### Phase 15: donjure/spec — Schemas & Generative Testing (Week 22)

Specs are contracts between the LLM and the runtime. They catch errors
BEFORE execution and make the self-healing loop 10x faster.

```clojure
;; Define a schema
(def-spec User
  {:name    string?
   :age     (and pos-int? #(< % 150))
   :email   #(re-matches #".+@.+" %)
   :active  boolean?})

(def-spec UserList (coll-of User))

;; Validate data
(spec/valid? User {:name "Alice" :age 30 :active true})   ;; → true
(spec/valid? User {:name "Alice" :age -5 :active "yes"})  ;; → false

;; Explain failures — gives the LLM actionable error info
(spec/explain User {:name "Alice" :age -5 :active "yes"})
;; → {:age  {:pred pos-int? :got -5}
;;    :active {:pred boolean? :got "yes"}}

;; Specs on functions
(def-spec process-users
  :args (cat :users UserList)
  :ret  UserList
  :fn   #(every? :active (:ret %)))  ;; postcondition

;; Instrument — auto-validate on every call
(spec/instrument process-users)
;; Now (process-users bad-data) throws with spec error before execution

;; Generative testing — Donjure creates random data from specs
(spec/gen User)
;; → {:name "xK2m" :age 47 :email "a@b" :active false}

(spec/test process-users
  :num-tests 100
  :gen {:users (spec/gen UserList)})
;; Runs process-users 100 times with random valid inputs
;; Checks postcondition each time
;; Finds edge cases you never thought of
```

Why this is a force multiplier: The LLM generates code. The spec
catches malformed data BEFORE eval. No broken UI, no rollback.
The spec error tells the LLM exactly what's wrong. The LLM fixes
it in one shot instead of three retries.

#### Gate: Specs validate correctly, generative tests find injected
bugs, instrumented functions reject invalid input before execution.

---

### Phase 16: donjure/data — Embedded Datalog Database (Week 24)

A Datomic-like embedded database. Queries are s-expressions. The
database is an atom. History is free (persistent data).

```clojure
(ns my.app
  (:require [donjure.data :as d]))

;; Create database with schema
(def db (d/create-db
  {:user/name   {:type :string :index true}
   :user/age    {:type :long}
   :user/email  {:type :string :unique true}
   :user/active {:type :boolean}}))

;; Transact data (returns new db, old db unchanged)
(def db2 (d/transact db
  [{:user/name "Alice" :user/age 30 :user/email "alice@x.com" :user/active true}
   {:user/name "Bob" :user/age 25 :user/email "bob@x.com" :user/active false}]))

;; Query — Datalog syntax in s-expressions
(d/q '[:find ?name ?age
        :where [?e :user/name ?name]
               [?e :user/age ?age]
               [?e :user/active true]]
     db2)
;; → [["Alice" 30]]

;; Parameterized queries
(d/q '[:find ?name
        :in $ ?min-age
        :where [?e :user/name ?name]
               [?e :user/age ?age]
               [(> ?age ?min-age)]]
     db2 25)
;; → [["Alice"]]

;; History is free — db is persistent data
(def db3 (d/transact db2
  [[:db/retract [:user/email "bob@x.com"] :user/active false]
   [:db/add [:user/email "bob@x.com"] :user/active true]]))

;; Time travel queries
(d/q '[:find ?name ?active
        :where [?e :user/name ?name]
               [?e :user/active ?active]]
     db2)  ;; Bob inactive
;; → [["Alice" true] ["Bob" false]]

(d/q '[:find ?name ?active
        :where [?e :user/name ?name]
               [?e :user/active ?active]]
     db3)  ;; Bob activated
;; → [["Alice" true] ["Bob" true]]

;; Database is an atom — integrates with snapshots
(def app-db (atom (d/create-db schema)))
(swap! app-db d/transact data)
;; Snapshots capture the entire database state
;; Rollback restores it
```

Why embedded Datalog: The LLM can query and modify structured data
using a declarative language. No SQL injection. No ORM. The database
IS persistent data, so snapshots/rollback work automatically.

#### Gate: Datalog queries return correct results, transactions
produce immutable database values, history queries work across
multiple transaction states.

---

### Phase 17: donjure/agent — Multi-Agent Orchestration (Week 26)

Multiple specialized LLMs collaborating through specs.

```clojure
(ns my.app
  (:require [donjure.agent :as agent]))

;; Define specialized agents
(def-agent ui-designer
  {:role        "UI/UX specialist"
   :model       (with-lora base-model :ui-design)
   :system      "You design UIs in donjure/flonj s-expressions."
   :spec-in     ScreenRequirement
   :spec-out    UITree
   :budget      {:max-ops 50000 :max-time-ms 10000}})

(def-agent data-architect
  {:role        "Data modeling specialist"
   :model       (with-lora base-model :data-modeling)
   :system      "You design data schemas using donjure/spec."
   :spec-in     FeatureRequirement
   :spec-out    DataSchema})

(def-agent code-reviewer
  {:role        "Code quality reviewer"
   :model       (with-lora base-model :code-review)
   :system      "You review Donjure code for correctness and quality."
   :spec-in     DonjureCode
   :spec-out    ReviewResult})

;; Orchestrate — agents communicate via spec-validated data
(defn build-feature [requirement]
  (let [snap         (env/snapshot)                    ;; safety net
        data-model   (agent/ask data-architect requirement)
        _            (spec/validate DataSchema data-model)
        ui-tree      (agent/ask ui-designer
                       (assoc requirement :data-model data-model))
        _            (spec/validate UITree ui-tree)
        review       (agent/ask code-reviewer
                       {:data data-model :ui ui-tree})]
    (if (:approved review)
      (do (agent/commit! {:data data-model :ui ui-tree})
          {:status :success})
      (if (< (:attempt review) 3)
        (recur (agent/incorporate-feedback requirement review))
        (do (env/restore snap)
            {:status :failed :reason (:feedback review)})))))

;; Pipeline — composable agent workflows
(def feature-pipeline
  (agent/pipeline
    data-architect    ;; step 1: design data
    ui-designer       ;; step 2: design UI (receives step 1 output)
    code-reviewer     ;; step 3: review (receives all previous)
    :retry 3
    :on-failure :rollback))

(agent/run feature-pipeline {:feature "User profile page"})
```

Each agent has its own LoRA (from the Persistent Model Tree).
Specs are contracts between agents. Snapshots before each step.
Automatic rollback if any agent fails or review rejects.

#### Gate: Multi-agent pipeline completes, specs enforce contracts
between agents, rollback works on agent failure.

---

### Phase 18: Time-Travel Debugger (Week 28)

Visual debugger that scrubs through evolution history.

```clojure
;; In donjure/flonj — a widget that shows evolution history
(ui/time-travel-inspector
  {:snapshots    (git/log)
   :on-select    (fn [snap]
                   (env/restore snap))
   :diff-view    true        ;; show what changed between snapshots
   :side-by-side true        ;; current vs. selected snapshot
   :auto-play    false})     ;; scrub manually or auto-play evolution

;; Programmatic time travel
(defn find-regression [test-fn]
  ;; Like git bisect but for Donjure snapshots
  (let [history (git/log)
        good    (first history)       ;; oldest known good
        bad     (last history)]       ;; current (broken)
    (loop [lo 0 hi (dec (count history))]
      (if (>= lo hi)
        (nth history lo)
        (let [mid  (quot (+ lo hi) 2)
              snap (nth history mid)]
          (env/restore snap)
          (if (test-fn)
            (recur (inc mid) hi)     ;; still good, bug is later
            (recur lo mid)))))))     ;; broken, bug is earlier

;; "When did the login screen break?"
(find-regression #(try (render-login) true (catch Exception e false)))
;; → returns the exact snapshot where it broke
```

#### Gate: Timeline shows snapshots, selecting restores state,
diff-view highlights changes, bisect finds regressions.

---

### Phase 19: donjure/anim — Declarative Animations (Week 29)

Animations as data. The LLM describes motion, Donjure executes.

```clojure
;; Simple animation
(ui/animate :opacity
  {:from 0.0 :to 1.0 :duration 300 :easing :ease-out})

;; Sequenced
(ui/animate-seq
  [(ui/animate :opacity {:from 0 :to 1 :duration 200})
   (ui/animate :translate-y {:from 50 :to 0 :duration 300 :easing :spring})]
  :stagger 100)    ;; 100ms between each

;; Reactive — animation tied to atom
(def scroll-y (atom 0))
(ui/animate :scale
  {:value (ui/interpolate @scroll-y [0 500] [1.0 0.5])
   :duration 0})   ;; instant, driven by scroll

;; Physics-based
(ui/spring :translate-x
  {:to @target-x :stiffness 200 :damping 20 :mass 1.0})

;; Keyframes
(ui/keyframes :color
  {0.0  (rgb 255 0 0)
   0.5  (rgb 0 255 0)
   1.0  (rgb 0 0 255)}
  :duration 2000
  :repeat :infinite)

;; Combined with defshader — animated shader effects
(ui/shader-canvas
  :shader glow-shader
  :uniforms {:time     (ui/elapsed-seconds)
             :intensity (ui/spring-value @hover-state 0.0 1.0)})
```

#### Gate: Animations render at 60fps, spring physics behaves
correctly, staggered sequences time correctly.

---

### Phase 20: donjure/audio — Sound Synthesis (Week 30, experimental)

Audio as pure functions on sample buffers via defcompute.

```clojure
(ns my.app
  (:require [donjure.audio :as audio]))

;; Oscillators — pure functions
(defn sine-osc [freq phase sample-rate]
  (fn [t] (Math/sin (* 2.0 Math/PI freq (+ t phase)))))

(defn saw-osc [freq]
  (fn [t] (- (* 2.0 (mod (* freq t) 1.0)) 1.0)))

;; Filters — compose like transducers
(defn low-pass [cutoff resonance]
  (fn [samples] ...))

;; Synth — composition of oscillators + filters
(def my-synth
  (audio/synth
    {:osc1 (sine-osc 440 0)
     :osc2 (saw-osc 220)
     :mix  (fn [o1 o2] (* 0.5 (+ o1 o2)))
     :filter (low-pass 1000 0.7)
     :envelope (audio/adsr 0.01 0.1 0.7 0.3)}))

;; Play — defcompute generates samples on GPU
(audio/play my-synth :duration 2.0)

;; Reactive — synth parameters tied to UI
(def cutoff-freq (atom 1000))
(audio/play-reactive my-synth
  {:filter-cutoff @cutoff-freq})
;; Moving a slider changes the sound in real-time
```

#### Gate: Sine wave renders correctly, filter modifies spectrum,
GPU synthesis matches CPU output.

---

### Phase 21: donjure/viz — Data Visualization (Week 31)

Charts and graphs as s-expressions. GPU-accelerated for large datasets.

```clojure
(ns my.app
  (:require [donjure.viz :as viz]))

;; Declarative charts — data-driven
(viz/line-chart
  {:data   @time-series
   :x      :timestamp
   :y      :value
   :color  :category
   :title  "Revenue Over Time"})

(viz/scatter-plot
  {:data   @embeddings
   :x      #(nth % 0)
   :y      #(nth % 1)
   :color  :cluster
   :size   :importance
   :on-tap (fn [point] (ui/navigate :detail point))})

;; Large dataset — GPU-accelerated via defshader
(viz/heatmap
  {:data       @matrix-10000x10000
   :color-map  :viridis
   :gpu        true})    ;; renders as fragment shader

;; Network graph
(viz/force-graph
  {:nodes  @entities
   :edges  @relationships
   :layout :force-directed    ;; physics via defcompute
   :on-tap (fn [node] ...)})

;; Composable
(viz/dashboard
  {:layout [[line-chart scatter-plot]
            [heatmap   force-graph]]
   :sync-zoom true})          ;; zoom one, zoom all
```

#### Gate: Charts render correctly, large datasets use GPU path,
interactive features (tap, zoom, pan) work.

---

### Phase 22: Natural Language Shell (Week 32)

Talk to the app. LLM translates natural language to Donjure.

```clojure
;; User speaks or types natural language
(shell/exec "Make the header bigger and add a dark mode toggle")

;; Under the hood:
;; 1. LLM receives: current env/defs, env/state, UI tree + user request
;; 2. LLM generates Donjure code:
;;    (swap! header-style assoc :font-size 28)
;;    (def dark-mode (atom false))
;;    (defn toggle-dark-mode [] (swap! dark-mode not))
;;    ;; + adds toggle button to header
;; 3. Code validated against specs
;; 4. Evaluated in sandbox
;; 5. UI updates

;; Conversational — maintains context
(shell/exec "Actually, make it 32px")
;; LLM knows "it" = header font-size from previous turn

;; Query mode
(shell/ask "How many active users are there?")
;; → LLM queries: (count (filter :active @users))
;; → Returns: "There are 47 active users."

;; Explain mode
(shell/explain "Why is the login screen slow?")
;; → LLM reads: (env/stats), (env/history 10), render times
;; → Returns: "The login screen re-renders on every keystroke
;;             because filter-text atom triggers full user-list
;;             recomputation. Consider using ui/derived with
;;             a debounce."
```

#### Gate: Simple commands execute correctly, context maintained
across turns, explain mode reads environment accurately.

---

### Phase 23: Self-Modifying Inspector (Week 33)

The app debugs and fixes itself.

```clojure
;; The inspector is a Donjure program that reads its own state
(defn self-diagnose []
  (let [errors   (env/errors)
        slow-fns (filter #(> (:avg-time %) 16)
                         (env/function-stats))
        unused   (env/unreferenced-defs)]
    {:errors     errors
     :slow       (map :name slow-fns)
     :unused     unused
     :suggestion (agent/ask code-reviewer
                   {:errors errors :slow slow-fns})}))

;; Auto-fix — the app fixes itself
(defn self-heal-loop []
  (let [diagnosis (self-diagnose)]
    (when (seq (:errors diagnosis))
      (let [snap (env/snapshot)
            fix  (agent/ask code-reviewer
                   {:diagnose diagnosis
                    :request "Fix these issues"})]
        (try
          (env/eval-safe fix)
          (println "Self-healed:" (count (:errors diagnosis)) "issues")
          (catch Exception e
            (env/restore snap)
            (println "Self-heal failed, rolled back")))))))

;; Scheduled
(every 60000 self-heal-loop)  ;; self-diagnose every 60 seconds
```

#### Gate: Diagnose identifies injected bugs, auto-fix resolves
simple issues, rollback works on failed fixes.

---

### Phase 24: Multi-User Evolution & A/B Testing (Week 34)

Different users see different variants. Scores collected automatically.

```clojure
(ns my.app
  (:require [donjure.evolve :as evolve]))

;; Define variants
(def login-variants
  (evolve/variants
    {:v1 (env/snapshot-at "commit-abc")   ;; simple login
     :v2 (env/snapshot-at "commit-def")   ;; login with social
     :v3 (env/snapshot-at "commit-ghi")}  ;; login with biometric
    :assignment :random                     ;; or :deterministic by user-id
    :split [0.33 0.34 0.33]))

;; Each user gets assigned a variant
(evolve/get-variant login-variants user-id)
;; → :v2 (for this user)

;; Metrics collected automatically
(evolve/track :login-success {:variant :v2 :user user-id})
(evolve/track :time-to-complete {:variant :v2 :duration 3400})

;; After enough data
(evolve/results login-variants)
;; → {:v1 {:conversion 0.72 :avg-time 5200 :n 1000}
;;    :v2 {:conversion 0.85 :avg-time 3100 :n 1020}
;;    :v3 {:conversion 0.91 :avg-time 2800 :n 980}}

;; Auto-promote winner
(evolve/promote login-variants :v3)
;; → merges v3 snapshot to main, all users get v3
```

#### Gate: Users assigned to variants deterministically, metrics
collected correctly, promotion merges snapshot.

---

### Phase 25: Marketplace — Share Evolved Apps (Week 36)

Snapshots as shareable, forkable artifacts.

```clojure
(ns my.app
  (:require [donjure.market :as market]))

;; Publish a snapshot
(market/publish
  {:name        "Login Screen with Biometric"
   :description "Evolved login with Face ID support"
   :snapshot    (env/snapshot)
   :tags        [:login :auth :biometric]
   :license     :mit})

;; Browse
(market/search "login screen")
;; → [{:name "Login with Social" :author "alice" :stars 47 :forks 12}
;;    {:name "Login Biometric" :author "bob" :stars 89 :forks 34}]

;; Fork — creates a new branch from someone else's snapshot
(def forked (market/fork "bob/login-biometric"))
;; → new snapshot in your git, based on bob's

;; Evolve the fork
(env/restore forked)
;; ... modify, evolve, improve ...
(market/publish-fork
  {:parent "bob/login-biometric"
   :name   "Login Biometric + Dark Mode"})
```

#### Gate: Snapshots serialize/deserialize across projects, fork
creates independent copy, search returns relevant results.

---

### Phase 26: donjure/native — AOT Compilation (Week 38, ambitious)

Compile Donjure to Dart for production. Interpreter for dev, compiled
for release.

```
Development:  Donjure Source → Interpreter → Hot Reload
              Fast iteration, REPL, introspection

Production:   Donjure Source → Dart Source → dart compile
              No interpreter overhead, tree-shaking, AOT
```

```clojure
;; Compile a namespace to Dart
(native/compile 'my.app.core
  {:output "lib/generated/app_core.dart"
   :target :dart                ;; or :flutter for widget code
   :optimize :aggressive})      ;; inline, dead code elimination

;; The generated Dart code uses the same persistent data structures
;; but all dispatch is resolved at compile time
```

This is like ClojureDart but for our dialect. The persistent data
structures are the same Dart classes in both interpreted and compiled
mode. The difference is: compiled code has no eval overhead, and
the Dart AOT compiler can optimize it further.

**Hybrid mode:** Static parts compiled, dynamic parts (LLM-generated)
still interpreted. The boundary is explicit:

```clojure
;; Compiled at build time — static, fast
(defn ^:static process-users [users]
  (into [] (comp (filter :active) (map format-user)) users))

;; Interpreted at runtime — dynamic, LLM can modify
(defn render-user-card [user]
  ;; This function can be redefined by the LLM at runtime
  (ui/card (ui/text (:name user))))
```

#### Gate: Compiled Dart produces identical output to interpreted
Donjure, performance within 1.5x of hand-written Dart.

---

### Phase 27: donjure/collab — Real-Time Collaborative Editing (Week 40)

Multiple developers evolve the same app simultaneously.

```clojure
;; CRDT-based state sync on atoms
(def shared-state (collab/shared-atom
  {:users []}
  :sync-url "wss://collab.homunculus.dev/room/abc"))

;; Changes merge automatically — CRDTs resolve conflicts
;; Each developer has their own Donjure engine
;; Atom changes are broadcast and merged

;; Git for code, CRDTs for live state
;; When a developer likes their changes:
(collab/propose "Added dark mode toggle")
;; Other developers see the proposal, can accept/reject
;; Accepted proposals become git commits

;; Conflict resolution
(collab/on-conflict
  (fn [local remote]
    ;; Show both variants, let user pick
    ;; Or: auto-merge with LLM assistance
    (agent/ask merge-agent {:local local :remote remote})))
```

#### Gate: Two engines sync state via CRDTs, concurrent edits merge
correctly, proposals create git commits.

---

### Phase 28: Live REPL in the App (Week 41)

Embedded terminal for live Donjure evaluation.

```clojure
;; A widget that provides an in-app REPL
(ui/repl
  {:position     :bottom-sheet
   :height       300
   :auto-suggest true           ;; LLM-powered suggestions
   :env-view     true           ;; show defined symbols
   :state-view   true           ;; show atom values live
   :history      true})         ;; command history

;; The REPL evaluates in the same engine as the app
;; Changes are immediately visible in the UI
;; Type: (swap! header-color (constantly :red))
;; → header turns red instantly

;; REPL with introspection
;; Type: (env/defs)
;; → see all defined functions and values
;; Type: (env/source render-home)
;; → see the source code of render-home
;; Type: (env/deps render-home)
;; → see what render-home depends on
```

#### Gate: REPL evaluates expressions, results appear in UI
immediately, introspection commands work, history persists.

---

### Phase 29: donjure/render — Custom Rendering on Impeller (Week 44, visionary)

Replace Flutter's Widget/Element/RenderObject tree with a direct
Donjure → Impeller pipeline. This is the ultimate performance play.

#### Why Flutter's Widget Layer Is Overhead for Donjure

```
Flutter's pipeline (7 layers):
  Donjure s-expr
    → translate to Widget constructors      ← overhead
    → Flutter diffs Widget → Element tree   ← overhead (we don't need diffing)
    → Element → RenderObject tree           ← overhead
    → RenderObject layout
    → RenderObject paint → Impeller commands
    → Impeller → Metal/Vulkan → GPU → Pixels

Donjure/render pipeline (4 layers):
  Donjure s-expr
    → layout (pure function on persistent data)
    → paint → Impeller commands directly
    → Impeller → Metal/Vulkan → GPU → Pixels
```

Flutter's three trees exist because Flutter is designed for humans
who manage mutable state. Donjure has immutable data + watches.
We KNOW what changed — the watch tells us. No tree diffing needed.

#### Architecture

```
donjure/render (pure Dart, no Flutter widget layer)
├── layout.dart      — constraint-based layout engine
│                      Input: Donjure UI data + constraints
│                      Output: positioned boxes
│                      Pure function: same input = same output
│
├── paint.dart       — paints to Impeller Scene
│                      Walks layout tree
│                      Emits Impeller draw commands
│                      Uses defshader for custom effects
│
├── input.dart       — gesture recognition + hit testing
│                      Touch/mouse events → Donjure callbacks
│                      Hit test on layout tree
│
├── text.dart        — text layout (wraps dart:ui Paragraph)
│                      Font loading, shaping, line breaking
│
└── compose.dart     — composes layers for scrolling, clipping
                       Manages Impeller layer tree
```

```clojure
;; The Donjure/render API — same s-expressions, different backend
(ns my.app
  (:require [donjure.render :as r]))

;; Layout is a pure function: data → positioned boxes
(defn user-card [user constraints]
  (r/vbox {:padding 16 :gap 8}
    (r/text (:name user) {:size 18 :weight :bold})
    (r/text (str (:age user) " years") {:size 14 :color :gray})
    (r/hbox {:gap 12}
      (r/button "Edit" {:on-tap #(edit-user (:id user))})
      (r/button "Delete" {:on-tap #(delete-user (:id user))}))))

;; Scrollable list — only renders visible items
(defn user-list [users viewport]
  (r/scroll-view {:direction :vertical}
    (r/virtual-list
      :items users
      :item-height 80
      :viewport viewport
      :render-fn user-card)))

;; The render loop — runs at 60/120fps
;; Only re-renders what watches say changed
;; No tree diffing — watches are the change notification
```

#### What We Take from Flutter

We don't rebuild everything. We reuse Flutter's/Dart's low-level:
- `dart:ui` — the Scene, Picture, Canvas, Paint API
- Impeller — the rendering backend (Metal/Vulkan)
- Text layout — Paragraph, TextStyle
- Image decoding — dart:ui Image
- Platform channels — for native integrations

What we replace:
- Widget tree → Donjure s-expression data
- Element tree → not needed (watches track changes)
- RenderObject tree → Donjure layout engine (pure functions)
- BuildContext → not needed (namespaces + atoms)
- setState → not needed (atoms + watches)
- InheritedWidget → not needed (namespaces)

#### Why This Matters

```
Flutter Widget rebuild on state change:
  1. setState() called
  2. Framework marks element dirty
  3. Next frame: rebuild widget tree from dirty element down
  4. Diff old widgets vs new widgets
  5. Update/create/destroy elements
  6. Layout changed render objects
  7. Paint changed render objects
  
  Cost: proportional to widget tree depth below dirty element.
  For a list with 100 items: rebuilds all 100 item widgets
  even if only 1 item changed.

Donjure/render on atom change:
  1. swap! updates atom (persistent data, O(log32 n))
  2. Watches fire for EXACTLY the changed atom
  3. Watch tells render: "item 47 changed"
  4. Re-layout item 47 only
  5. Re-paint item 47 only
  
  Cost: O(1) regardless of list size.
  Changed 1 item in a 10,000 item list?
  Re-render exactly 1 item.
```

#### Compatibility

donjure/flonj (Phase 9) uses Flutter widgets and works TODAY.
donjure/render (Phase 29) replaces the rendering backend for
maximum performance. The Donjure API stays the same — only the
backend changes. Apps written for flonj should work on render
with minimal changes.

```
Phase 9:   (ui/text "Hello")  → Flutter Text widget → Impeller
Phase 29:  (r/text "Hello")   → Donjure paint cmd → Impeller (direct)
Same s-expression API. Different backend. 2-10x faster for complex UIs.
```

#### Gate: Simple UI renders correctly via Impeller without Flutter
widgets, layout matches Flutter layout for common cases, scrolling
list renders only visible items, 120fps on Apple Silicon.

---

### Phase 30: donjure/scene2d — 2D Scene Graph & Game Engine (Week 46)

A 2D scene graph for games, simulations, creative coding, and
Bret-Victor-style interactive explorations. Built on donjure/render
(Impeller direct) with defshader for effects and defcompute for
physics.

```clojure
(ns my.game
  (:require [donjure.scene2d :as s2d]))

;; Scene graph — persistent data, immutable nodes
(def world (atom
  (s2d/scene {:width 800 :height 600}
    (s2d/layer :background
      (s2d/sprite :sky {:texture "sky.png" :fill true}))
    (s2d/layer :entities
      (s2d/group :player
        (s2d/sprite :body {:texture "hero.png" :x 100 :y 300})
        (s2d/collider :hitbox {:shape :rect :w 32 :h 48}))
      (s2d/group :enemies
        (for [i (range 10)]
          (s2d/sprite (keyword (str "enemy-" i))
            {:texture "enemy.png"
             :x (* i 80) :y 100
             :collider {:shape :circle :r 16}}))))
    (s2d/layer :ui
      (s2d/text :score {:text "Score: 0" :x 10 :y 10 :size 24})))))

;; Transform nodes — returns new scene (persistent!)
(swap! world s2d/transform :player
  {:x 150 :y 280 :rotation 0.1})
;; Old scene still exists. Structural sharing.

;; Physics (via defcompute on GPU for many bodies)
(s2d/add-physics world
  {:gravity [0 9.81]
   :collision-pairs [[:player :enemies] [:enemies :walls]]
   :on-collision (fn [a b contact]
                   (cond
                     (= (:tag a) :player) (effect :game/damage {:amount 1})
                     :else nil))})

;; Camera
(s2d/camera world
  {:follow :player
   :zoom 2.0
   :bounds {:min [0 0] :max [3200 600]}
   :smoothing 0.1})

;; Particle system (GPU-accelerated via defcompute)
(s2d/particles :explosion
  {:count 200
   :emitter {:shape :point :position [400 300]}
   :velocity {:min [-100 -200] :max [100 -50]}
   :lifetime [0.5 1.5]
   :color {:start [1 0.8 0 1] :end [1 0 0 0]}
   :shader :glow})          ;; uses defshader for rendering

;; Tilemap
(s2d/tilemap :level
  {:tileset "tiles.png"
   :tile-size 16
   :data [[1 1 1 1 1]
          [1 0 0 0 1]
          [1 0 0 0 1]
          [1 1 1 1 1]]
   :collision-layer [1]})   ;; tile 1 = solid

;; Spatial index (Quadtree, persistent data structure)
(s2d/query-region world {:x 100 :y 100 :w 200 :h 200})
;; → all entities in that rectangle, O(log n)

;; Game loop — fixed timestep + interpolation
(s2d/run-loop world
  {:update-hz 60
   :render-hz 120
   :update (fn [scene dt]
             (-> scene
                 (s2d/step-physics dt)
                 (s2d/update-ai dt)
                 (s2d/check-collisions)))
   :render (fn [scene interp]
             ;; Impeller direct rendering
             ;; Only changed nodes repainted (watches!)
             )})
```

Everything is persistent data. The scene graph is an atom.
`swap!` returns a new scene. Old scenes exist for time-travel.
Provenance tracks which game event caused which state change.
The LLM can generate game logic in s-expressions.

Bret Victor mode: scrub the time-travel slider and watch the
game replay. Pause, change a physics constant, resume. See
the butterfly effect of every parameter change.

#### Gate: Sprites render via Impeller, collision detection works,
particles render via defcompute, 120fps with 1000 sprites.

---

### Phase 31: donjure/scene3d — 3D Scene Graph (Week 48, experimental)

3D rendering via Impeller's Metal/Vulkan backend. Not a game engine
competitor — a creative-coding and data-visualization 3D layer.

```clojure
(ns my.viz
  (:require [donjure.scene3d :as s3d]))

;; Scene
(def scene (atom
  (s3d/scene
    (s3d/camera :main
      {:position [0 5 10] :look-at [0 0 0] :fov 60})
    (s3d/light :sun
      {:type :directional :direction [1 -1 -1] :color [1 1 0.9]})
    (s3d/mesh :floor
      {:geometry (s3d/plane 20 20)
       :material {:color [0.3 0.3 0.3]}})
    (s3d/group :data-points
      (for [{:keys [x y z color]} @data-points]
        (s3d/mesh (keyword (str "p-" x "-" y))
          {:geometry (s3d/sphere 0.1)
           :position [x y z]
           :material {:color color
                      :shader :glow}}))))))  ;; defshader!

;; Orbit camera control
(s3d/orbit-controls :main
  {:target [0 0 0]
   :min-distance 5
   :max-distance 50
   :on-change #(swap! scene s3d/set-camera %)})

;; 3D data visualization — thousands of points, GPU-rendered
(s3d/instanced-mesh :scatter
  {:geometry (s3d/sphere 0.05)
   :instances @embeddings-3d   ;; 100k points via instancing
   :color-fn :cluster})        ;; color by cluster label

;; Custom vertex + fragment shaders
(defshader point-cloud-vert
  {:uniforms [mvp :mat4 point-size :float]}
  :vertex
  (fn [position :vec3]
    {:gl-position (* mvp (vec4 position 1.0))
     :gl-point-size point-size}))

(defshader point-cloud-frag
  {:uniforms [color :vec4]}
  :fragment
  (fn []
    (let [d (distance (gl-point-coord) (vec2 0.5 0.5))]
      (if (> d 0.5)
        :discard
        (* color (- 1.0 (* d 2.0)))))))
```

Use cases: 3D data visualization (embedding spaces, network graphs),
creative coding, architectural prototypes, educational simulations.
Not AAA games — for that, use Unity/Unreal.

#### Gate: Basic 3D meshes render via Impeller, camera controls work,
instanced rendering handles 100k points at 60fps.

---

### Phase 32: Unified Vision (Ongoing)

Everything connects. Bret Victor's dream, fully realized:

```
Donjure s-expression
  → Knowledge Graph (implicit memory, relationships)
  → Effect System (testable without side effects)
  → Content-Addressable (hash, dedup, diff)
  → Git Object Store (persistent, versioned, shareable)
  → Persistent Indexes (query, search, similarity — versioned!)
  → Provenance (trace every value to its origin)
  → Snapshots (branch, evolve, rollback)
  → LLM generates + evolves code
  → Agents collaborate via specs
  → GPU accelerates via defshader/defcompute
  → ML inference + training on Apple Silicon
  → 2D scene graph (games, simulations, creative coding)
  → 3D scene graph (data viz, embedding spaces)
  → Render directly to Impeller (no Flutter overhead)
  → Transducers as universal computation primitive
  → Fabric distributes across any substrate
  → All versioned in Git — code, state, indexes, scenes
  → All queryable — range, text, vector similarity
  → All traceable — provenance from pixel to LLM call
  → Time-travel through everything
  → The Homunculus

The four separations make it substrate-independent:
  Transducer:    transformation ≠ transport
  Effect:        intent ≠ execution
  Hash:          value ≠ location
  Persistent:    identity ≠ state

Same code: local, distributed, quantum-verified, self-modifying.
See Donjure-Fabric.md.
```

This is how Homunculus uses Donjure for self-evolving apps:

```
┌─────────────────────────────────────────────────────┐
│                    Homunculus                         │
│                                                      │
│  ┌──────────┐     ┌──────────────┐     ┌─────────┐  │
│  │   LLM    │────→│   Donjure    │────→│   UI    │  │
│  │ (Claude) │     │   Engine     │     │(Flutter)│  │
│  │          │←────│              │←────│         │  │
│  └──────────┘     └──────────────┘     └─────────┘  │
│       │                  │                   │       │
│       │           ┌──────────────┐           │       │
│       │           │  Snapshot    │           │       │
│       │           │  Store       │           │       │
│       │           │              │           │       │
│       │           │  Git / SQLite│           │       │
│       │           └──────────────┘           │       │
│       │                  │                   │       │
│       ▼                  ▼                   ▼       │
│  ┌──────────────────────────────────────────────┐   │
│  │              Evolution Loop                   │   │
│  │                                               │   │
│  │  1. Snapshot current state                    │   │
│  │  2. LLM generates/modifies code              │   │
│  │  3. Engine evals with budget                  │   │
│  │  4. Error? → restore snapshot, retry          │   │
│  │  5. Success? → score (LLM/user/automated)     │   │
│  │  6. Good? → commit snapshot to store          │   │
│  │  7. Repeat                                    │   │
│  │                                               │   │
│  │  Parallel: branch → evolve → score → merge    │   │
│  │  User: show N variants → user picks → commit  │   │
│  │  Auto: git bisect for regressions             │   │
│  └──────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────┘
```

### The Git Model

```
main ← committed, working snapshots
  │
  ├── evolve/login-v1   ← LLM attempt 1
  ├── evolve/login-v2   ← LLM attempt 2
  ├── evolve/login-v3   ← LLM attempt 3
  │
  └── main ← best version merged back

Each "commit" is a Donjure snapshot in EDN format.
Each snapshot is deterministic: restore → identical state.
`git diff` shows what changed in human-readable EDN.
`git bisect` finds which evolution step broke something.
`git log` is the evolution history of the app.
```

### Scoring

How do you pick the "best" variant?

```clojure
;; Automated scoring
(defn score-variant [snapshot]
  (let [engine (donjure/from-snapshot snapshot)]
    (+ (if (engine/eval '(try (render-home) true (catch Exception e false)))
         50 0)                           ;; renders without error: 50 points
       (if (< (engine/eval-time '(render-home)) 100)
         20 0)                           ;; renders in <100ms: 20 points
       (if (engine/eval '(every? some? (map :name @users)))
         15 0)                           ;; data integrity: 15 points
       (count (engine/eval '(env/defs))) ;; complexity penalty
    )))

;; LLM scoring (ask Claude to evaluate)
;; "Here are 3 variants of the login screen.
;;  Rate each 1-10 on: visual clarity, UX, code quality."

;; User scoring
;; Show all variants live, user taps the one they like.
```

---

## Test-Driven Development

Every feature follows:

```
1. Write test → MUST FAIL (red)
2. Implement minimum → MUST PASS (green)
3. Run ALL previous tests → MUST STILL PASS
4. Refactor → re-run all
```

### Conformance

Clone jank's compliance suite as reference:
```bash
git clone https://github.com/jank-lang/clojure-test-suite test/conformance-reference/
```

Target: >80% of applicable jank tests passing.

### Test Structure

```
test/
├── donjure/
│   ├── phase1/          # reader, types
│   ├── phase2/          # special forms, core functions
│   ├── phase3/          # persistent data structures
│   ├── phase4/          # transducers
│   ├── phase5/          # destructuring, protocols, multimethods
│   ├── phase6/          # namespaces, errors, regex
│   ├── phase7/          # LLM-native: snapshots, introspect, budget
│   ├── phase8/          # stdlib
│   ├── phase9/          # donjure/flonj + defshader
│   ├── phase10/         # donjure/shelf
│   ├── phase11/         # donjure/model (PersistentModel, LoRA mgmt)
│   ├── phase12/         # defcompute (GPU compute)
│   ├── phase13/         # donjure/ml inference
│   ├── phase14/         # donjure/ml full (tensors, autograd, LoRA)
│   ├── phase15/         # donjure/spec (schemas, generative testing)
│   ├── phase16/         # donjure/data (embedded Datalog)
│   ├── phase17/         # donjure/agent (multi-agent orchestration)
│   ├── phase18/         # time-travel debugger
│   ├── phase19/         # donjure/anim (declarative animations)
│   ├── phase20/         # donjure/audio (sound synthesis)
│   ├── phase21/         # donjure/viz (data visualization)
│   ├── phase22/         # natural language shell
│   ├── phase23/         # self-modifying inspector
│   ├── phase24/         # multi-user evolution / A/B testing
│   ├── phase25/         # marketplace (share evolved apps)
│   ├── phase26/         # donjure/native (AOT compilation)
│   ├── phase27/         # donjure/collab (CRDT real-time editing)
│   ├── phase28/         # live REPL in app
│   ├── phase29/         # donjure/render (custom Impeller rendering)
│   ├── phase30/         # donjure/scene2d (2D scene graph, physics)
│   └── phase31/         # donjure/scene3d (3D scene graph, instancing)
├── conformance/         # adapted from jank
├── evolution/           # snapshot round-trip, parallel evolution
│   ├── code_evolution/  # Donjure env branching, scoring
│   └── model_evolution/ # LoRA stacking, burn detection, consolidation
├── shader/              # defshader compilation tests (s-expr → GLSL)
├── benchmark/           # performance regression
│   ├── persistent/      # data structure benchmarks
│   ├── transducer/      # pipeline benchmarks
│   └── gpu/             # defcompute vs CPU comparison
└── integration/         # full LLM loop, multi-agent, end-to-end
```

### Running

```bash
dart test                           # everything
dart test test/donjure/phase7/      # specific phase
dart test test/evolution/           # evolution tests
dart test test/conformance/         # jank compliance
dart run test/benchmark/run.dart    # performance
```

---

## Success Criteria

### Core Language (Phases 1-8)
1. `dart test` — ALL green
2. Snapshot round-trip: snapshot → EDN → restore → snapshot → EDN = identical
3. jank conformance: >80% of applicable tests
4. Benchmarks: persistent ops within 3x of Dart native
5. Transducer early termination: `(into [] (comp (filter p) (take 10)) big-coll)` examines only ~25 elements
6. Git persistence: zero-loss (WAL), cold start <50ms, swap! sync <100µs total
7. Store queries: persistent sorted-map range <10µs, inverted index <100µs, HNSW <5ms. No SQLite.
8. Knowledge graph: graph/impact and graph/context return correct results
9. Effect system: same code runs in production/test/replay mode
10. Structured docs: `(doc fn)` returns auto-derived map (calls, reads, pure, provenance)
11. Gradual specs: instrumented fns reject invalid input with descriptive error maps
12. Provenance: trace any value back to its origin LLM call

### Platform Layer (Phases 9-14)
6. Self-healing: LLM error → rollback → fix → success in ≤3 retries
7. Parallel evolution: 5 variants scored and selected in <2.1MB total memory
8. Model evolution: PersistentModel train/consolidate/snapshot/restore round-trips
9. Burn detection: overtrained LoRA (general score <80%) triggers automatic rollback
10. Co-evolution snapshot: Donjure env + model state committed and restored together
11. defshader: s-expression compiles to valid GLSL, renders correctly via FragmentProgram
12. defcompute: GPU compute matches CPU results, >10x speedup on >10k elements
13. donjure/ml: tensors correct against NumPy, autograd correct, LoRA converges on toy task

### Intelligence Layer (Phases 15-17)
14. donjure/spec: schemas validate, generative tests find injected bugs, instrumented fns reject bad input
15. donjure/data: Datalog queries correct, transactions produce immutable dbs, history queries work
16. donjure/agent: multi-agent pipeline completes, specs enforce inter-agent contracts, rollback on failure

### Experience Layer (Phases 18-28)
17. Time-travel: timeline shows snapshots, bisect finds regressions
18. Natural language: simple commands execute, context maintained across turns
19. Self-inspector: diagnoses injected bugs, auto-fixes simple issues, rollback on failed fix
20. Marketplace: snapshots serialize across projects, fork creates independent copy
21. donjure/native: compiled Dart output identical to interpreted, within 1.5x hand-written Dart perf
22. donjure/collab: two engines sync via CRDTs, concurrent edits merge correctly

23. This runs correctly:

```clojure
(ns my.app
  (:require [donjure.string :as str]
            [donjure.flonj :as ui]))

(def users (atom []))

(swap! users conj {:name "alice" :age 30 :active true})
(swap! users conj {:name "bob" :age 25 :active false})

(defn process-users [users]
  (into []
    (comp (filter :active)
          (map #(assoc % :name (str/upper-case (:name %)))))
    users))

(defn user-screen []
  (ui/screen {:title "Users"}
    (ui/list :items (process-users @users)
      (fn [{:keys [name age]}]
        (ui/card
          (ui/text name :style :bold)
          (ui/text (str age " years")))))))

;; Snapshot, evolve, restore
(def snap (env/snapshot))
(swap! users conj {:name "charlie" :age 35 :active true})
(env/restore snap)
(count @users) ;; → 2, not 3. Charlie was never born.

;; Immutability
(def v1 [1 2 3])
(def v2 (conj v1 4))
(= v1 [1 2 3])   ;; true
(= v2 [1 2 3 4]) ;; true
```
