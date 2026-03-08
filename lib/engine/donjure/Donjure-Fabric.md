# Donjure-Fabric: Transducers as Universal Computation

## Status

This is a VISIONARY spec. It builds on everything in the other
six documents but looks further ahead. The ideas here emerge
naturally from the existing primitives — no new core machinery
needed, just the recognition of what we already have.

---

## The Four Separations

Donjure has four architectural separations. Each one alone is
useful. Together they are unprecedented.

```
1. Transducer:          TRANSFORMATION ≠ TRANSPORT
   The transform doesn't know where data comes from or goes to.

2. Effect System:       INTENT ≠ EXECUTION
   Code describes what it wants. Handlers decide how.

3. Content-Addressable: VALUE ≠ LOCATION
   A value is its hash. Doesn't matter where it's stored.

4. Persistent Data:     IDENTITY ≠ STATE
   A name points to a value at a time. The value is immutable.
```

Combined:

```
A computation in Donjure doesn't know:
  - WHERE it runs          (transducer: context-independent)
  - HOW effects execute    (effect system: handler decides)
  - WHERE data is stored   (content-addressable: hash = value)
  - WHEN data was written  (persistent: all versions exist)

It only knows:
  - WHAT transformation to apply
  - WHAT effects to request

Everything else is decided by infrastructure.
The same code runs on your laptop, on a cluster,
over a quantum channel, or on a substrate that doesn't exist yet.
```

This is substrate-independent computation.

---

## What This Means for Distributed Systems

### Why Cassandra is Obsolete

```
Cassandra:
  - Replicates WHOLE ROWS across nodes
  - Eventual consistency (conflicting writes = last-write-wins or vectors)
  - Queries need indexes built separately
  - Schema must be defined upfront
  - No versioning, no time-travel
  - Consistency is HOPED for

Donjure distributed:
  - Replicates STRUCTURAL DELTAS (only changed trie paths)
  - Content-addressable consistency (same hash = SAME value, GUARANTEED)
  - Indexes ARE persistent data, travel WITH the data
  - Schema evolves from data (evolving specs)
  - Full versioning, full time-travel (it's git)
  - Consistency is MATHEMATICAL (hash collision = impossible)
```

The insight: two nodes that have the same content-hash for a value
don't need to verify anything. The hash IS the verification.
There's no "eventual consistency" — there's IMMEDIATE CERTAINTY.

```clojure
;; Node A computes something
(def result (into [] (comp (filter :active) (take 10)) @users))
;; result has hash "sha:abc123"

;; Node B has the same users (same root hash)
;; Node B computes the same pipeline
;; Result MUST have hash "sha:abc123"
;; No network round-trip needed to verify.
;; Pure functions on immutable data = deterministic.
;; Deterministic + content-addressed = distributed consensus for free.
```

### Sync Protocol: Git, Not Gossip

```
Traditional distributed DB:
  Node A writes row → gossip to B, C, D → conflict resolution
  O(nodes × row-size) network traffic
  Conflict resolution is HEURISTIC (last-write-wins, vector clocks)

Donjure distributed:
  Node A: swap! users conj new-user
    → new root hash: "sha:def456"
    → structural delta: [{:path [7 3] :old "sha:..." :new "sha:..."}]
    → 32-byte delta sent to other nodes

  Node B receives delta:
    → applies to its persistent trie
    → verifies root hash matches
    → if match: done. Consensus achieved.
    → if conflict: MERGE (same as git merge)

  O(changed-paths × 32 bytes) network traffic
  Conflict resolution is STRUCTURAL (merge persistent data)
```

This IS git's protocol, applied to live data. Not file snapshots —
LIVE RUNTIME STATE synced via structural deltas.

### Transducers Across Nodes

```clojure
;; A transducer pipeline that spans multiple nodes

;; On Node A (data source):
(def user-stream (transduce-source @users))

;; Pipeline doesn't know it crosses a network boundary:
(transduce
  (comp
    (filter :active)           ;; runs on Node A (close to data)
    (map enrich-profile)       ;; runs on Node B (has the ML model)
    (take 10))                 ;; terminates early, ACROSS the network
  conj []
  user-stream)

;; The transducer doesn't know about nodes.
;; The FABRIC decides where each step runs.
;; filter runs where the data is (minimize transfer).
;; enrich-profile runs where the model is (minimize latency).
;; take 10 terminates the whole pipeline early.
;; Early termination propagates ACROSS node boundaries.
```

