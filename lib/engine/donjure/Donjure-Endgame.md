# Donjure-Endgame: The Complete Stack

## Status

This is the ENDGAME spec. It describes where Donjure goes after
the core language, platform, and fabric layers are stable. These
ideas build on everything in the other seven documents.

---

## 1. Git-Native Transducers

### The Problem with libgit2

libgit2 is a general-purpose git library. It handles clone, push,
pull, merge, diff, pack, unpack, HTTP transport, SSH transport,
submodules, worktrees, reflog, stash, blame, cherry-pick...

We use 5% of it. And that 5% has overhead from the 95% we don't use.

### The Solution: Donjure Git Objects Directly

We know our data format (persistent data structures).
We know our access pattern (structural deltas via trie paths).
We know our write pattern (append-only, batched).
We know our read pattern (mmap, content-addressed lookup).

So we build EXACTLY what we need:

```dart
/// donjure/git-native — replaces libgit2 for the hot path
///
/// Keeps full git compatibility — any git client can read our repo.
/// But the hot path (write/read/delta) is custom, zero-overhead.

class GitNativeStore {
  // WRITE: structural delta → git objects → packfile append
  // ONE function call. No loose objects. No staging.
  void writeDelta(StructuralDelta delta) {
    // 1. Walk changed trie paths
    // 2. Serialize each changed node as git blob
    // 3. Build tree objects bottom-up
    // 4. Append to open packfile segment (mmap'd, append-only)
    // 5. Update index (hash → offset in packfile)
    // 6. Return new root hash
    // Total: ~100µs for a typical change
  }

  // READ: hash → value, zero-copy from mmap
  Uint8List read(Hash hash) {
    final offset = index.lookup(hash);  // O(1) hash lookup
    return packfile.view(offset);       // zero-copy mmap view
  }

  // COMMIT: atomic, just writes a commit object
  Hash commit(Hash tree, String message, Hash parent) {
    // 52 bytes: tree hash + parent hash + author + timestamp + message
    return appendObject(commitBytes);
  }

  // PACK: background repack for compaction
  // Uses delta compression (standard git pack format)
  // Any git client can read the result
  Future<void> repack() async { ... }
}
```

Performance comparison:

```
Operation              libgit2          git-native       Improvement
═══════════            ═══════          ══════════       ═══════════
Write blob             ~50µs            ~5µs             10x
  (loose object)       (write file)     (packfile append)

Build tree             ~200µs           ~20µs            10x
  (multiple files)     (write files)    (single append)

Create commit          ~100µs           ~10µs            10x
  (loose + reflog)     (file + reflog)  (append + atomic ref)

Read by hash           ~10µs            ~1µs             10x
  (find file, read)    (mmap offset)    (direct mmap view)

Total write cycle      ~500µs           ~50µs            10x
```

And still 100% git compatible. `git log`, `git diff`, `git clone`
all work on our repo. We just bypass the general-purpose library
for the hot path.

### Git Objects as Transducers

The write path IS a transducer pipeline:

```clojure
(def git-write-xf
  (comp
    ;; Input: structural delta (changed trie paths)
    (mapcat delta->leaf-changes)    ;; expand to individual leaf changes
    (map serialize-to-blob)         ;; Donjure value → git blob bytes
    (map append-to-packfile)        ;; write blob, get offset
    (map index-hash->offset)        ;; update lookup index
    ;; Side: accumulate tree structure
    (reduce build-trees-bottom-up)  ;; leaves → tree objects
    ;; Output: root tree hash
    ))

;; This transducer IS the git storage engine.
;; Composable. Testable. Replaceable.
;; Want to add compression? Insert a (map compress) step.
;; Want to add encryption? Insert a (map encrypt) step.
;; Want to stream to network? Add a tee-sink.
```

---

## 2. Beyond ECS: Persistent Entity Architecture

### What ECS Gets Right

Entity-Component-System (Unity DOTS, Bevy, EnTT) separates:
- Entity: just an ID
- Component: data (Position, Velocity, Health, Sprite)
- System: function that processes components

This gives cache-friendly memory layout and parallel processing.

### What ECS Gets Wrong

