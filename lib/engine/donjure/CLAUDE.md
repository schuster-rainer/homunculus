# Donjure — Claude Code Implementation Guide

## What This Is

Donjure is an LLM-native language for Dart. Clojure-inspired, but designed
for a world where LLMs generate and evolve code at runtime. It has features
no Clojure dialect has: snapshots, rollback, introspection, execution budgets.

The persistent data principles extend beyond code — they apply to LLM
weight management too. LoRAs are `conj`, consolidation is `persistent!`,
merging is `merge-with`. See **Donjure-LLM.md** for the complete model
evolution architecture.

It lives inside an existing FlutterLisp project. The nukata engine at
`lib/engine/nukata/` stays untouched. Donjure lives at `lib/donjure/`.

## Project Context

Donjure starts as a copy of nukata and evolves from there.
The original nukata stays untouched forever.

```
lib/
├── engine/
│   ├── nukata/              # UNTOUCHED — 100% test coverage, never edit
│   │   ├── lisp.dart        # the source we COPY from
│   │   └── nukata_engine.dart
│   └── lisp_engine.dart     # interface both engines implement
├── donjure/                 # starts as nukata copy, evolves into Donjure
│   ├── engine.dart          # DonjureEngine — main API
│   ├── evaluator.dart       # COPIED from nukata/lisp.dart, then modified
│   ├── reader.dart          # EXTRACTED from evaluator, then extended
│   ├── types.dart           # Keyword, MultiFn, Atom, Snapshot
│   ├── environment.dart     # namespaces, symbol tables
│   ├── errors.dart          # ArityException, BudgetExceeded, etc.
│   ├── budget.dart          # execution limits
│   ├── snapshot.dart        # snapshot/restore/diff/serialize
│   ├── introspect.dart      # env/defs, env/state, env/history
│   ├── sandbox.dart         # allow/deny/readOnly
│   ├── persistent/          # data structures (ported from Clojure Java)
│   ├── prelude/             # .dj files (core, transducers, string, set, walk)
│   └── packages/
│       ├── flonj/           # Flutter reactive UI bindings
│       ├── shelf/           # HTTP server bindings
│       └── model/           # PersistentModel, LoRA management

test/
├── donjure/
│   ├── phase1/ through phase11/
├── conformance/             # jank clojure-test-suite adapted
├── evolution/               # snapshot round-trip, code + model evolution
└── benchmark/
```

## Critical Safety Rule: Two Separate Git Repos

```
SOURCE CODE:  ~/projects/homunculus/.git/       ← your code, GitHub
APP STATE:    ~/Library/.../homunculus/state/.git/  ← Donjure state, snapshots
```

Donjure's git persistence writes to the STATE repo ONLY.
NEVER to the source code repo. These are completely separate
`.git/` directories with separate histories and separate remotes.
Even if Donjure crashes or corrupts its state repo, your code is safe.

## Feature Activation

No feature flags. Namespaces are toggles. Not loaded = zero overhead.
Backend swapping = one namespace alias change. Organic concepts
(NL syntax, dreams, gravitation) controlled via `donjure/configure`.
Testing via git worktrees: parallel versions, scored, best merges.
See SPEC for details.

## Critical Rule: Test-Driven

**EVERY feature:**
1. Write test → MUST FAIL (red)
2. Implement minimum → MUST PASS (green)  
3. Run ALL previous phase tests → MUST STILL PASS
4. Existing nukata tests → MUST STILL PASS

```bash
dart test                              # ALL
dart test test/donjure/phaseN/         # current phase
dart test test/engine/nukata_engine_test.dart  # nukata untouched
```

## Phase Order