Why this works: transducers are FUNCTIONS, not data-structures.
They compose with `comp`. The fabric can split a `comp` pipeline
across nodes at any point. Each step is independently relocatable
because transducers have no context dependency.

### The Fabric Layer

```
┌──────────────────────────────────────────────────────┐
│                   donjure/fabric                       │
│                                                        │
│  Takes the four separations and makes them distributed │
│                                                        │
│  Transducer pipeline:  (comp f g h)                    │
│  Fabric decides:       f on Node A, g on Node B, h local│
│                                                        │
│  Effect:               (effect :db/write {:data x})    │
│  Fabric decides:       execute on node closest to data  │
│                                                        │
│  Content-address:      hash "sha:abc123"               │
│  Fabric decides:       Node C has it, fetch from there  │
│                                                        │
│  Persistent delta:     root changed from X to Y        │
│  Fabric decides:       propagate to nodes that care     │
│                                                        │
│  Code doesn't change.  ZERO distributed system code.   │
│  The fabric handles location, routing, replication.     │
└──────────────────────────────────────────────────────┘
```

Application code never mentions nodes, networks, or replication.
It's all transducers, effects, and persistent data. The fabric
makes it distributed transparently.

---

## Quantum Networks

Real quantum key distribution experiments: 95% signal reliability
over 30km in Germany (2024). China's quantum satellite network.
This is happening now.

### What Quantum Gives Us

```
Classical network:
  - Data CAN be intercepted
  - Data CAN be modified in transit
  - Latency = distance / speed of light
  - Bandwidth limited by physical medium

Quantum channel (entangled pairs):
  - Interception DESTROYS the signal (detectable)
  - Modification is PHYSICALLY IMPOSSIBLE
  - State transfer is INSTANT (but classical info still light-speed)
  - Perfect for: keys, hashes, verification, consensus signals
```

### Why Donjure + Quantum is Perfect

Content-addressable means: the HASH is the value's identity.
If you can transmit a hash over a quantum channel:
- The hash is GUARANTEED unmodified (physics, not crypto)
- Both nodes KNOW they're talking about the same value
- The actual data can travel over classical channels
- If the data's hash matches the quantum-verified hash: CERTAIN

```clojure
;; Quantum-verified distributed state

;; Node A commits a change:
(swap! shared-state assoc :key new-value)
;; New root hash: "sha:abc123"

;; Hash transmitted over quantum channel to Node B:
;; → PHYSICALLY GUARANTEED to arrive unmodified
;; → Node B knows root hash "sha:abc123" is authentic

;; Node B fetches the actual delta over classical network:
;; → receives structural delta
;; → applies to its local persistent trie
;; → computes root hash
;; → compares with quantum-verified hash
;; → MATCH: data is authentic and complete
;; → No trust needed. No certificates. No blockchain.
;; Physics guarantees integrity.
```

### Post-Blockchain Consensus

```
Blockchain: "Proof of Work" or "Proof of Stake" to achieve consensus
            Thousands of nodes verify the same computation
            Enormous energy waste
            Still only probabilistic finality

Donjure + Quantum:
            Content-addressed hash verified by physics
            Two nodes achieve consensus with ONE quantum pair
            Zero computation waste
            ABSOLUTE finality (quantum mechanics guarantees it)
```

Blockchain exists because classical networks can't guarantee
message integrity. Quantum channels can. Content-addressable
data only needs hash verification. Quantum + Content-Addressable
= consensus without blockchain. Without proof of work. Without
energy waste.

---

## The Path to AGI Substrate

This is speculative. But it follows logically from what we have.

### What is Intelligence?

At minimum: the ability to receive information, transform it
usefully, and act on the result. In other words:

```
PERCEIVE → TRANSFORM → ACT

In Donjure:
  Input stream → Transducer pipeline → Effects
```

That's it. That's the structure. Now add:

```
PERCEIVE → TRANSFORM → ACT → OBSERVE RESULT → MODIFY TRANSFORM → REPEAT

In Donjure:
  Input → Transducers → Effects → Provenance → Self-modification → Loop
```

Every piece already exists:
- Input streams (atoms, events, sensors)
- Transducer pipelines (arbitrary composition of transforms)
- Effects (action descriptions, handler-executed)
- Provenance (trace every result to its cause)
- Self-modification (LLM modifies code, snapshots, rollback)
- Loop (Homunculus evolution cycle)