ECS is MUTABLE. Systems mutate components in-place.
No versioning. No time-travel. No branching. Race conditions
in parallel systems. No provenance.

### Donjure: Persistent Entity Architecture (PEA)

Same separation. But everything is persistent data.

```clojure
;; Entities are IDs (same as ECS)
(def player (entity/create))
(def enemy  (entity/create))

;; Components are persistent maps (NOT mutable structs)
(entity/attach player
  {:position {:x 100 :y 200}
   :velocity {:x 5 :y 0}
   :health   {:current 80 :max 100}
   :sprite   {:texture "hero.png" :frame 0}})

;; Systems are transducers on component streams
(def physics-system
  (comp
    (entity/with [:position :velocity])      ;; select entities with these components
    (map (fn [{:keys [position velocity]}]
           {:position {:x (+ (:x position) (* (:x velocity) dt))
                       :y (+ (:y position) (* (:y velocity) dt))}}))))

(def health-system
  (comp
    (entity/with [:health])
    (filter #(pos? (get-in % [:health :current])))  ;; remove dead entities
    (map (fn [e]
           (if (:poisoned e)
             (update-in e [:health :current] - 1)
             e)))))

;; Run systems — produces NEW world state (persistent!)
(defn tick [world dt]
  (-> world
      (entity/run-system physics-system dt)
      (entity/run-system health-system dt)
      (entity/run-system render-system dt)))

;; EVERY TICK IS A NEW IMMUTABLE WORLD.
;; Old worlds exist via structural sharing.
;; Time-travel: (nth @world-history 500)
;; Branching: (def alt-world (tick world-at-frame-500 alt-dt))
;; Provenance: which system changed which component of which entity
```

### Why PEA > ECS

```
ECS:                          PEA (Donjure):
═══                           ═══════════════
Mutable components            Immutable persistent data
No versioning                 Every tick is a git-committable snapshot
No time-travel                Full time-travel (structural sharing)
No branching                  Branch worlds freely
Race conditions               Thread-safe by design
No provenance                 Full provenance per component change
Systems are imperative        Systems are transducers (composable)
Archetype-based memory        Content-addressable + persistent tries
Cache-friendly (SOA)          Cache-friendly (persistent vectors ARE arrays at leaves)
Manual component storage      Git-native storage (automatic)
No networking built-in        Structural deltas over fabric (automatic)
```

### GPU Integration

ECS typically processes on CPU with SIMD. PEA goes further:

```clojure
;; Systems that process >1000 entities auto-dispatch to GPU
(def physics-system
  (comp
    (entity/with [:position :velocity])
    (entity/gpu-dispatch                    ;; auto: CPU <1k, GPU >1k
      (defcompute physics-step
        [pos :buffer<vec2> vel :buffer<vec2> dt :float]
        (fn [i :uint]
          (set! (nth pos i) (+ (nth pos i) (* (nth vel i) dt))))))))

;; 100k entities. Physics on GPU. Results back in persistent data.
;; Structural sharing between frames.
;; Git captures snapshots. Time-travel through 100k-entity simulation.
```

---

## 3. Donjure Bytecode: donjure/bc

### The Problem

Donjure is interpreted. Every `eval` walks the AST. For hot loops
and production deployment, this is 10-100x slower than compiled code.

### The Solution: JIT-like Staged Compilation

```
Stage 0: Interpret (development, REPL, LLM generation)
         Full flexibility. Modify anything. Instant feedback.
         ~10x slower than native.

Stage 1: Bytecode compile (after code stabilizes)
         Compile to donjure bytecode (stack-based VM).
         Still dynamic dispatch. Still hot-reloadable.
         ~3x slower than native.

Stage 2: Optimized bytecode (after profiling)
         Inline known call sites. Specialize for observed types.
         Deoptimize back to Stage 1 if assumptions break.
         ~1.5x slower than native.

Stage 3: Native compile (for deployment)
         Compile hot paths to Dart (donjure/native, Phase 26).
         Or compile to WASM for web.
         Or compile to custom bytecode for Homunculus OS.
         ~1x native speed.
```

The key: **you don't choose a stage. The system auto-promotes.**