| Phase | Week | What | The Unique Part |
|-------|------|------|-----------------|
| 1 | 1 | Reader & types | `[]` `{}` `#{}` `:kw` `@` `#()` `#_` |
| 2 | 2 | Special forms & core functions | `defn` `let` `loop/recur` `->` atoms, 80+ fns |
| 3 | 3-4 | Persistent data structures | Port from Clojure Java. HAMT, structural sharing |
| **3b** | **4-5** | **donjure/git + donjure/store** | **Git persistence + query/index layer (B-tree, FTS5, HNSW)** |
| 4 | 5-6 | Transducers | `transduce` `into` `comp`, early termination |
| 5 | 6-7 | Destructuring, protocols, multimethods | `{:keys []}` `defprotocol` `defmulti` |
| 6 | 8 | Namespaces, errors, regex | `ns`/`require` `try`/`catch` `#""` |
| **7** | **9-10** | **LLM-Native Layer** | **Snapshots, introspect, budget, sandbox** |
| 8 | 11 | Standard library | donjure.string, .set, .walk, .edn |
| 9 | 12-13 | donjure/flonj + defshader | Reactive UI, s-expr → GLSL compiler |
| 10 | 14 | donjure/shelf | Ring-style HTTP backend |
| **11** | **15-16** | **donjure/model** | **PersistentModel, LoRA, burn detection** |
| 12 | 17 | defcompute | GPU compute via Metal/Vulkan FFI |
| 13 | 18 | donjure/ml — Inference | ONNX Runtime, embeddings, similarity |
| **14** | **20+** | **donjure/ml — Full ML** | **Tensors, autograd, LoRA training (Apple Silicon)** |
| **15** | **22** | **donjure/spec** | **Schemas, contracts, generative testing** |
| **16** | **24** | **donjure/data** | **Embedded Datalog database** |
| **17** | **26** | **donjure/agent** | **Multi-agent orchestration via specs** |
| 18 | 28 | Time-travel debugger | Visual evolution history, git bisect |
| 19 | 29 | donjure/anim | Declarative animations as data |
| 20 | 30 | donjure/audio | Sound synthesis via defcompute |
| 21 | 31 | donjure/viz | Data visualization, GPU-accelerated |
| 22 | 32 | Natural language shell | Talk to the app, LLM translates |
| 23 | 33 | Self-modifying inspector | App debugs and fixes itself |
| 24 | 34 | Multi-user evolution | A/B testing, variant scoring |
| 25 | 36 | Marketplace | Share/fork evolved app snapshots |
| 26 | 38 | donjure/native | AOT compile Donjure → Dart |
| 27 | 40 | donjure/collab | CRDT real-time collaborative editing |
| 28 | 41 | Live REPL | Embedded REPL in the app |
| **29** | **44** | **donjure/render** | **Custom rendering on Impeller — bypass Flutter widgets** |
| 30 | 46 | donjure/scene2d | 2D scene graph, sprites, physics, particles |
| 31 | 48 | donjure/scene3d | 3D scene graph, meshes, cameras, instancing |
| 32 | — | Unified Vision | Everything connects into Homunculus |
| **33** | **—** | **donjure/gpu** | **Direct Metal/Vulkan, bypass Impeller, unified write pipeline** |

**Read Donjure-SPEC.md for complete test cases for every phase.**

## Phase 1 Step-by-Step

We start by copying nukata and verifying it works under the new name.
Then we refactor and extend. At no point do we start from zero.