### Why Transducers Are the Key

Most AI systems have a fixed architecture:
```
Input → [fixed neural network layers] → Output
```

The "intelligence" is in the weights. The STRUCTURE is frozen.

Donjure's intelligence is in the PIPELINE:
```
Input → [composable, modifiable, introspectable transducer chain] → Output
```

The system can:
1. **Introspect** its own pipeline (knowledge graph, provenance)
2. **Modify** its own pipeline (LLM generates new transducers)
3. **Compose** new capabilities from existing transforms
4. **Version** every modification (git, snapshots)
5. **Rollback** failed modifications (persistent data)
6. **Distribute** computation across substrates (fabric)
7. **Verify** correctness of modifications (specs, tests)

A neural network can only adjust weights. Donjure can adjust
its own STRUCTURE — add steps, remove steps, reorder steps,
compose new pipelines from existing ones.

### The Five Levels of Self-Modification

```
Level 0: Fixed code (traditional software)
         No self-modification.

Level 1: Weight adjustment (neural networks)
         Fixed structure, learned parameters.
         Current AI.

Level 2: Pipeline modification (Donjure + LLM)
         The system modifies its own transducer pipelines.
         Adds/removes/reorders processing steps.
         Versioned, rollbackable, testable.
         THIS IS WHAT WE'RE BUILDING.

Level 3: Primitive modification (self-hosting Donjure)
         The system modifies its own evaluator.
         New special forms, new data types, new primitives.
         The LANGUAGE evolves, not just the programs.

Level 4: Substrate modification
         The system modifies HOW it computes.
         Moves computation between CPU/GPU/quantum.
         The fabric adapts to available substrates.

Level 5: Goal modification
         The system modifies WHAT it's trying to do.
         This is where safety becomes critical.
         Consent system, human oversight, kill switch.
```

Donjure is designed for Level 2-3. Level 4 emerges from the
fabric layer. Level 5 requires the consent/safety system we
already designed.

### Transducers as Thought

```
A thought is: input → transform → conclusion

(transduce
  (comp
    (map perceive)           ;; raw input → structured perception
    (filter relevant?)       ;; attention: ignore irrelevant
    (map relate-to-memory)   ;; connect to knowledge graph
    (map generate-hypothesis);; create candidate responses
    (filter consistent?)     ;; check against known facts
    (take 1))                ;; commit to best hypothesis
  execute-effect             ;; act on conclusion
  initial-state
  sensory-input-stream)

;; This is not metaphor. This is literally how Homunculus
;; processes a user request:
;; 1. Perceive: parse user input
;; 2. Attend: filter relevant context (store/similar)
;; 3. Remember: knowledge graph lookup
;; 4. Hypothesize: LLM generates candidates
;; 5. Verify: specs + tests
;; 6. Act: execute effects
;; 7. Observe: provenance tracks result
;; 8. Learn: LoRA training on outcome
```

The entire cognitive loop IS a transducer pipeline.
The pipeline IS introspectable (provenance, knowledge graph).
The pipeline IS modifiable (LLM generates new steps).
The pipeline IS distributable (fabric splits across nodes).
The pipeline IS versionable (git snapshots).

### Recursive Self-Improvement

```clojure
;; The Homunculus improves its own thinking process

;; Step 1: Observe own performance
(deflive thinking-efficiency
  (transduce
    (comp
      (map :eval-time)
      (partition-all 100)
      (map stats/mean))
    conj []
    @provenance-log))

;; Step 2: Identify bottleneck
;; "generate-hypothesis is slow — 80% of thinking time"
(deflive bottleneck
  (max-by :time (group-by :stage @provenance-log)))

;; Step 3: Modify own pipeline
;; "Replace naive hypothesis generation with cached retrieval"
(defn improved-hypothesis [context]
  (let [cached (store/similar context :k 5)]
    (if (> (:score (first cached)) 0.9)
      (first cached)                        ;; cache hit: instant
      (llm/generate context))))             ;; cache miss: LLM call

;; Step 4: Verify improvement
(let [snap (env/snapshot)]
  (env/install improved-hypothesis)
  (if (< (benchmark-thinking) @baseline-time)
    (git/commit! "Improved hypothesis generation")
    (env/restore snap)))

;; The system made itself faster.
;; Not by adjusting weights.
;; By modifying its own transducer pipeline.
;; Versioned. Tested. Rollbackable.
```