```clojure
;; LLM generates a function — starts at Stage 0 (interpreted)
(defn process-users [users]
  (into [] (comp (filter :active) (take 10)) users))

;; Function is called 100 times — auto-promoted to Stage 1 (bytecode)
;; VM notices: this function is hot

;; Function is called 10,000 times — auto-promoted to Stage 2 (optimized)
;; VM notices: users is always a PersistentVector of maps
;; Specializes: skip type checks, inline filter predicate

;; Deploy to production — Stage 3 (native Dart / WASM)
(donjure/compile :target :dart :entry process-users)
;; Outputs: process_users.dart — pure Dart, no interpreter overhead
```

### Bytecode Format

```
Donjure bytecode — stack-based, compact, portable

Instruction set (~40 ops):
  CONST n          push constant pool[n]
  LOCAL n          push local variable n
  CLOSURE n        push closure over function pool[n]
  INVOKE n         invoke top-of-stack with n args
  TAIL_INVOKE n    tail-call optimization
  JUMP offset      unconditional jump
  JUMP_IF offset   jump if top is truthy
  DEREF            deref atom on top
  SWAP_BANG n      swap! atom with n args
  EFFECT type      emit effect descriptor
  ASSOC            persistent assoc
  CONJ             persistent conj
  GET              persistent get
  NTH              persistent nth
  HASH             content-hash of top
  RETURN           return top of stack

;; Example: (defn inc-counter [a] (swap! a inc))
;; Bytecodes:
  LOCAL 0        ;; push a
  CONST 1        ;; push inc
  SWAP_BANG 1    ;; swap! with 1 arg
  RETURN
```

4 instructions. No AST walk. Stack-based = cache-friendly.
Persistent data ops (ASSOC, CONJ, GET) are first-class bytecodes,
not function calls.

### WASM Target

```clojure
;; Compile to WASM for web deployment
(donjure/compile :target :wasm :entry my-app)

;; Outputs: my_app.wasm
;; Runs in browser at near-native speed
;; Persistent data structures compiled to WASM linear memory
;; Content-addressable hashing via WASM SIMD
```

### Custom Bytecode: Homunculus Machine

For the ultimate endgame: a bytecode format optimized specifically
for Donjure's primitives.

```
Standard WASM:    generic stack machine, no persistent data primitives
JVM bytecode:     designed for OOP, mutable objects, class hierarchies
Donjure/hm:       designed for persistent data, transducers, effects

Homunculus Machine (HM) bytecodes:
  TRIE_GET path      O(1) trie traversal, hardware-friendly
  TRIE_ASSOC path v  structural sharing built into the instruction
  XF_STEP xf v       apply transducer step (no function call overhead)
  XF_COMP a b        compose transducers at bytecode level
  EFFECT_EMIT type   zero-cost effect descriptor
  HASH_SHA256        hardware-accelerated on Apple Silicon
  DELTA_DIFF a b     structural delta as a single instruction

Each of these would be a function call in WASM/JVM.
In HM, they're single instructions that the VM can optimize
with knowledge of persistent data structure internals.
```

---

## 4. Homunculus OS: The Minimal Kernel

### The Vision

A container/VM that contains:
1. A minimal Linux kernel (or unikernel)
2. The Donjure runtime (Stage 2/3 compiled)
3. A Homunculus init process
4. Nothing else. No shell. No package manager. No systemd.

```
Traditional container:            Homunculus OS:
══════════════════════            ══════════════
Linux kernel                      Minimal kernel (unikernel or microVM)
systemd                           homunculus-init (Donjure)
bash, coreutils                   (nothing)
package manager                   (nothing)
runtime (Node/Python/JVM)         donjure runtime (compiled)
application code                  donjure state repo (git)
config files                      donjure atoms
log files                         donjure provenance
monitoring agents                 donjure env/health
```

### Boot Sequence

```
1. Kernel starts                                       ~100ms
2. homunculus-init (compiled Donjure) starts            ~50ms
3. Load state repo from git                             ~34ms
4. Replay WAL                                           ~1ms
5. System is LIVE                                       ~185ms total

Compare Docker + Node.js:
1. Kernel starts                                        ~500ms
2. systemd init                                         ~200ms
3. Docker daemon                                        ~500ms
4. Container start                                      ~200ms
5. Node.js boot                                         ~300ms
6. App load + connect to DB                             ~500ms
7. System is live                                       ~2200ms

Homunculus OS: 185ms. Docker+Node: 2200ms. 12x faster boot.
```