1. `cp lib/engine/nukata/lisp.dart lib/donjure/evaluator.dart`
2. Create `lib/donjure/engine.dart` — `DonjureEngine` class wrapping evaluator
3. **Verify**: `DonjureEngine().eval('(+ 1 2)')` returns `3`
4. **Verify**: all basic nukata operations work through DonjureEngine
5. At this point Donjure IS nukata under a new name. We refactor from here.
6. Extract reader from evaluator.dart into `lib/donjure/reader.dart` (pure refactor, no behavior change)
7. **Verify**: everything still works after extraction
8. Create ALL test files from SPEC Phase 1 in `test/donjure/phase1/`
9. Run — tests fail on `[]`, `{}`, `:keyword` etc. (nukata doesn't know these)
10. Create `types.dart` with `Keyword` class
11. Extend reader: `[`, `{`, `#{`, `:`, `@`, `#(`, `#_`
12. Add multi-arity `fn` and `ArityException` to evaluator
13. Run ALL phase1 tests — green
14. Run ALL nukata tests — still green (we never touched nukata)
15. **Stop. Ask me before Phase 2.**

The pattern for every subsequent phase is the same:
- Write tests FIRST (they fail)
- Modify code in `lib/donjure/` only (never `lib/engine/nukata/`)
- Tests pass
- All previous tests still pass
- Nukata tests still pass

## Phase 7 Is The Heart (LLM-Native Layer)

This is what makes Donjure different from every other language.

### Snapshot Implementation

```dart
class Snapshot {
  final Map<String, Map<String, Object?>> namespaces;  // ns → {sym → val}
  final Map<String, Object?> atoms;                      // atom-id → value
  final Map<String, List<WatchEntry>> watches;           // atom-id → watches
  final List<EvalRecord> history;                        // last N evals
  final Map<int, ProvenanceRecord> provenance;           // eval-id → provenance
  final int evalCount;
  final DateTime timestamp;
  final String contentHash;                              // content-addressable

  String toEdn();                          // deterministic serialization
  static Snapshot fromEdn(String edn);     // deserialization

  static SnapshotDiff diff(Snapshot a, Snapshot b);
  // Diff uses content-hash: same hash → skip. O(changed), not O(total).
}

class SnapshotDiff {
  final List<String> added;     // symbols added in b
  final List<String> removed;   // symbols removed in b
  final List<String> changed;   // symbols with different values
  final Map<String, List<Object?>> atomChanges;  // atom value diffs
}
```

### Critical Test: Snapshot Round-Trip

```dart
test('snapshot round-trip is identical', () {
  final engine = DonjureEngine();
  engine.eval('(def x 42)');
  engine.eval('(def users (atom [{:name "alice"}]))');
  engine.eval('(defn greet [name] (str "hi " name))');

  final snap1 = engine.snapshot();
  final edn1 = snap1.toEdn();

  final engine2 = DonjureEngine.fromSnapshot(Snapshot.fromEdn(edn1));
  final snap2 = engine2.snapshot();
  final edn2 = snap2.toEdn();

  expect(edn1, equals(edn2));  // MUST be identical
});
```

If this test doesn't pass, nothing else works. Snapshots must be
deterministic and lossless.

### Critical Test: Snapshot Restore Semantics

```dart
test('restore completely reverts state', () {
  final engine = DonjureEngine();
  engine.eval('(def x 1)');
  engine.eval('(def a (atom 0))');
  final snap = engine.snapshot();

  engine.eval('(def x 999)');
  engine.eval('(reset! a 999)');
  engine.eval('(def y "new")');

  engine.restore(snap);

  expect(engine.eval('x'), equals(1));       // restored
  expect(engine.eval('@a'), equals(0));       // restored
  expect(() => engine.eval('y'), throwsA(anything));  // gone
});
```

## Dart Porting Notes (Phase 3)

| Java | Dart |
|------|------|
| `Object[]` | `List<Object?>` |
| `System.arraycopy(s,sp,d,dp,l)` | `d.setRange(dp, dp+l, s, sp)` |
| `Integer.bitCount(x)` | Custom bitCount function |
| `x >>> n` | `(x >> n) & ((1 << (32-n)) - 1)` |
| `synchronized` | Not needed (single-threaded) |
| `int` (32-bit) | `int` (64-bit) — mask `& 0xFFFFFFFF` |
| `IObj` / metadata | Skip |
| `Sorted*` types | Skip |

## What NOT to Implement

- Lazy sequences (transducers + eager collections instead)
- Java/JVM interop
- Refs / STM (Dart is single-threaded per isolate)
- Metadata / IObj
- Sorted maps/sets
- clojure.spec
- core.async (Dart streams/isolates instead)
- Reader conditionals

## What to Implement That No Clojure Has

### Seven Core Primitives (+ three in Core-v2)

- **Effect System (Phase 2)** — `(effect :http/get {...})` returns data describing
  a side effect, not executing it. Same code runs in production/test/replay.

- **Structured Docs (Phase 2)** — Docs are data, not strings. Three levels: manual
  (docstring map), auto-derived (from Knowledge Graph, cannot lie), LLM-generated
  (from specs + eval). `(doc fn)` returns queryable map of args, calls, reads,
  effects, purity, provenance. LLM understands functions without reading source.

- **Gradual Specs (Phase 2)** — Not static typing. Specs validate at boundaries.
  `{:spec-in User :spec-out ProcessedUser}`. Errors say WHAT is wrong, not just
  THAT something is wrong. Dynamic core stays, strict typing as optional later layer.

- **Content-Addressable Storage (Phase 3)** — Every persistent value has a content
  hash. Snapshot dedup automatic. Diff is O(changed) not O(total).

- **Knowledge Graph (Phase 3b)** — Every def, atom, function, relationship
  automatically forms a graph. Memory is implicit — the environment IS the graph.
  `(graph/impact :users)` → everything that breaks if users changes.
  `(graph/context :render-home :depth 2)` → perfect LLM context window.
  No separate graph database needed.

- **Git Object Store + Persistent Indexes (Phase 3b)** — Donjure values ARE Git
  objects. Indexes ARE persistent data structures (PersistentSortedMap, not SQLite).
  Versioned in Git with the data — time-travel restores data AND indexes instantly.
  No SQLite dependency. Structural delta streaming between isolates (32 bytes).
  CoW memory pages on Apple Silicon via mach_vm_remap. See **Donjure-Git.md**.

- **Provenance Tracking (Phase 7)** — `(provenance x)` returns the complete chain.
  Combined with knowledge graph: full causal graph of the entire system.

### LLM-Native Features

- `env/snapshot`, `env/restore`, `env/diff` — backed by git commits
- `donjure/git` — git object store as persistence layer, zero-loss, automatic
- `donjure/store` — persistent indexes (PersistentSortedMap, not SQLite), HNSW vector search
- Knowledge Graph — implicit, emergent from env (graph/connected, graph/impact, graph/context)
- No separate KV store, no SQLite — PersistentHashMap + PersistentSortedMap + git = complete database
- Structural delta streaming — 32-byte deltas between isolates, not full value copies
- CoW memory pages — mach_vm_remap on Apple Silicon, zero-copy between isolates
- `env/defs`, `env/state`, `env/watches`, `env/history`, `env/source`
- `env/with-budget`
- Sandbox (allow/deny/readOnly)
- `tryEval` with auto-rollback and retry
- Snapshot persistence to Git/SQLite
- Parallel evolution via snapshot branching
- `PersistentModel` — LoRA as persistent data (train/consolidate/snapshot/merge)
- Burn detection — general capability benchmark before every model commit
- Co-evolution snapshots — code env + model state versioned together
- `defshader` — s-expression → GLSL fragment shader compiler
- `defcompute` — s-expression → Metal/Vulkan/WebGPU compute shader
- `donjure/ml` — ONNX Runtime wrapper + transducer-based similarity search
- `donjure/ml` tensors — immutable tensors with structural sharing (reshape/transpose = zero-copy)
- `donjure/ml` autograd — functional automatic differentiation
- `donjure/ml` LoRA training — on Apple Silicon via Metal Performance Shaders
- `donjure/spec` — schemas as contracts between LLM and runtime, generative testing
- `donjure/data` — embedded Datalog database (Datomic-like, queries as s-expressions)
- `donjure/agent` — multi-agent orchestration (specialized LLMs with LoRAs, spec contracts)
- Time-travel debugger — visual scrubbing through evolution history, git bisect
- `donjure/anim` — declarative animations as data
- `donjure/audio` — sound synthesis via defcompute (GPU-accelerated)
- `donjure/viz` — data visualization in s-expressions (GPU for large datasets)
- Natural language shell — "Make the header bigger" → LLM → Donjure → UI updates
- Self-modifying inspector — app diagnoses and fixes itself every 60 seconds
- Multi-user evolution — A/B testing with automatic scoring and winner promotion
- Marketplace — share/fork evolved app snapshots between developers
- `donjure/native` — AOT compile Donjure → Dart (interpreter for dev, compiled for release)
- `donjure/collab` — CRDT-based real-time collaborative editing
- Live REPL — embedded terminal in the app, evaluates in same engine
- `donjure/render` — custom rendering directly on Impeller, bypassing Flutter widget layer (2-10x faster)
- `donjure/scene2d` — 2D scene graph: sprites, collision, physics (defcompute), particles, tilemaps
- `donjure/scene3d` — 3D scene graph: meshes, cameras, lighting, instanced rendering for 100k+ points
- Bret Victor mode — time-travel scrub through game/simulation, change constants live, see butterfly effects
- Unified write pipeline — swap! fans out through transducer sinks: memory, index, WAL, git, agents, network
- `donjure/gpu` — direct Metal/Vulkan, bypasses Impeller, for compute-heavy graphics (100k+ particles)
- Auto-dispatch: CPU for <1k elements, GPU for >1k (defcompute)

## What NOT to Build

- eval on GPU (impossible — GPUs can't do dynamic dispatch/recursion)
- Donjure core interpreter on GPU (needs heap, pointer-chasing, variable types)
- Distributed training (multi-GPU/multi-node — not our problem)
- Custom CUDA kernels (we target Metal on Apple Silicon, not NVIDIA)
- Full transformer pre-training from scratch (use pre-trained + LoRA)
- XLA/TVM-level compiler optimizations (premature at this stage)

Note: "LLM training on device is impossible" applies to phones (6-8GB).
On Apple Silicon with unified memory (48-128GB), LoRA fine-tuning of
7B-13B models is absolutely viable via Metal Performance Shaders.

## Key Documents

- **Donjure-SPEC.md** — Full language spec with test cases per phase
- **Donjure-LLM.md** — Model evolution architecture, LoRA-as-persistent-data,
  burning prevention, transducer benefits, hardware vision
- **Donjure-Git.md** — Git object store as persistence, persistent indexes,
  three-tier storage, WAL, structural delta streaming, CoW pages
- **Donjure-Graphics.md** — Complete graphics stack: defshader, defcompute,
  donjure/render (Impeller direct), scene2d, scene3d, viz, anim, audio
- **Donjure-Fabric.md** — Transducers as universal computation, distributed
  Donjure, quantum-verified consensus, unified write pipeline
- **Donjure-Endgame.md** — Git-native transducers, PEA (beyond ECS),
  bytecode/JIT, Homunculus OS, full stack replacement, path to AGI substrate
- **Donjure-CLAUDE.md** — This file. Implementation instructions.

## Definition of Done

### Core (Phases 1-8): The Language
1. `dart test` — all green
2. Snapshot round-trip — deterministic and lossless
3. jank conformance — >80% of applicable tests
4. Benchmarks — persistent ops within 3x of Dart native
5. Transducer early termination works correctly
6. Git persistence — zero-loss (WAL), cold start <50ms, swap! sync <100µs
7. Persistent indexes — sorted-map range <10µs, inverted index <100µs, no SQLite
8. Knowledge graph — graph/impact and graph/context correct
9. Effect system — same code runs in production/test/replay
10. Structured docs — `(doc fn)` returns auto-derived map
11. Gradual specs — instrumented fns reject bad input with descriptive errors
12. Provenance — trace any value to its origin
8. Provenance — trace any value to its origin

### Platform (Phases 9-14): Flutter + Backend + ML
6. defshader — s-expr compiles to valid GLSL, renders correctly
7. donjure/shelf — Ring-style handlers serve HTTP correctly
8. donjure/model — PersistentModel train/consolidate/snapshot round-trips
9. Burn detection — overtrained LoRA triggers automatic rollback
10. defcompute — GPU matches CPU results, >10x speedup on >10k elements
11. donjure/ml — ONNX inference correct, tensors match NumPy, autograd works

### Intelligence (Phases 15-17): Specs + Data + Agents
12. donjure/spec — schemas validate, generative tests find injected bugs
13. donjure/data — Datalog queries correct, history queries work
14. donjure/agent — multi-agent pipeline completes with spec contracts

### Experience (Phases 18-28): The Full Vision
15. Time-travel debugger — scrub through history, bisect finds regressions
16. Natural language shell — simple commands execute correctly
17. Self-modifying inspector — diagnoses and fixes simple issues
18. Marketplace — snapshots serialize/deserialize across projects
19. donjure/native — compiled Dart matches interpreted output
20. Success example in SPEC runs correctly
