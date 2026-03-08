# Donjure LLM: Persistent Data Principles for Language Models

## The Core Insight

Clojure's persistent data structures and LLM weight management solve
the same problem with the same solution — they just don't know it yet.

A PersistentVector is an immutable tree where updates copy only the
path from root to the changed leaf. Everything else is shared.
A LoRA adapter is an immutable base model where fine-tuning creates
only a small delta. Everything else is shared.

These are not analogies. They are the same data structure pattern
applied at different scales.

```
PersistentVector                    LLM Weights
─────────────────                   ─────────────
Root: [1,2,3,...,1M]                Base Model: 70B parameters
      │                                   │
      ├─ conj 5                           ├─ LoRA "coding" (rank 16)
      │  → new trie, 99.99%              │  → new weights, 99.97%
      │    shared with root              │    shared with base
      │                                   │
      ├─ assoc idx=3 99                   ├─ LoRA "medical" (rank 32)
      │  → new trie, 99.99%              │  → new weights, 99.95%
      │    shared with root              │    shared with base
      │                                   │
      └─ conj → assoc                    └─ LoRA:coding → LoRA:flutter
         doubly derived                      stacked, doubly derived
         shares nodes with BOTH              shares base with BOTH
```

---

## The Operation Mapping

Every Clojure persistent data operation has an exact equivalent in
LLM weight management:

| Clojure Operation | LLM Equivalent | What Happens |
|-------------------|----------------|--------------|
| `(def base model)` | Pretrained model | Immutable root, never changes |
| `(conj base :coding)` | Train LoRA:coding | New version, base unchanged |
| `(assoc v :flutter lora)` | Stack LoRA:flutter | Shares base + coding, only flutter-delta is new |
| `(persistent! (transient v))` | Merge LoRAs into base | "Bake in" adapters, faster inference, no stack overhead |
| `(transient persistent)` | Extract trainable layers | Prepare for new training |
| `(snapshot model-env)` | Serialize: base-ref + LoRA stack | Tiny — just pointers + small matrices |
| `(restore snapshot)` | Load base + apply LoRA stack | Instant model switch |
| `(diff v1 v2)` | Compare LoRA deltas | Which layers changed? By how much? |
| `(merge-with + m1 m2)` | TIES/DARE model merging | Combine capabilities, resolve conflicts |
| `(into base xf data)` | Transducer training pipeline | Filter data → augment → budget → produce LoRA |
| `(deref atom)` | Inference on current model | Read the current state |
| `(swap! atom f)` | Apply new LoRA to serving model | Atomic update to live model |

---

## The Persistent Model Tree

```
                    Base Model (immutable "root")
                    ════════════════════════════
                    70B params, frozen after pretraining
                    │
          ┌─────────┼─────────────┐
          │         │             │
     LoRA:code   LoRA:medical  LoRA:german
     rank 16     rank 32       rank 16
     0.03% new   0.06% new     0.03% new
          │
     ┌────┼────┐
     │         │
  LoRA:flutter LoRA:rust
  rank 8       rank 8
  0.015% new   0.015% new
     │
  LoRA:donjure
  rank 4
  0.008% new
```

Inference on the "donjure" node:
```
W = W_base + ΔW_code + ΔW_flutter + ΔW_donjure
    ↑ shared   ↑ shared    ↑ shared    ↑ only here
    with ALL   with flutter with donjure
               and rust
```

This is a trie of capabilities. Each node shares everything with its
parents and siblings. The donjure LoRA carries the combined knowledge
of base + code + flutter + donjure, but only stores its own delta.

---

## Burning Prevention: The Immutability Advantage

### The Problem

"Burning" is when a LoRA overwrites the fine balances in the base
model, destroying general capability:

```
Base: "Explain quantum physics" → good answer
+ LoRA:donjure (overtrained):
  "Explain quantum physics" → "(defn quantum [state] (superposition state))"

The model forgot how to speak human.
Everything becomes Donjure code. That is "burned."
```

### Three Types of Burning

1. **Catastrophic Forgetting** — single LoRA too strong
   - LoRA rank too high or training too long
   - Delta overwhelms base weights
   - Model can only do the specialized task

2. **Interference** — multiple LoRAs collide
   - Two LoRAs modify the same layers in opposite directions
   - Like two `assoc` on the same key
   - Result is neither, just noise

3. **Rank Saturation** — stack too deep
   - `W = W_base + ΔW1 + ΔW2 + ΔW3 + ΔW4 + ΔW5`
   - Each ΔW is small, but the sum can be large
   - Deltas dominate the base, base becomes irrelevant
   - Like a PersistentVector where every node was replaced:
     no sharing benefit left