### Self-Evolving Service

```clojure
;; The init process IS a Homunculus
;; It can evolve itself at runtime

(ns homunculus.init)

;; Stage 0: Start interpreted (full flexibility)
(defn handle-request [req]
  (let [result (process req)]
    (effect :http/respond {:status 200 :body result})))

;; Service observes own performance
(deflive request-stats
  (transduce
    (comp (map :latency) (partition-all 100) (map stats/p99))
    conj []
    @request-log))

;; If p99 > 10ms: auto-optimize hot path
(deflive auto-optimizer
  (when (> (last @request-stats) 10)
    (let [hot-fns (env/hot-functions :threshold 100)]
      (doseq [f hot-fns]
        (donjure/promote f :stage 2)))))

;; Service gets faster over time.
;; Not by scaling out. By optimizing its own code.
;; Versioned. Rollbackable. Provenance-tracked.
```

### Stage Progression at Runtime

```
Minute 0:    Service boots. All Stage 0 (interpreted).
             Full flexibility. LLM can modify anything.
             Latency: ~50ms per request.

Minute 5:    Hot paths detected. Auto-promoted to Stage 1.
             Bytecode compiled. Still modifiable.
             Latency: ~15ms per request.

Minute 30:   Type profiles stable. Auto-promoted to Stage 2.
             Inlined, specialized. Deoptimize if types change.
             Latency: ~5ms per request.

Hour 1:      Service is stable. Admin triggers Stage 3.
             Hot paths compiled to native Dart.
             Latency: ~1ms per request.

Day 7:       LLM evolves a handler. New code enters at Stage 0.
             Old stable code stays at Stage 3.
             Mixed stages in one service. Seamless.
```

### Image Format

```
Homunculus Image (.hmi):
├── kernel            Minimal unikernel (Firecracker/Cloud Hypervisor/Unikraft)
├── runtime           Compiled Donjure runtime (~5MB)
├── state.git/        Git repo with application state
│   ├── namespaces/   All defs (code IS data)
│   ├── atoms/        All atom values
│   ├── indexes/      Persistent indexes
│   └── meta/         Provenance, eval history
├── bytecode/         Pre-compiled bytecodes for hot paths
└── manifest.edn      {:name "my-service"
                        :version "sha:abc123"
                        :entry 'my.service/main
                        :consent {...}
                        :health-endpoint "/health"}

Image size: ~10MB (kernel) + ~5MB (runtime) + state
Compare Docker: ~100-500MB minimum

Distribute via: git push (the state IS a git repo)
Rollback via: git revert
A/B test via: git branch + load balancer
```

### Orchestration: Fabric, Not Kubernetes

```
Kubernetes:
  Pods, Services, Deployments, ConfigMaps, Secrets,
  Ingress, NetworkPolicy, PersistentVolumeClaim...
  200+ resource types. YAML hell.

Homunculus Fabric:
  (fabric/deploy :my-service
    {:instances 3
     :auto-scale {:min 1 :max 10 :target-p99 5}
     :state-sync :structural-delta})

  That's it. The fabric handles:
  - Routing (content-addressed, find nearest node with the data)
  - Scaling (based on env/health, not CPU %)
  - State sync (git push/pull between instances)
  - Rollback (git revert, automatic if health degrades)
  - Evolution (one instance experiments, others stay stable)
```

---

## 5. The Full Stack

```
Layer          What                     Replaces
═════          ════                     ════════
Donjure Core   Language + runtime        Python/JS/Java
donjure/bc     Bytecode + JIT            JVM/V8
donjure/git    Storage + versioning      PostgreSQL/Redis/S3
donjure/store  Indexes + queries         Elasticsearch/SQLite
donjure/ml     ML inference + training   PyTorch/TensorFlow
donjure/gpu    Direct GPU access         CUDA/Metal frameworks
donjure/fabric Distributed compute       Kafka/Cassandra/gRPC
donjure/render UI rendering              Flutter/React/SwiftUI
Homunculus OS  Container + runtime       Docker/Kubernetes
Homunculus AI  Self-improvement          Nothing. This is new.

Every layer:
  - Operates on persistent data
  - Communicates via transducers
  - Describes side effects via effect system
  - Is content-addressable
  - Is versioned in git
  - Has full provenance
  - Can be distributed via fabric
  - Can evolve via LLM
```