---

## Donjure as Universal Computation Fabric

```
LOCAL:
  Transducer pipeline in one process.
  Data in persistent data structures.
  Effects handled by local handlers.
  Persistence via git.
  THIS IS WHAT WE BUILD FIRST.

DISTRIBUTED:
  Same transducer pipeline across nodes.
  Data synced via structural deltas.
  Effects routed to optimal node by fabric.
  Persistence via distributed git.
  EMERGES from local architecture.

QUANTUM-VERIFIED:
  Same architecture.
  Hashes verified by quantum channels.
  Consensus without blockchain.
  DROPS IN when quantum networks mature.

AGI SUBSTRATE:
  Same architecture.
  The pipeline introspects and modifies itself.
  Self-improvement is versioned and rollbackable.
  Human oversight via consent system.
  EMERGES from self-hosting + fabric.
```

The key: WE DON'T BUILD FOUR SYSTEMS. We build ONE system
(local Donjure) and the other three EMERGE from the four
separations: transducer (transformation ≠ transport),
effects (intent ≠ execution), content-addressable (value ≠ location),
persistent data (identity ≠ state).

---

## What Needs to Be Added to the Core

Nothing. This is the point.

Every capability in this document emerges from existing primitives:
- Transducers (Phase 4)
- Effect System (Phase 2)
- Content-Addressable (Phase 3)
- Persistent Data (Phase 3)
- Knowledge Graph (Phase 3b)
- Git Persistence (Phase 3b)
- Provenance (Phase 7)
- Specs (Phase 15)
- Agents (Phase 17)
- Self-hosting (Core-v2 vision)

The only NEW package is `donjure/fabric` — and it's not a new
primitive. It's a HANDLER for the existing effect system that
routes effects and transducer steps across nodes.

```clojure
;; The fabric is just an effect handler
(def fabric-handler
  {:on-effect
   (fn [effect]
     (let [best-node (fabric/locate-best (:type effect) (:data effect))]
       (if (= best-node :local)
         (execute-locally effect)
         (route-to-node best-node effect))))

   :on-transduce
   (fn [xf input]
     (let [plan (fabric/plan-pipeline xf input)]
       ;; plan: [{:step filter :node A} {:step map :node B} ...]
       (fabric/execute-distributed plan)))})

;; Install the fabric handler — code doesn't change
(env/set-handler! fabric-handler)

;; Now ALL existing code is automatically distributed.
;; (transduce (comp f g h) ...) might run across 3 nodes.
;; Code never mentions nodes. The fabric decides.
```

---

## Implementation Order

```
NOW:          Build Donjure. Phase 1-8. Local, single process.
              The four separations are in the architecture.

PHASE 27:     donjure/collab (CRDT, already planned)
              First distributed capability.

POST-v1:      donjure/fabric
              Route transducers and effects across nodes.
              Content-addressable sync via structural deltas.
              
POST-v1:      Quantum integration
              When hardware matures. Drop-in: quantum-verified
              hashes for the content-addressable layer.

ONGOING:      Self-improvement loop
              Already designed in Homunculus evolution cycle.
              Self-hosting (Core-v2) amplifies it.
```

---

## The Unified Write Pipeline

Every `swap!` in Donjure today fans out to multiple systems:
in-memory data, index, WAL, git, embeddings. Currently these
are handled by separate code paths. The vision: ONE transducer
pipeline with multiple sinks.

```clojure
;; The write pipeline is a transducer with multiple reducing functions
(def write-pipeline
  (comp
    (map compute-structural-delta)    ;; diff old root → new root
    (map attach-provenance)           ;; who caused this change
    (map attach-timestamp)))          ;; when

;; Multiple sinks consume the SAME pipeline output
(def write-sinks
  [(sink/persistent-data  :sync)     ;; in-memory update         ~5µs
   (sink/persistent-index :sync)     ;; sorted-map + inverted    ~5µs
   (sink/wal-append       :sync)     ;; crash safety             ~50µs
   (sink/git-flush        :async)    ;; background isolate       ~ms
   (sink/embedding        :async)    ;; HNSW update              ~ms
   (sink/local-agents     :async)    ;; other agents on device   ~ms
   (sink/fabric-broadcast :async)])  ;; network/other nodes      ~ms

;; swap! feeds into the pipeline
(defn swap! [atom f & args]
  (let [old @atom
        new (apply f old args)
        delta (run-pipeline write-pipeline old new)]
    (doseq [sink write-sinks]
      (sink/consume sink delta))
    new))
```