### Why It Happens (In Persistent Data Terms)

```
Base Model Layer (simplified):

Slot:  [general] [reasoning] [coding] [language] [creativity]
Value:    0.7        0.8        0.5       0.9        0.6

After LoRA:donjure (rank 16, moderate):

Slot:  [general] [reasoning] [coding] [language] [creativity]
Value:    0.7        0.8       0.5+0.3    0.9        0.6
                               ═════
                               Delta only here. Rest untouched.

After LoRA:donjure (rank 64, overtrained):

Slot:  [general] [reasoning] [coding]  [language] [creativity]
Value:   0.7-0.2    0.8-0.3   0.5+0.8   0.9-0.4    0.6-0.1
         ═══════    ═══════   ═════════  ═══════    ═══════
         Everything shifted! General knowledge destroyed.
```

Low rank means "we change few dimensions." But when rank is too high
or training is too long, we change too many dimensions too much.

### Solutions — Persistent Data Principles as Tools

#### 1. Budget per LoRA (rank as "max-depth")

```dart
final lora = await train(
  base: currentModel,
  data: donjureExamples,
  budget: TrainingBudget(
    maxRank: 8,              // low rank = small delta
    maxEpochs: 3,            // prevent overfitting
    maxDeltaNorm: 0.5,       // cap total magnitude of changes
    validationSet: heldOut,  // stop when validation loss increases
  ),
);
```

`maxDeltaNorm` is a cap on how much the weights can change in total.
Like a budget for `assoc` — "you may change at most N nodes."

#### 2. Snapshot-Based Validation (rollback on burn)

```dart
final base = model.snapshot();

final candidate = await model.train(data, rank: 16);

final generalScore = await benchmark(candidate, generalTestSuite);
final specialScore = await benchmark(candidate, donjureTestSuite);

if (generalScore < 0.8 * baselineGeneral) {
  // BURNED! Rollback.
  model.restore(base);
  // Retry with lower rank
  final safer = await model.train(data, rank: 4);
} else {
  model.commit(candidate, 'LoRA:donjure passed validation');
}
```

Exactly the Homunculus self-healing loop, but for model training
instead of code generation. Snapshot → try → validate → rollback if burned.

#### 3. Consolidation (persistent!/transient! analog)

```
Problem: 5 stacked LoRAs = interference risk

Solution: (persistent! (transient stack))

Stack getting deep:
  v1: Base + LoRA:code + LoRA:flutter + LoRA:donjure
                      ↓ consolidate()
  v2: Base' (code+flutter+donjure baked in)
                      ↓ new training
  v3: Base' + LoRA:app-specific (rank 4, light, no burning)
```

A trie with depth 20 is slower than one with depth 3. Periodically
you "rebalance" — repack everything into a new, shallow trie.
That is `consolidate()`.

#### 4. TIES-Merging as merge-with

```clojure
;; Clojure:
(merge-with + {:a 1 :b 2} {:a 3 :c 4})
;; → {:a 4 :b 2 :c 4}
;; Conflicts resolved by + (addition)

;; Model-Merging with TIES:
;; 1. Trim: delete small deltas (noise)
;; 2. Elect Sign: when LoRAs conflict on direction,
;;    majority vote wins
;; 3. Merge: add the cleaned deltas
```

TIES-Merging solves the interference problem. When LoRA:A pushes a
weight up and LoRA:B pushes the same weight down, TIES picks the
direction supported by more evidence.

#### 5. Evolution with Burn Detection

```dart
class ModelEvolution {
  final PersistentModel current;
  final List<Benchmark> burnTests;

  Future<PersistentModel> evolve(Dataset newData) async {
    final snap = current.snapshot();

    // Try multiple ranks in parallel
    final candidates = await Future.wait([
      current.train(newData, rank: 4),
      current.train(newData, rank: 8),
      current.train(newData, rank: 16),
    ]);

    // Score each: specialization vs burn damage
    final scored = await Future.wait(candidates.map((c) async {
      final special = await benchmark(c, specializedTests);
      final general = await benchmark(c, burnTests);
      final burnRatio = general / baselineGeneral;

      return ScoredModel(
        model: c,
        specialization: special,
        burnRatio: burnRatio,
        isBurned: burnRatio < 0.8,
      );
    }));

    final safe = scored.where((s) => !s.isBurned).toList();

    if (safe.isEmpty) {
      // ALL burned! Data might be toxic. Rollback.
      return current;
    }

    final best = safe.reduce((a, b) =>
      a.specialization > b.specialization ? a : b);

    // Consolidate if stack getting deep
    if (best.model.adapterStack.length > 3) {
      return best.model.consolidate();
    }

    return best.model;
  }
}
```