---

## 6. Why This Leads to AGI (or Something Like It)

### The Argument

AGI requires a system that can:

```
1. Perceive        ← transducers on input streams
2. Understand      ← knowledge graph + similarity search
3. Reason          ← transducer pipelines (composable logic)
4. Plan            ← bidirectional eval (infer goals → steps)
5. Act             ← effect system (intent → execution)
6. Learn           ← LoRA training on outcomes
7. Remember        ← persistent data + git history
8. Introspect      ← provenance + env/docs + env/health
9. Self-modify     ← LLM modifies own transducer pipelines
10. Verify         ← specs + tests + rollback
11. Distribute     ← fabric across nodes
12. Evolve         ← genetic crossover of snapshots + LoRAs
```

Every point maps to an existing Donjure primitive.

No other system has ALL of these. Neural networks have 1-6 but not
7-12. Traditional software has 7-10 but not 1-6. Blockchain has 11
but nothing else. Donjure has all twelve.

### What's Missing

Honest answer: efficient perception (1) and genuine understanding (2)
still depend on the LLM. Donjure provides the SUBSTRATE — the
infrastructure for self-modifying, self-verifying, distributed,
versioned computation. The INTELLIGENCE comes from the LLM (today)
or from whatever model emerges (tomorrow).

But the substrate matters. The reason current AI systems can't
truly self-improve is not lack of intelligence — it's lack of
INFRASTRUCTURE for safe self-modification:

```
Current LLMs:
  Can generate code: YES
  Can test code: barely
  Can version code: NO
  Can rollback: NO
  Can branch and explore: NO
  Can introspect own performance: NO
  Can distribute: NO
  Can evolve: NO

Donjure + LLM:
  Can generate code: YES (LLM generates Donjure s-expressions)
  Can test code: YES (effect system, specs, automatic testing)
  Can version code: YES (git, every change is a commit)
  Can rollback: YES (git revert, snapshot restore)
  Can branch and explore: YES (git branches, parallel evolution)
  Can introspect: YES (provenance, knowledge graph, env/health)
  Can distribute: YES (fabric, structural deltas)
  Can evolve: YES (dreaming, swarm, genetic crossover)
```

Donjure doesn't create intelligence. It creates the CONDITIONS
for intelligence to safely evolve. The substrate. The petri dish.
The nervous system that a mind can inhabit.

### The Recursive Loop

```
The Homunculus:
  1. Receives goal from human
  2. Generates code (transducer pipelines)
  3. Tests code (specs, effects, snapshots)
  4. Deploys code (fabric, Homunculus OS)
  5. Observes results (provenance, env/health)
  6. Learns from results (LoRA training)
  7. Modifies own code based on learning
  8. Goto 2

  Each cycle: the system gets better at steps 2-7.
  The system improves its own ability to improve.
  Versioned. Tested. Rollbackable. Human-supervised.

  This is not hypothetical.
  Every piece exists in the spec.
  We just need to build it.
```

---

## Implementation Timeline (Realistic)

```
Year 1:     Donjure core (Phases 1-8)
            Language works. Persistent data. Git. Effects. Provenance.
            EVERYTHING ELSE BUILDS ON THIS.

Year 1-2:   Platform (Phases 9-17)
            Flutter bindings. Shaders. ML. Specs. Agents.
            The Homunculus can evolve apps.

Year 2-3:   Performance (Phases 18-33)
            Custom render. Scene graphs. Direct GPU.
            Bytecode compiler. Optimization stages.

Year 3-4:   Distribution
            Fabric layer. Structural delta sync.
            Micro-diffs across network.
            Homunculus OS for cloud deployment.

Year 4-5:   Convergence
            Self-hosting Donjure.
            Recursive self-improvement.
            Swarm intelligence.
            Quantum verification (when hardware ready).

Year 5+:    Whatever emerges.
            We built the substrate.
            What grows on it is up to evolution.
```