The revolutionary part: **adding a new sink changes NOTHING in
application code.** Want to stream changes to a debug UI? Add a
sink. Want to log to an audit trail? Add a sink. Want to broadcast
to 1000 agents? Add a sink. The pipeline doesn't know. The sinks
are just reducing functions.

```
swap! → pipeline (one transform) → fan-out to sinks:

  ┌→ memory     (sync,  µs)   — user sees update
  ├→ index      (sync,  µs)   — queryable
  ├→ WAL        (sync,  µs)   — crash-safe
  ├→ git        (async, ms)   — versioned
  ├→ HNSW       (async, ms)   — similarity-searchable
  ├→ agents     (async, ms)   — local agents notified
  ├→ fabric     (async, ms)   — network nodes notified
  ├→ debug-ui   (async, µs)   — live inspector
  └→ audit-log  (async, µs)   — compliance trail

  Application code: (swap! users conj new-user)
  ZERO awareness of sinks. ZERO fan-out code.
  Add/remove sinks at runtime. Hot-pluggable.
```

### Git Tree Transducers

The git flush sink doesn't just "write to git." It's a
specialized transducer that transforms structural deltas
into git objects:

```clojure
;; Git tree transducer — transforms deltas into git objects
(def git-tree-xf
  (comp
    (map delta->changed-paths)         ;; extract changed trie paths
    (mapcat path->git-blobs)           ;; each changed leaf → git blob
    (map write-blob-to-packfile)       ;; write to mmap'd packfile
    (partition-by :tree-level)         ;; group by tree depth
    (map build-tree-objects)           ;; leaves → trees bottom-up
    (reduce-to-root-hash)))            ;; final root = commit target

;; This runs in the persist isolate
;; Receives 32-byte deltas from main isolate
;; Outputs git objects directly into packfiles
;; No libgit2 overhead for the hot path
;; libgit2 only for cold operations (clone, push, pack gc)
```

Optimized: we write directly to packfile format, not loose
objects. The packfile is mmap'd. Both isolates read from it.
Writes are append-only (new pack segment). Periodic repack
in background. This is FASTER than libgit2's loose object
path because we skip the filesystem overhead entirely.

### Network Micro-Diffs

The fabric sink broadcasts the same structural delta to the
network. Because the delta is content-addressed and minimal:

```
Local change: user added to list
Structural delta: 32 bytes (new root hash + changed path)
Network payload: 32 bytes + changed blob (~200 bytes for a user)
Total: ~232 bytes per change

Cassandra equivalent: entire row replicated + gossip protocol
                      ~1KB minimum + protocol overhead

232 bytes. Over quantum-verified channel. Instant consensus.
```

Multiple consumers on the network:

```
Micro-diff broadcast:
  ├→ Other Homunculus instances    (state sync)
  ├→ Agent swarm                   (shared knowledge)
  ├→ Marketplace index             (discoverability)
  ├→ Backup node                   (redundancy)
  └→ Debug/monitoring dashboard    (observability)

Same 232 bytes. All consumers get the same delta.
Content-addressed: if they already have the blob, skip.
Structural sharing works ACROSS THE NETWORK.
```

---

## Low-Level Graphics: donjure/metal

### The Stack Today (Planned)

```
Phase 9:   Donjure → Flutter widgets → Impeller → Metal/Vulkan
Phase 29:  Donjure → donjure/render → Impeller → Metal/Vulkan
```

Impeller is good. But Impeller is designed for Flutter's use case:
general-purpose UI with text layout, accessibility, scrolling.
For compute-heavy graphics (100k particles, 3D knowledge graphs,
real-time fluid simulation), Impeller is overhead.

### The Ultimate Stack