#### Summary: Clojure Principles as Burning Prevention

| Clojure Principle | Burning Prevention |
|-------------------|-------------------|
| Immutability | Base model never changes — you can always go back |
| Structural Sharing | LoRA shares 99.97% with base — small delta = less burn risk |
| Snapshot/Restore | Burned? Restore previous model — instant rollback |
| Transient/Persistent | Consolidate periodically — keep stack shallow |
| Validators | Burn-tests before commit — never merge a burned model |
| Branching | Try multiple ranks in parallel — pick safest |
| merge-with | TIES/DARE merging — resolve conflicts intelligently |

A burned model is not a disaster. It is a failed `conj` that never
gets committed.

The real risk is **creeping burn across many consolidations** — where
each step looks okay but the sum slowly corners the model. That is why
the "general capability benchmark" runs at every commit. It is the
invariant test: `(assert (> general-score 0.8))` after every `conj`.

---

## The Recursive Self-Improvement Loop

```
1. Homunculus generates Donjure code
2. Donjure code executes, user interacts
3. User interactions become training data
4. Training data → new LoRA → better model
5. Better model → better Donjure code → step 1

The model improves the software.
The software collects data that improves the model.
Ad infinitum.
```

Both loops are versioned:

```
┌──────────────────────────────────────────────────────┐
│                 Homunculus Snapshot                    │
│                                                       │
│  ┌─────────────────┐    ┌──────────────────────────┐  │
│  │  Donjure Env    │    │  Model State             │  │
│  │                 │    │                          │  │
│  │  Namespaces     │    │  base: "llama-70b"       │  │
│  │  Atoms          │    │  stack: [                │  │
│  │  Functions      │    │    LoRA:code  (rank 16)  │  │
│  │  UI State       │    │    LoRA:flutter (rank 8) │  │
│  │                 │    │    LoRA:donjure (rank 4)  │  │
│  └─────────────────┘    └──────────────────────────┘  │
│                                                       │
│  Serialized: ~50KB          Serialized: ~200MB        │
│  (EDN)                      (base-ref + LoRA files)   │
│                                                       │
│  Together in Git:                                     │
│  commit abc123: "v47: login screen + donjure LoRA"    │
└──────────────────────────────────────────────────────┘
```

The Donjure environment and the model evolve together.
Rolling back restores BOTH the code AND the model capabilities.
Branching forks BOTH. Merging combines BOTH.

---

## What Transducers Do for LLMs Today

Transducers are not for matrix multiplication. GPUs do that.
Transducers are for everything AROUND the matrix multiplication.

### 1. Zero Intermediate Allocations

```clojure
;; Without transducers — 3 intermediate lists, 3 passes
(->> users
     (filter :active)      ;; allocates list (1000 → 400)
     (map :name)           ;; allocates list (400)
     (take 10))            ;; allocates list (10)
;; 3 allocations, 1410 elements allocated, 1400 immediately garbage

;; With transducers — 0 intermediate lists, 1 pass
(into []
  (comp (filter :active)   ;; no intermediate
        (map :name)        ;; no intermediate
        (take 10))         ;; STOPS after 10, REST NEVER TOUCHED
  users)
;; 1 allocation (result), ~25 elements examined, stops early
;; Not 3x faster. 40x less work.
```

On a phone with Flutter where every frame has 16ms, this is the
difference between smooth and jank.

### 2. LLM Response Streaming

The LLM sends Donjure code token by token. Transducers process
DURING streaming:

```clojure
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

Without transducers: wait for LLM to finish → parse all → filter →
eval → render. User sees nothing until everything is done.

With transducers: each expression renders immediately. UI builds up
while the LLM is still generating. On error, pipeline stops instantly.

Because UI elements are data (maps) and the theme/responsive/accessibility
system is also a transducer pipeline (see Donjure-Graphics.md), the LLM
stream flows directly into the visual pipeline:

```
LLM tokens → parse → eval → UI data → theme xf → responsive xf → render
             ^^^^^^^^^^^^   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
             already here   same pipeline that handles user interactions
```

One unified data flow. Streaming, theming, responsive, accessibility —
all transducer composition. No special cases.

### 3. Training Data Pipeline

```clojure
;; Preparing training data for a new LoRA
;; On Apple Silicon: this can run locally (unified memory, Metal MPS)
;; On mobile/server: data prepared locally, training on server
(def training-examples
  (into []
    (comp
      (filter #(> (:quality-score %) 0.8))   ;; only quality data
      (map normalize-example)                  ;; clean/format
      (remove #(contains? seen-hashes          ;; deduplicate
                 (hash-example %)))
      (map augment-example)                    ;; data augmentation
      (take 10000))                            ;; budget: max 10k examples
    raw-interaction-logs))

