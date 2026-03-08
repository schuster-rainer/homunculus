# Donjure/Git: Git Object Store as Universal Persistence Layer

## The Core Insight

Git's internal object store and Donjure's persistent data structures
are the same thing built at different abstraction levels.

```
Git Object Store:                 Donjure Persistent Data:
═══════════════                   ══════════════════════
blob   = bytes → sha1             value  = data → content-hash
tree   = [(name, hash)] → sha1    map    = [(key, val-hash)] → content-hash
commit = tree + parent → sha1     snapshot = namespaces + atoms → content-hash
ref    = pointer to commit        atom   = pointer to current value
branch = named ref                worktree = named snapshot branch
tag    = named commit             version  = named snapshot

THEY ARE THE SAME DATA MODEL.
```

We don't serialize Donjure state to Git. We don't export snapshots
as EDN files and commit them. **Donjure values ARE Git objects.**
The PersistentHashMap IS a Git tree. The atom value IS a Git blob.
The snapshot IS a Git commit.

## Critical: Two Separate Git Repositories

Donjure uses Git for app state. Your source code is ALSO in Git.
These MUST be completely separate repositories.

```
~/projects/homunculus/                          ← SOURCE CODE REPO
├── .git/                                       ← your code, your commits
├── lib/donjure/                                ← Donjure engine source
├── test/
├── Donjure-SPEC.md
└── pubspec.yaml

~/Library/Application Support/homunculus/state/  ← DONJURE STATE REPO
├── .git/                                       ← app state, snapshots
├── namespaces/                                 ← defs as git trees
├── atoms/                                      ← atom values as blobs
├── indexes/                                    ← persistent sorted maps
├── wal.log                                     ← write-ahead log
└── meta/                                       ← provenance, eval history
```

Different `.git/` directories. Different remotes. Different histories.
Donjure NEVER writes to the source code repo. Even if the engine
crashes, your code is safe.

The state repo lives in the OS application data directory:
- macOS: `~/Library/Application Support/homunculus/state/`
- iOS: `NSDocumentDirectory`
- Android: `getApplicationDocumentsDirectory()`
- Linux: `~/.local/share/homunculus/state/`

```dart
class DonjureEngine {
  late final String stateRepoPath;

  Future<void> init() async {
    final appDir = await getApplicationSupportDirectory();
    stateRepoPath = '${appDir.path}/homunculus/state';
    // Initialize git repo here if it doesn't exist
    // NEVER touches the project source directory
  }
}
```