```
Phase 33 (future): Donjure → donjure/gpu → Metal/Vulkan DIRECT

donjure/gpu
├── metal.dart       — Metal API via dart:ffi (macOS/iOS)
│                      Command buffers, pipelines, textures
│                      Direct control over GPU scheduling
│
├── vulkan.dart      — Vulkan API via dart:ffi (Android/Linux)
│                      Same abstraction, different backend
│
├── shader.dart      — defshader compiler (already built in Phase 9)
│                      Now targets MSL/SPIR-V directly
│                      No GLSL intermediate step
│
├── compute.dart     — defcompute (already built in Phase 12)
│                      Now dispatches to Metal/Vulkan directly
│                      No Flutter compute shader wrapper
│
└── present.dart     — Presents rendered frames to screen
                       Bypasses Flutter's rendering pipeline entirely
                       Direct CAMetalLayer (macOS/iOS)
                       Direct VkSwapchain (Android/Linux)
```

```clojure
;; Direct Metal rendering — no Flutter, no Impeller
(gpu/with-frame [frame]
  ;; Compute pass: physics for 100k particles
  (gpu/compute-pass frame
    (gpu/dispatch particle-update-shader
      :threads 100000
      :buffers {:positions @pos-buffer
                :velocities @vel-buffer
                :dt 0.016}))

  ;; Render pass: draw particles
  (gpu/render-pass frame
    {:clear-color [0 0 0 1]
     :pipeline particle-render-pipeline}
    (gpu/draw-instanced
      :mesh point-mesh
      :instances 100000
      :instance-buffer @pos-buffer)))

;; 100k particles. Compute + render in ONE frame.
;; No Flutter overhead. No Impeller overhead.
;; Pure Metal/Vulkan.
;; 120fps on Apple Silicon. Guaranteed.
```

### When to Use What

```
donjure/flonj:    Standard app UI. Uses Flutter widgets.
                  Text, forms, lists, navigation. Phase 9.

donjure/render:   High-performance UI. Bypasses Flutter widgets.
                  Still uses Impeller. Complex UIs, 2-10x faster.
                  Phase 29.

donjure/gpu:      Raw GPU access. Bypasses Impeller.
                  Particles, simulations, 3D viz, ML inference.
                  100x faster for GPU-bound workloads. Phase 33.

Mix and match: app chrome via flonj, interactive canvas via
render, particle effects via gpu. All in one screen.
```

### Unified with Write Pipeline

The GPU sink is just another sink in the write pipeline:

```clojure
;; Particle positions change via swap!
(swap! particles step-physics dt)

;; The write pipeline fans out:
;;   ├→ memory (persistent data)
;;   ├→ GPU buffer (direct Metal/Vulkan upload)
;;   └→ git (async, for time-travel)
;;
;; The GPU buffer update is a SINK.
;; It receives the structural delta.
;; It uploads ONLY the changed positions to GPU memory.
;; Zero CPU-GPU copy of unchanged data.
;; Persistent data structural sharing → GPU structural sharing.
```

This is the endgame: persistent data structures that exist
simultaneously in CPU memory, GPU memory, git packfiles, and
across the network. ONE write. Multiple substrates. The
transducer pipeline feeds all of them.

None of this requires changing the core. It all EMERGES from
building the core correctly. Which is what we're doing.

## Implementation Order

```
NOW:          Build Donjure. Phase 1-8. Local, single process.
              The four separations are in the architecture.

PHASE 27:     donjure/collab (CRDT, already planned)
              First distributed capability.

PHASE 33:     donjure/gpu
              Direct Metal/Vulkan. Bypass Impeller for
              compute-heavy graphics. Unified with write pipeline.

POST-v1:      Unified write pipeline
              Replace fan-out code with transducer + sinks.
              Hot-pluggable sinks. Zero application code changes.

POST-v1:      donjure/fabric
              Route transducers and effects across nodes.
              Content-addressable sync via structural deltas.
              Micro-diff broadcasting (232 bytes per change).
              
POST-v1:      Quantum integration
              When hardware matures. Drop-in: quantum-verified
              hashes for the content-addressable layer.

ONGOING:      Self-improvement loop
              Already designed in Homunculus evolution cycle.
              Self-hosting (Core-v2) amplifies it.
```

---

## The Sentence

Donjure is not an interpreter. It's not a platform. It's not a
framework. It's not even a language.

**Donjure is a substrate for computation that can perceive itself,
modify itself, distribute itself, verify itself, and evolve —
across any transport, any storage, any execution environment,
any point in time.**

The transducer is the atom of thought.
The effect is the atom of action.
The hash is the atom of truth.
The persistent value is the atom of time.

Together: a fabric that thinks.