;; Pipeline processes millions of logs,
;; stops at 10000 quality examples.
;; Zero intermediate collections.
```

### 4. Snapshot Diffing

```clojure
(defn snapshot-diff [snap-a snap-b]
  (transduce
    (comp
      (map (fn [k] {:key k
                    :a (get-in snap-a [:defs k])
                    :b (get-in snap-b [:defs k])}))
      (remove #(= (:a %) (:b %)))
      (map (fn [{:keys [key a b]}]
             (cond
               (nil? a) {:type :added   :key key}
               (nil? b) {:type :removed :key key}
               :else    {:type :changed :key key}))))
    conj []
    (union (keys (:defs snap-a)) (keys (:defs snap-b)))))
```

### 5. Parallel Evolution Scoring

```clojure
;; Score 5 variants, pick best, stop early if perfect score found
(transduce
  (comp
    (map (fn [snap]
           {:snapshot snap
            :score (score-variant snap)}))
    (filter #(not (:burned? %)))
    (take-while #(< (:score %) 0.99)))  ;; stop if near-perfect
  best-score-reducer
  initial-best
  variant-snapshots)
```

---

## What Persistent Data Gives Us Today

Beyond transducers, Donjure's persistent data structures provide
concrete, measurable advantages:

### Free Undo History

```dart
// Dart: 10 undo steps = 10 deep copies in memory
class FormState {
  Map<String, dynamic> data;
  List<Map<String, dynamic>> undoStack = [];
  void update(String key, dynamic value) {
    undoStack.add(Map.from(data));  // DEEP COPY — O(n)
    data[key] = value;
  }
}

// Donjure: 10 undo steps = 10 pointers to shared structure
// Each version shares 99.9% with all others
// Rollback = point to old version. O(1).
```

### Efficient Branching

```
Dart:   5 variants = 5 complete copies of environment
        Environment: 500 defs, 20 atoms, UI state = ~2MB each
        5 copies: 10MB + GC pressure

Donjure: 5 variants = 5 versions sharing 99% structure
         Base: ~2MB
         Each variant: ~20KB delta
         5 variants: ~2.1MB total
```

This makes parallel evolution practical on a phone with 4GB RAM.

### Free Thread Safety

Persistent data is immutable. Dart isolates can share snapshots
without any synchronization overhead. No mutex, no lock, no race.

```dart
final results = await Future.wait(
  variants.map((code) => Isolate.run(() {
    final engine = DonjureEngine.fromSnapshot(baseSnap);
    engine.eval(code);
    return engine.snapshot();
    // Safe! Snapshot is immutable. No shared mutable state.
  }))
);
```

### Fast Map Lookups via Interned Keywords

Keywords in Donjure are interned — exactly ONE `:name` object exists.
Map lookup is pointer comparison, not string hashing. ~3-5x faster
for the thousands of map lookups per frame in a Flutter app.

---

## The Hardware Vision

### Transducers as Dataflow Graphs

A transducer pipeline IS a dataflow graph:

```clojure
(comp (map f) (filter g) (take n))

       ┌───┐    ┌───┐    ┌───┐
  ──→  │ f │ ─→ │ g │ ─→ │ n │ ──→
       └───┘    └───┘    └───┘

Each node is independent. Data flows through.
This maps directly to hardware pipeline stages.
```

### Two Abstraction Levels

```
Macro level:  (comp (map attention) (map ffn) (map normalize))
              → Transducer: how stages compose
              → This is what Donjure describes

Micro level:  attention = matmul(Q, K^T) / √d
              → Tensor hardware: massively parallel
              → This is what GPU/TPU/photonic chips execute
```

Donjure defines the macro. Silicon implements the micro.

### LLM Forward Pass as Transducer Pipeline

```clojure
(def transformer-layer
  (comp
    (map multi-head-attention)
    (map feed-forward-network)
    (map layer-normalize)))

(def full-model
  (comp
    (map embed-tokens)
    (apply comp (repeat 80 transformer-layer))
    (map final-projection)
    (map softmax)))

;; LoRA injection = modified pipeline composition
(def lora-layer
  (comp
    (map attention)
    (map (fn [x] (+ (ffn x) (lora-delta x))))  ;; LoRA injected
    (map normalize)))
```

The base operations are massively parallel tensor ops.
The COMPOSITION of these ops is a transducer pipeline.
Base ops shared, only the comp structure differs per LoRA.

### Today's Hardware Already Does This

Google's TPU is a systolic array where data flows through a pipeline
of multiply-accumulate units. That IS a transducer in silicon:

```
TPU Systolic Array:

  A[0] → [MAC] → [MAC] → [MAC] →
           ↓        ↓        ↓
  A[1] → [MAC] → [MAC] → [MAC] →
           ↓        ↓        ↓
  A[2] → [MAC] → [MAC] → [MAC] →
           B[0]     B[1]     B[2]

Data flows through. No fetch-decode-execute.
```

### LoRA as Hardware Multiplexer

```
┌──────────┐     ┌──────────┐
│ Attention │──→──│   FFN    │──→──  ...
└──────────┘     └────┬─────┘
                      │
                 ┌────┴─────┐
                 │ LoRA MUX │  ← Select: LoRA A / B / none
                 │ A×B delta│     One bit flip, no reconfiguration
                 └──────────┘
```

The base pipeline is hardwired. At certain points, a multiplexer
optionally adds a LoRA delta. LoRA on/off = one bit.

### Tomorrow: Photonic Computing

Optical matrix multiplication — light propagates through a programmed
medium and interference performs the multiply:

```
Photonic Matmul:

  Light beam A[i] → ┌──────────────┐ → Detector C[i,j]
                     │ Programmed    │
  Light beam B[j] → │ Interference  │
                     │ Medium        │
                     └──────────────┘

  Multiplication = interference (speed of light)
  Addition = superposition (speed of light)
```

Two photonic chips "plugged in next to each other":
- Optical fiber connects output of chip A to input of chip B
- No electrical overhead
- Pipeline connection = one fiber jumper
- The "co-local port" for composing capabilities

### The Abstraction Stack

```
Layer                    What                              Status
═════════════════════    ═══════════════════════════════    ═════════
Donjure Core             S-Expressions, Transducers,       Building it
                         Persistent Data

Donjure → GPU            Pipeline compiled to CUDA/Vulkan  Exists as
                         compute kernels                   concept (XLA)

Donjure → FPGA           S-Expression → Dataflow Graph     Exists
                         → FPGA bitstream                  (HLS compilers)

Donjure → ASIC           Fixed transformer pipeline        Google TPU,
                         as systolic array                 Cerebras WSE

Donjure → Photonic       Transducer stages as optical      Research
                         matrix units, connected by        (Lightmatter,
                         waveguides                        Luminous)

Donjure → ???            Particle beam, quantum,           5-20 years
                         neuromorphic
```

The s-expression is the right abstraction. `(comp (map f) (map g))`
is the same whether f and g run on CPU, GPU, FPGA, photonic chip,
or quantum computer. You change the implementation of the stages,
not the composition.

---

## The Homunculus Complete Picture

```
┌──────────────────────────────────────────────────────────────┐
│                         HOMUNCULUS                            │
│                                                              │
│  Donjure Language                                            │
│  ═══════════════                                             │
│  S-Expressions + Persistent Data + Transducers               │
│  Snapshots + Rollback + Introspection + Budgets              │
│           │                          │                       │
│           ▼                          ▼                       │
│  ┌─────────────────┐      ┌──────────────────────┐          │
│  │  Code Evolution  │      │  Model Evolution     │          │
│  │                 │      │                      │          │
│  │  LLM generates  │      │  User interactions   │          │
│  │  Donjure code   │      │  → training data     │          │
│  │  Snapshots in   │      │  → LoRA (conj)       │          │
│  │  Git (EDN)      │      │  → validate (burn?)  │          │
│  │  Branch/merge   │      │  → commit or rollback│          │
│  │                 │      │  → consolidate       │          │
│  │  ~50KB/snapshot │      │  Snapshots in Git    │          │
│  └────────┬────────┘      │  (base-ref + LoRAs)  │          │
│           │               │  ~200MB/snapshot     │          │
│           │               └──────────┬───────────┘          │
│           │                          │                       │
│           └──────────┬───────────────┘                       │
│                      │                                       │
│                      ▼                                       │
│           ┌──────────────────────┐                           │
│           │  Co-Evolution Loop   │                           │
│           │                      │                           │
│           │  Better model        │                           │
│           │  → better code       │                           │
│           │  → better UX         │                           │
│           │  → better data       │                           │
│           │  → better model      │                           │
│           │  → ...               │                           │
│           └──────────────────────┘                           │
│                                                              │
│  All versioned. All rollbackable. All branchable.            │
│  Immutable at every level.                                   │
└──────────────────────────────────────────────────────────────┘
```