Worktrees for parallel evolution are inside the state repo:
```
state/
├── .git/                  ← shared object store
└── worktrees/
    ├── evolve-v1/         ← LLM attempt 1
    ├── evolve-v2/         ← LLM attempt 2
    └── evolve-v3/         ← LLM attempt 3
```

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                    Donjure Runtime                     │
│                                                       │
│  ┌──────────────────────────────────────────────┐     │
│  │              Hot Tier (Memory)                │     │
│  │                                              │     │
│  │  PersistentVector, HashMap, HashSet          │     │
│  │  Atoms, Watches, Namespaces                  │     │
│  │  In-memory, fast, garbage collected          │     │
│  │                                              │     │
│  │  Content-hashes computed lazily              │     │
│  └─────────────────────┬────────────────────────┘     │
│                        │ flush (async, in isolate)    │
│  ┌─────────────────────▼────────────────────────┐     │
│  │           Warm Tier (mmap'd Packfiles)       │     │
│  │                                              │     │
│  │  Git packfiles memory-mapped via libgit2     │     │
│  │  Read: pointer dereference (µs)              │     │
│  │  Write: append to loose objects              │     │
│  │  OS manages page cache automatically         │     │
│  │                                              │     │
│  │  Index: hash → offset in packfile            │     │
│  └─────────────────────┬────────────────────────┘     │
│                        │ gc/pack (periodic)           │
│  ┌─────────────────────▼────────────────────────┐     │
│  │           Cold Tier (Git Repository)          │     │
│  │                                              │     │
│  │  .git/objects/ — full history                │     │
│  │  .git/refs/ — branches, tags                 │     │
│  │  Packfiles for older objects                 │     │
│  │  Can be pushed to remotes                    │     │
│  │                                              │     │
│  │  git log = complete app evolution history     │     │
│  │  git diff = what changed between any states  │     │
│  │  git clone = replicate entire app + state    │     │
│  └──────────────────────────────────────────────┘     │
└──────────────────────────────────────────────────────┘
```

## The Object Mapping

### Blob = Leaf Value

Every leaf value in Donjure becomes a Git blob.

```
Donjure:  42, "hello", :keyword, true, nil
          → serialize to EDN bytes
          → sha256(bytes) = content-hash
          → store as git blob

Git:      echo -n "42" | git hash-object --stdin
          → e.g. "a1b2c3d4..."
```

Small values (numbers, keywords, short strings) are interned
in memory and only flushed when part of a larger structure that
gets committed.

### Tree = Persistent Collection

A PersistentHashMap node maps directly to a Git tree entry.

```
Donjure:  {:name "Alice" :age 30 :active true}

Git tree:
  active  blob  → sha256("true")
  age     blob  → sha256("30")
  name    blob  → sha256("Alice")

The tree hash = content-hash of the map.
Two maps with same content = same tree hash = stored once.
```

A PersistentVector maps to a tree of numbered entries:

```
Donjure:  [10 20 30]

Git tree:
  0000  blob  → sha256("10")
  0001  blob  → sha256("20")
  0002  blob  → sha256("30")

For vectors with >32 elements, subtrees represent trie nodes:
  node-0/
    0000  blob
    0001  blob
    ...
  node-1/
    0000  blob
    ...
```

Structural sharing: when you `(conj v 40)`, only the changed
trie path becomes new tree objects. All shared nodes point to
the same existing tree objects.

### Commit = Snapshot

```
Donjure snapshot:
  namespaces: {user: {x: 42, add: <fn>}, my.app: {users: <atom>}}
  atoms: {users: [{:name "Alice"}]}
  eval-count: 47

Git commit:
  tree → root tree containing:
    namespaces/
      user/
        x        blob → "42"
        add      blob → "(fn [a b] (+ a b))"  ;; source form
      my.app/
        users    tree → atom reference
    atoms/
      users      blob → "[{:name \"Alice\"}]"  ;; current value
    meta/
      eval-count blob → "47"
      timestamp  blob → "2025-03-07T18:30:00Z"
  parent → previous snapshot commit
  message → "eval #47: (swap! users conj {:name \"Bob\"})"
```

### Ref = Atom / Current State

```
Git ref:              Donjure:
═══════               ════════
refs/heads/main       → current app snapshot (latest commit)
refs/heads/evolve/v1  → evolution branch 1
refs/heads/evolve/v2  → evolution branch 2
refs/tags/stable      → last known stable snapshot
refs/atoms/users      → current value of users atom (lightweight)
```

### Worktrees = Parallel Evolution

Git worktrees allow multiple checked-out branches simultaneously.
Each worktree is a separate directory with its own HEAD, but sharing
the same object store.

```
app.git/                          ← shared object store
├── worktrees/
│   ├── main/                     ← current app state
│   │   └── .git → ../../app.git
│   ├── evolve-login-v1/          ← LLM attempt 1
│   │   └── .git → ../../app.git
│   ├── evolve-login-v2/          ← LLM attempt 2
│   │   └── .git → ../../app.git
│   └── evolve-login-v3/          ← LLM attempt 3
│       └── .git → ../../app.git

All worktrees share the SAME object store.
A 10MB app state with 5 worktrees ≠ 50MB.
It's ~10.5MB because structural sharing in git trees.
```

In Donjure:

```clojure
;; Create parallel evolution branches
(git/worktree-create "evolve/login-v1" @current-snapshot)
(git/worktree-create "evolve/login-v2" @current-snapshot)
(git/worktree-create "evolve/login-v3" @current-snapshot)

;; Each runs in its own isolate with its own engine
;; But they share the git object store
;; So structural sharing works ACROSS worktrees

;; Score and pick winner
(let [results (pmap score-variant
               ["evolve/login-v1" "evolve/login-v2" "evolve/login-v3"])
      winner  (max-by :score results)]
  (git/merge "main" (:branch winner))
  (git/worktree-remove "evolve/login-v1")
  (git/worktree-remove "evolve/login-v2")
  (git/worktree-remove "evolve/login-v3"))
```

## Performance Layer

### The Problem

Git is designed for source code repositories with occasional commits.
Donjure might commit state every second (or faster). Raw git
operations would be too slow.

### The Solution: Three-Tier Storage

**Tier 1: In-Memory (hot, microseconds)**

Normal Donjure persistent data structures in Dart memory.
This is what the interpreter works with.
Content-hashes are computed lazily and cached.
No disk IO for normal operations.

```dart
class PersistentHashMap implements ContentAddressable {
  // Normal persistent data operations — all in memory
  PersistentHashMap assoc(Object key, Object value) { ... }
  Object? get(Object key) { ... }

  // Content hash — lazy, cached
  @override
  late final String contentHash = _computeContentHash();

  // Dirty flag — has this been flushed to git?
  bool _flushedToGit = false;
}
```

**Tier 2: Memory-Mapped Packfiles (warm, microseconds)**

Recent git objects in packfiles that are memory-mapped via libgit2.
The OS manages the page cache — frequently accessed pages stay in RAM.
Reading a value by hash is a single mmap pointer dereference.

```dart
class GitObjectStore {
  // libgit2 via dart:ffi
  final LibGit2 _lib;
  final Pointer<git_repository> _repo;

  // Read: hash → bytes (mmap'd, µs)
  Uint8List? readObject(String hash) {
    final oid = _lib.oidFromHex(hash);
    final obj = _lib.objectLookup(_repo, oid);
    return obj?.data;  // points into mmap'd packfile
  }

  // Write: bytes → hash (append to loose objects)
  String writeObject(Uint8List data) {
    return _lib.createBlob(_repo, data);
  }
}
```

**Tier 3: Packed Git Repository (cold, milliseconds)**

Full git history. Older objects are packed (delta-compressed).
Can be cloned, pushed, fetched. The full evolution history
of the app.

### Flush Strategy

```
Normal operation:
  All mutations happen in Tier 1 (memory only).
  Fast. No IO.

Periodic flush (e.g. every 1s or on idle):
  Background isolate walks dirty objects.
  Writes new objects to git loose object store.
  Creates a new commit pointing to current state.
  Fast: only writes CHANGED objects (structural sharing).

Periodic pack (e.g. every 5 min or on app background):
  Git gc packs loose objects into packfiles.
  Delta compression shrinks storage.
  Old packfiles get mmap'd for fast reads.

On app start:
  Load latest commit from git.
  Materialize Tier 1 objects from Tier 2 (mmap'd reads).
  Fast: only materialize what's accessed (lazy).
```

### Index for Fast Queries

Git's native index is designed for file paths, not arbitrary queries.
We add a lightweight index layer:

```
.git/donjure/
├── index.db              ← SQLite for fast lookups
│   ├── symbols           ← namespace.symbol → commit, tree-hash
│   ├── atoms             ← atom-id → current value hash
│   ├── provenance        ← eval-id → provenance record
│   ├── tags              ← user tags on snapshots
│   └── search            ← FTS index on function source
│
├── cache/                ← hot object cache
│   ├── recent-atoms.bin  ← last N atom values (avoid git lookup)
│   └── namespace-map.bin ← current namespace → tree-hash map
```

SQLite is the index. Git is the storage. They complement each other:
- "What is the current value of atom X?" → SQLite index → O(1)
- "Give me the full state at commit ABC" → Git object store → O(tree-depth)
- "When did function render-home change?" → SQLite provenance → O(log n)
- "Show me the diff between v42 and v47" → Git tree diff → O(changed)

### Memory-Mapped Files

On macOS/Linux, libgit2 uses mmap for packfile access:

```
Packfile (100MB on disk):
  ┌──────────────────────────────────────┐
  │ Object 1 │ Object 2 │ ... │ Object N │
  └──────────────────────────────────────┘
       ↑           ↑
       │           │
  mmap window   mmap window
       │           │
  ┌────┴───┐  ┌───┴────┐
  │ Tier 2 │  │ Tier 2 │
  │  Read  │  │  Read  │
  └────────┘  └────────┘

The OS manages which pages are in physical RAM.
Hot objects (recent state) stay cached.
Cold objects (old history) get paged out.
No manual cache management needed.
Reading a git object = pointer dereference + possible page fault.
```

On Apple Silicon with unified memory, this is especially efficient
because mmap'd pages are in the same memory space as the GPU.

## donjure/git API

```clojure
(ns my.app
  (:require [donjure.git :as git]))

;; The git store is initialized automatically
;; Every atom change is tracked
;; Commits happen in the background

;; Manual commit (with message)
(git/commit! "Added user profile feature")

;; History
(git/log)
;; → [{:hash "abc123" :message "eval #47" :timestamp ...}
;;    {:hash "def456" :message "eval #46" :timestamp ...}
;;    ...]

(git/log :limit 10)                    ;; last 10
(git/log :since #inst "2025-03-01")    ;; since date
(git/log :path "atoms/users")          ;; changes to specific atom

;; Diff between any two points in time
(git/diff "abc123" "def456")
;; → {:added   [:my.app/new-fn]
;;    :removed []
;;    :changed [:my.app/users]     ;; atom value changed
;;    :details {:my.app/users {:before [...] :after [...]}}}

;; Checkout — restore any previous state
(git/checkout "abc123")              ;; by commit hash
(git/checkout "2025-03-01T10:00")    ;; by timestamp
(git/checkout :tags/stable)          ;; by tag

;; Branches
(git/branch "experiment/new-layout")
(git/switch "experiment/new-layout")
(git/merge "main" "experiment/new-layout")

;; Worktrees — parallel evolution
(git/worktree-create "evolve/v1")
(git/worktree-create "evolve/v2")
(git/worktree-list)
(git/worktree-remove "evolve/v1")

;; Tags — mark important snapshots
(git/tag! "v1.0-stable" "First stable release")
(git/tag! "pre-refactor" "Before big UI change")

;; Remote — share, backup, collaborate
(git/remote-add "origin" "git@github.com:user/myapp-state.git")
(git/push "origin" "main")
(git/pull "origin" "main")
(git/clone "git@github.com:other/their-app.git" "fork/")

;; Low-level object access
(git/read-object "sha256:abc123")    ;; → raw bytes
(git/write-object bytes)              ;; → hash
(git/tree-entries "sha256:def456")   ;; → [{:name :type :hash}]
```

## Time Travel: 100% Complete

With git as the persistence layer, time travel is not approximate.
It is **exact and total**.

```clojure
;; Every atom value change is a commit
;; Every eval is recorded
;; The entire app state at any point in time can be restored

;; "Show me the app exactly as it was last Tuesday at 3pm"
(git/checkout "2025-03-04T15:00")
;; → ENTIRE app state restored: all atoms, all defs, all UI
;; → Not just the code. The DATA too.

;; "Replay the last hour of changes"
(def hour-history (git/log :since (minus-hours (now) 1)))
(doseq [commit hour-history]
  (git/checkout (:hash commit))
  (Thread/sleep 100)  ;; watch the app evolve in fast-forward
  )

;; "When exactly did users atom get corrupted?"
(git/bisect
  :good "2025-03-04T10:00"
  :bad  "2025-03-04T15:00"
  :test (fn [] (every? :name @users)))  ;; test predicate
;; → "Corruption introduced at commit xyz789, eval #234,
;;    by LLM call call-abc, which ran (map :Name users)
;;    instead of (map :name users)"
;; PROVENANCE + GIT = complete forensics
```

## Data Migration via LLM

When the app code evolves but the data format changes:

```clojure
;; Old schema (v1):
;; {:name "Alice" :age 30}

;; New schema (v2):
;; {:first-name "Alice" :last-name "" :birth-year 1995}

;; The LLM can migrate data between versions:
(defn migrate-user-v1->v2 [old-user]
  {:first-name (:name old-user)
   :last-name  ""
   :birth-year (- 2025 (:age old-user))})

;; But here's the real power:
;; OLD data + OLD code still work in their old commit.
;; NEW data + NEW code work in the new commit.
;; You can VIEW old data with old code (time travel)
;; AND view old data THROUGH new code (migration)

(defn view-historical-users [commit-hash]
  (let [old-snap    (git/read-snapshot commit-hash)
        old-users   (get-in old-snap [:atoms :users])
        ;; Ask LLM to figure out migration if schemas differ
        current-spec (spec/get User)
        migrated    (if (spec/valid? current-spec (first old-users))
                      old-users  ;; compatible, no migration needed
                      (agent/ask data-migrator
                        {:from old-users
                         :to-spec current-spec}))]
    migrated))

;; Even more powerful: auto-migrate on checkout
(git/checkout "2025-01-15"
  :migrate true
  :target-schema current-specs)
;; → restores old state BUT migrates data to current schema
;; → you see January's data in today's UI
```

## What This Enables

### 1. Zero-Loss Persistence

Every atom `swap!` is eventually a git commit. The app state
is ALWAYS fully persisted. Crash? Restart from latest commit.
Battery dies? State is on disk.

There is no "save" button. There is no "unsaved changes."
The app state and git repository are the same thing.

### 2. Free Collaboration

Two developers working on the same app:
```
Developer A:  git push origin main
Developer B:  git pull origin main
              → receives A's state changes
              → merges with their own
              → both have same app state
```

This is git collaboration, but for app STATE, not just code.

### 3. Fork Any App

```bash
git clone git@github.com:alice/her-app-state.git my-fork
cd my-fork
donjure run  # → running alice's app with her data
# modify, evolve, push to your own remote
```

You don't just fork code. You fork the entire app INCLUDING
its evolved state, trained LoRAs, and configuration.

### 4. Efficient Storage

```
Naive persistence:
  1000 snapshots × 5MB each = 5GB

Git persistence:
  1000 snapshots with structural sharing
  + delta compression in packfiles
  ≈ 50MB (100x compression)

Because: consecutive snapshots differ by <1%.
Git delta compression exploits this perfectly.
```

### 5. Standard Tooling

The app state repository is a normal git repository:
- `git log` shows evolution history
- `git diff` shows changes between states
- `git blame` shows who/what changed each value
- `git bisect` finds regressions
- GitHub/GitLab can host it
- CI/CD can test against it

## Implementation: libgit2 via dart:ffi

```dart
// Native binding to libgit2
class LibGit2Binding {
  late final DynamicLibrary _lib;

  // Core operations
  Pointer<git_repository> openRepo(String path);
  String createBlob(Pointer<git_repository> repo, Uint8List data);
  String createTree(Pointer<git_repository> repo, List<TreeEntry> entries);
  String createCommit(Pointer<git_repository> repo, String treeHash,
                      String? parentHash, String message);
  Uint8List? readBlob(Pointer<git_repository> repo, String hash);
  List<TreeEntry> readTree(Pointer<git_repository> repo, String hash);

  // Refs
  void updateRef(Pointer<git_repository> repo, String name, String hash);
  String? resolveRef(Pointer<git_repository> repo, String name);

  // Worktrees
  void createWorktree(Pointer<git_repository> repo, String name, String branch);
  void removeWorktree(Pointer<git_repository> repo, String name);

  // Pack
  void gc(Pointer<git_repository> repo);
}
```

The flush isolate runs in the background:

```dart
class GitFlushIsolate {
  // Receives dirty objects from main isolate
  // Writes them to git as loose objects
  // Creates commits periodically
  // Runs gc/pack when idle

  void flush(Map<String, Object> dirtyObjects) {
    for (final entry in dirtyObjects.entries) {
      final hash = _lib.createBlob(_repo, serialize(entry.value));
      _index.update(entry.key, hash);
    }
    _lib.createCommit(_repo, _buildTree(), _lastCommit, 'auto-save');
  }
}
```

## Commit Frequency vs Performance

### Write-Ahead Log (WAL) — Zero-Loss Guarantee

Git flush happens every 1-5 seconds. But crashes between flushes
would lose state. The WAL prevents this:

```
Every atom change:
  1. Persistent data update in memory     ~5µs
  2. WAL append (sequential disk write)   ~50µs
  3. Index update (SQLite)                ~500µs
  
  Sync total: ~555µs — user sees update in <1ms
  Crash safety: WAL guarantees zero loss

Periodic git flush (every 1-5s):
  1. Batch all WAL entries since last flush
  2. Write changed objects to git
  3. Create commit
  4. Truncate WAL
  
After crash + restart:
  1. Load latest git commit    ~10ms
  2. Replay WAL entries        ~1ms per 100 ops
  3. State is EXACTLY as before crash
  Loss: ZERO
```

WAL format (append-only file):
```
#1  {:op :swap! :atom :users :args [{:name "Alice"}] :t T1}
#2  {:op :reset! :atom :counter :val 42 :t T2}
#3  {:op :def :sym render-home :val "(fn [] ...)" :t T3}
```

WAL is tiny (truncated on every git flush). Typical size: <100KB.
Append-only writes are the fastest possible disk IO pattern.

### Atom Persistence Flags

Not all state needs persistence. Animations, tooltips, keyboard
focus — these are ephemeral.

```clojure
;; Application state — always persisted (default)
(def users (atom []))                              ;; persisted
(def settings (atom {:theme :dark}))               ;; persisted

;; UI view state — opt-in
(def scroll-position (atom 0 :persist true))       ;; persisted
(def selected-tab (atom :home :persist true))      ;; persisted

;; Ephemeral — explicitly not persisted
(def text-input (atom "" :persist false))           ;; not persisted
(def animation-progress (atom 0.0 :persist false))  ;; not persisted
```

Rule: persist what the user expects after restart.
Don't persist what's forgotten after one frame.

### Lazy Materialization for Large State

For small state (<20MB): materialize everything on startup.
For large state (>20MB): lazy proxies backed by mmap.

```
10k items (2MB):   full load on startup    ~20ms    ✓
100k items (20MB): full load on startup    ~200ms   ✓ but noticeable
1M items (200MB):  lazy load on access     ~22ms startup, page fault on access

Lazy strategy:
  1. Load HEAD commit + tree structure     ~5ms
  2. Create lazy proxies for large atoms   ~1ms
  3. Proxy backed by mmap'd packfile       
  4. Access triggers transparent page fault
  5. OS manages which pages stay in RAM
  
  (nth all-users 50000)
  → proxy detects index 50000 not materialized
  → reads from mmap'd packfile (Tier 2)
  → ~5µs (OS page cache hit) or ~100µs (page fault)
  → transparent to calling code
```

### Cold Start Performance

```
Step                              Time
══════════════════════            ══════
1. Open git repo (libgit2)       ~10ms
2. Read HEAD commit              ~1ms
3. Create lazy proxies           ~1ms
4. Replay WAL                    ~1ms
5. Open SQLite indexes           ~5ms
6. Render first frame            ~16ms
────────────────────────────────────────
Total: ~34ms (under 3 frames at 60fps)

State loss: ZERO (WAL guarantee)
Works for any state size (lazy loading)
```

### Adaptive Commit Strategy

```
Idle:         Commit every 1s
Active:       Commit every 5s (batch changes)
Heavy load:   Commit every 30s (bigger batches)
Background:   Final commit on app background
Terminate:    Final commit on app terminate

WAL protects between commits: zero loss regardless of strategy.
Each commit only writes CHANGED objects (structural sharing).
```

## What Phase Is This?

This is not a late-stage feature. This is **core infrastructure**
that should be built alongside Phase 3 (persistent data structures)
and Phase 7 (snapshots).

```
Phase 3:  Persistent data structures get ContentAddressable trait
Phase 3b: donjure/git — Git Object Store as persistence backend
          libgit2 binding via dart:ffi
          Blob/Tree/Commit mapping
          Background flush isolate
          SQLite index

Phase 7:  Snapshots use git commits directly
          env/snapshot = git commit
          env/restore = git checkout
          env/diff = git diff (tree comparison)

Phase 18: Time-travel debugger reads git log
Phase 24: Multi-user evolution uses git worktrees
Phase 25: Marketplace uses git clone/push
Phase 27: Collaboration uses git remotes
```

Everything we already designed for snapshots, time travel,
collaboration, and marketplace — it all falls out naturally
from having git as the persistence layer. We don't build these
features separately. They ARE git operations with a Donjure API.

---


## Query & Index Layer: donjure/store

### The Revolution: Indexes ARE Persistent Data

Most databases separate data and indexes. Data changes, indexes
get updated separately. Two worlds, two WALs, two consistency
concerns.

In Donjure, indexes are persistent data structures — just like
vectors and maps. A B-tree index is a PersistentSortedMap. An
inverted index is a PersistentHashMap of tokens to document sets.
They live in Git alongside the data. They are versioned together.
Time-travel restores BOTH data AND indexes. No rebuilds ever.

```
Traditional:                    Donjure:
Data in Git                     Data in Git
Index in SQLite                 Index in Git (persistent data!)
Two WALs                        One WAL
Rebuild index after clone       Clone = data + indexes ready
Time-travel = rebuild index     Time-travel = checkout (instant)
SQLite dependency               Zero external dependency
Index write: ~500µs (SQLite)    Index write: ~5µs (persistent map)
Range query: ~100µs (SQLite)    Range query: ~10µs (persistent sorted-map)
```

### Architecture

```
MAIN ISOLATE                         PERSIST ISOLATE
════════════                         ═══════════════
swap! users                          
  → PersistentVector update  ~5µs    
  → PersistentSortedMap idx  ~5µs    
  → WAL append               ~50µs   
  → Watch fire → UI render   ~1µs    
  → Send delta (32 bytes)   ──────→  Receive delta
                                       → Read changed nodes (mmap)
  Total sync: ~61µs                    → Write new git objects
  Crash-safe: YES (WAL)               → Create commit
  Indexed: YES (persistent)            → Update HNSW (~10ms)
                                       → Compute embeddings (~50ms)
                                     Main Isolate NEVER blocked.

SHARED via mmap:
  Git packfiles read by both isolates (zero-copy).
  CoW pages on macOS via mach_vm_remap.
```

### Structural Delta Streaming

Dart Isolates don't share memory. Copying large values is expensive.
But with content-addressable data, we send only the new root hash:

```dart
// BAD: copies 10,000 users between isolates (~1ms)
persistIsolate.send(newUsersVector);

// GOOD: sends 32-byte structural delta (~1µs)
persistIsolate.send(StructuralDelta(
  atom: 'users',
  oldRootHash: 'sha:abc123',
  newRootHash: 'sha:def456',
  changedPaths: [['node-3', 'leaf-47']],
));
// Persist Isolate reads changed nodes from shared mmap.
// No data copying. Just "what changed and where."
```

### Copy-on-Write Memory Pages (Apple Silicon)

On macOS/iOS, `mach_vm_remap` maps memory pages into another
address space without copying — OS-level structural sharing:

```
Normal send:      memcpy(src, dst, size)   O(size)  ~1ms for 1MB
CoW remap:        mach_vm_remap(page)      O(1)     ~1µs for ANY size

Page shared until one side writes → only that 4KB page copied.
Perfect for persistent data — we rarely mutate pages.
```

Platform-specific: macOS/iOS via dart:ffi → mach_vm_remap.
Linux: fork() + CoW. Android: ashmem shared regions.

### Five Index Types (All Persistent Data except HNSW)

**1. PersistentSortedMap — Range Queries (O(log n))**

Red-Black tree as persistent data. Ported from Clojure's
PersistentTreeMap. Updates return new tree, >99% shared.

```clojure
(def age-index (sorted-map))
(def age-index-2 (assoc age-index 30 #{:user-alice}))
;; age-index still empty. Structural sharing.

(subrange age-index-2 25 40)  ;; ~10µs. Pure memory.

;; INDEX IS VERSIONED WITH DATA.
;; git checkout "last Tuesday" → data AND indexes from Tuesday.
;; No rebuild. Ever.
```

**2. Persistent Inverted Index — Full-Text Search (O(log n))**

PersistentHashMap of tokens → PersistentHashSet of document IDs.

```clojure
(store/search "login error")  ;; ~100µs. Persistent data. Versioned.
```

**3. HNSW Vector Index — Similarity Search (O(log n))**

In-memory only (graph structure doesn't benefit from persistence).
Rebuilt from git on cold start (~5s for 100k embeddings).

```clojure
(store/similar "user profile page" :k 5)  ;; ~2ms for 100k vectors
```

**4. Materialized Aggregates — O(1) Reads**

```clojure
(store/defaggregate :stats/active-users
  (fn [_] (store/count-where {:active true})))
@:stats/active-users  ;; → 47, instant
```

**5. Knowledge Graph — Relationship Traversal (O(edges))**

Implicit from environment. Not a separate store.

```clojure
(graph/connected :render-home)         ;; everything it touches
(graph/impact :users)                  ;; what breaks if users changes
(graph/context :render-home :depth 2)  ;; 2-hop for LLM context
(graph/causal-chain @broken-value)     ;; provenance + deps
```

### Performance Summary

```
Operation                    Target     Improvement vs SQLite
═══════════════              ══════     ════════════════════
swap! total sync             ~61µs      9x faster (was ~555µs)
Range query                  ~10µs      10x faster
Full-text search             ~100µs     10x faster
Vector similarity (100k)     ~2ms       same (HNSW)
Aggregation read             ~1µs       same
Graph traversal              ~50µs      new capability
Cold start                   ~34ms      same
Crash recovery               0 loss     same
Time-travel indexes          instant    ∞ faster (was: rebuild)
Dependencies                 libgit2    -1 (no SQLite)
```

### donjure/store API

```clojure
(ns my.app
  (:require [donjure.store :as store]))

;; Key-value (PersistentHashMap, no separate KV store)
(store/get :users "user-42")
(store/put! :users "user-42" {:name "Alice" :age 30})

;; Range queries (PersistentSortedMap)
(store/where {:active true :age [> 30]})
(store/count-where {:active true})

;; Full-text search (persistent inverted index)
(store/search "login error handling")
(store/search-source "defn.*render")

;; Vector similarity (HNSW in-memory)
(store/similar "user profile page" :k 5)

;; Indexes (persistent sorted maps)
(store/create-index :users [:active :age])

;; Aggregates
(store/defaggregate :stats/active-users
  (fn [_] (store/count-where {:active true})))

;; Knowledge Graph (implicit from environment)
(graph/connected :render-home)
(graph/impact :users)
(graph/context :render-home :depth 2)
(graph/causal-chain @broken-value)

;; All in git. All versioned. All persistent data.
;; Clone → indexes come with data (except HNSW, rebuilt in ~5s).
;; Time-travel → indexes travel with data (instant).
```
