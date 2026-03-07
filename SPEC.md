# FlutterLisp: Self-Evolving LLM-Driven Flutter Runtime

## Vision

A Flutter app where the LLM operates at two levels:

**Level 1 — Lisp:** Generates UI, logic, and state as s-expressions. Eval is
instant. No compile step. This is where the user-facing work happens.

**Level 2 — Dart:** When the Lisp layer hits a missing binding, the LLM edits
the actual Dart source code — adds imports, writes bindings, pulls pub.dev
packages — saves the Lisp state, triggers hot reload, and continues exactly
where it left off. If the Dart code has errors, the LLM reads the error,
fixes it, reloads again.

The app starts with zero widget bindings. The LLM writes every binding
itself, on demand, as it needs them. The app grows organically from nothing.

---

## Why This Works

- Hot reload preserves Dart VM state (~200ms, no state loss)
- Hot restart replays `current.lisp` (full state recovery from file)
- The LLM can read Dart compiler errors and fix its own code
- `.lisp` files are the continuity mechanism across reloads
- For production: freeze accumulated bindings, ship AOT, Lisp keeps working

---

## How It Compares

| | GenUI | Traditional | FlutterLisp |
|---|---|---|---|
| Widget knowledge | Explicit JSON catalog | Developer writes code | LLM writes bindings on demand |
| New widget | Can't | Developer adds it | LLM adds it, hot reloads |
| New package | Can't | Developer adds it | LLM adds it, hot reloads |
| Logic | None | Developer writes | LLM writes in Lisp |
| Interaction latency | API round-trip | Zero | Zero (Lisp) or ~200ms (reload) |
| State continuity | None | Manual | Auto (dehydrate/rehydrate .lisp) |
| Self-healing | No | No | Yes (LLM reads errors, fixes, reloads) |

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│                    Flutter App                        │
│                                                      │
│  ┌────────────────────────────────────────────────┐  │
│  │  Level 1: Lisp Runtime                         │  │
│  │                                                │  │
│  │  LispEngine.eval(source) → Widget              │  │
│  │  State atoms → ValueNotifier → reactive UI     │  │
│  │  Instant. No compile.                          │  │
│  └──────────────────────┬─────────────────────────┘  │
│                         │                            │
│            "unknown function: data-table"            │
│                         │                            │
│  ┌──────────────────────▼─────────────────────────┐  │
│  │  Level 2: Dart Self-Modification               │  │
│  │                                                │  │
│  │  LLM edits widget_bindings.dart                │  │
│  │  LLM edits pubspec.yaml                        │  │
│  │  SessionStore.autoSave()                       │  │
│  │  Hot reload / hot restart                      │  │
│  │  SessionStore.replay() → back to where we were │  │
│  └────────────────────────────────────────────────┘  │
│                                                      │
│  ┌────────────────────────────────────────────────┐  │
│  │  MCP Server (mcp_dart)                         │  │
│  │  Tools for both levels + dynamic registration  │  │
│  └────────────────────────────────────────────────┘  │
│                                                      │
│  ┌────────────────────────────────────────────────┐  │
│  │  Session Persistence (.lisp on device)         │  │
│  │  Dehydrate before reload, rehydrate after      │  │
│  └────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────┘
```

---

## The Self-Evolution Loop

```
1. User: "Build me a sortable data table"

2. LLM generates Lisp:
   (scaffold :body (center (data-table :columns (...) :rows (...))))

3. Engine: "unknown function: data-table"

4. LLM switches to Level 2:
   a. Edits lib/widgets/widget_bindings.dart:
      - Adds DataTable binding (~10 lines)
   b. Saves current.lisp (dehydrate)
   c. Triggers hot reload

5. App reloads (~200ms)
   - Hot reload: Dart VM state preserved, Lisp env survives
   - Hot restart: boot sequence replays current.lisp

6. LLM retries the Lisp expression:
   (scaffold :body (center (data-table :columns (...) :rows (...))))
   ✓ Renders

If step 4a has a Dart error:
   4a'. LLM reads the compiler error
   4a''. LLM fixes the Dart code
   4a'''. Hot reload again
   → repeat until it works
```

For pub.dev packages:

```
1. LLM needs fl_chart for a line chart

2. LLM switches to Level 2:
   a. Edits pubspec.yaml: adds fl_chart dependency
   b. Runs: flutter pub get
   c. Edits widget_bindings.dart: adds LineChart binding
   d. Saves current.lisp
   e. Triggers hot restart (new dependency requires restart)

3. App restarts, replays current.lisp
   ✓ LineChart available
```

---

## Package Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  anthropic_sdk_dart: ^0.9.0       # Claude API with streaming
  mcp_dart: ^0.9.0                 # MCP server + dynamic tool registration
  path_provider: ^2.1.0            # Writable documents directory

dev_dependencies:
  flutter_test:
    sdk: flutter
```

Lisp interpreter vendored: nukata/lisp-in-dart in `lib/engine/nukata/`.

No other widget packages at start. The LLM adds them as needed.

---

## Module Structure

```
lib/
├── main.dart                          # App entry, engine init, MCP startup
│
├── engine/
│   ├── lisp_engine.dart               # Abstract interface
│   ├── nukata/                        # Vendored nukata/lisp-in-dart
│   │   ├── lisp.dart                  # Original interpreter
│   │   └── nukata_engine.dart         # LispEngine wrapper (~50 lines)
│   └── prompt_fragments/
│       └── nukata.md                  # Dialect-specific syntax
│
├── widgets/
│   ├── widget_bindings.dart           # LLM-managed: starts nearly empty
│   ├── state_atoms.dart               # def!, deref, swap!, reset!, watch
│   └── stream_evaluator.dart          # Buffer LLM tokens, eval on complete
│
├── persistence/
│   └── session_store.dart             # Save/load/replay .lisp files
│
├── mcp/
│   ├── server.dart                    # MCP server setup
│   └── tools/
│       ├── eval_tool.dart             # Eval s-expression
│       ├── state_tool.dart            # Get/set atoms
│       ├── dart_edit_tool.dart        # Edit Dart source files
│       ├── reload_tool.dart           # Trigger hot reload / restart
│       ├── pubspec_tool.dart          # Add dependencies
│       ├── register_tool.dart         # Dynamic MCP tool registration
│       ├── screenshot_tool.dart       # Capture widget tree
│       └── session_tools.dart         # Save, load, list, export sessions
│
├── llm/
│   ├── claude_client.dart             # Streaming API wrapper
│   ├── system_prompt.dart             # Minimal syntax + self-evolution rules
│   └── session.dart                   # Conversation history
│
└── ui/
    ├── canvas_screen.dart             # Renders LLM-generated widgets
    ├── chat_panel.dart                # User chat input
    └── inspector_panel.dart           # Live state viewer
```

Note: `widget_bindings.dart` starts with minimal scaffolding. The LLM writes
its contents. This is the file that grows as the app evolves.

---

## Core Interface

### LispEngine (engine/lisp_engine.dart)

```dart
abstract class LispEngine {
  String get name;
  String get systemPromptFragment;
  Future<dynamic> eval(String source);
  void defineFunction(String name, dynamic Function(List<dynamic> args) fn);
  void define(String name, dynamic value);
  Map<String, String> getEnvironment();
  void reset();
}
```

### Initial widget_bindings.dart

The file the LLM will evolve. Starts with just the infrastructure:

```dart
import 'package:flutter/material.dart';
import '../engine/lisp_engine.dart';

// ============================================================
// This file is managed by the LLM. It adds bindings as needed.
// Do not manually edit unless fixing an LLM-introduced error.
// ============================================================

void installWidgetBindings(LispEngine engine) {
  // Keyword argument extraction helper
  (List<dynamic>, Map<String, dynamic>) extractKeywords(List<dynamic> args) {
    final positional = <dynamic>[];
    final named = <String, dynamic>{};
    int i = 0;
    while (i < args.length) {
      if (args[i] is String && (args[i] as String).startsWith(':')) {
        named[(args[i] as String).substring(1)] = args[i + 1];
        i += 2;
      } else {
        positional.add(args[i]);
        i++;
      }
    }
    return (positional, named);
  }

  // --- LLM-generated bindings below this line ---

}
```

The LLM appends bindings to this file as it needs them. Each binding
is ~5-15 lines. The file grows over time into a comprehensive catalog
that was never manually authored.

---

## System Prompt (llm/system_prompt.dart)

```dart
String buildSystemPrompt(LispEngine engine) {
  return '''
You are a Flutter app builder operating at two levels.

## Level 1: Lisp Runtime
Generate Flutter UIs as s-expressions. These eval instantly.

Syntax:
  (widget-name positional-args :keyword value)
  (def! "name" initial-value)
  (deref "name")
  (swap! "name" fn)
  (reset! "name" value)
  (watch "name" (lambda (val) widget-expression))

Rules:
- One top-level expression per turn
- Use (watch ...) for reactive display of state
- Define state with (def! ...) before referencing

## Level 2: Dart Self-Modification
When a Lisp expression fails because a widget binding doesn't exist:
1. Edit lib/widgets/widget_bindings.dart to add the binding
2. If a new package is needed, edit pubspec.yaml and run flutter pub get
3. Save the current Lisp state via save_session
4. Trigger hot_reload (or hot_restart if dependencies changed)
5. Retry the Lisp expression

If a Dart edit causes a compiler error:
1. Read the error
2. Fix the Dart code
3. Reload again

You have MCP tools for all of these operations.

## Response Format
- For UI generation: respond with s-expressions only, no markdown
- For Dart edits: use the dart_edit and reload MCP tools
- Always save_session before triggering a reload

${engine.systemPromptFragment}
''';
}
```

---

## State Atoms (widgets/state_atoms.dart)

```dart
class StateAtoms {
  final Map<String, ValueNotifier<dynamic>> _atoms = {};

  void installInto(LispEngine engine) {
    engine.defineFunction('def!', (args) {
      final name = args[0] as String;
      final value = args.length > 1 ? args[1] : null;
      _atoms[name] = ValueNotifier(value);
      return value;
    });

    engine.defineFunction('deref', (args) =>
        _atoms[args[0] as String]?.value);

    engine.defineFunction('swap!', (args) {
      final name = args[0] as String;
      final fn = args[1] as Function;
      final atom = _atoms[name]!;
      atom.value = fn([atom.value]);
      return atom.value;
    });

    engine.defineFunction('reset!', (args) {
      final name = args[0] as String;
      _atoms[name]!.value = args[1];
      return args[1];
    });

    engine.defineFunction('watch', (args) {
      final name = args[0] as String;
      final builder = args[1] as Function;
      return ValueListenableBuilder(
        valueListenable: _atoms[name]!,
        builder: (context, value, _) => builder([value]) as Widget,
      );
    });
  }

  Map<String, dynamic> snapshot() =>
      _atoms.map((k, v) => MapEntry(k, v.value));
}
```

---

## Session Persistence (persistence/session_store.dart)

The continuity mechanism. Dehydrates before reload, rehydrates after.

### Storage

```
{getApplicationDocumentsDirectory()}/flutterlisp/
├── current.lisp              # Auto-saved before every reload
├── prelude_user.lisp         # User's persistent definitions
└── saved/
    ├── counter-app.lisp
    └── todo-app.lisp
```

### Boot Sequence

On app start (including after hot restart):
1. Create engine, install state atoms (these are Dart, always present)
2. Replay `prelude_user.lisp` (if exists)
3. Replay `current.lisp` (if exists)
4. Resume — LLM continues where it left off

### Expression Classification

```dart
enum ExprKind { definition, ui, expression }
```

Auto-save records definitions and UI expressions. Transient evals skipped.

### Key Methods

```dart
class SessionStore {
  void record(String source, {ExprKind kind});
  Future<void> autoSave();                              // Before reload
  Future<String> saveAs(String name);                   // Named save
  Future<List<String>> listSaved();
  Future<List<ReplayResult>> replay(String path, LispEngine engine);
  Future<void> boot(LispEngine engine);                 // Full boot sequence
  String exportDefinitions();                           // Clean export
}
```

---

## MCP Tools

### Level 1 Tools (Lisp Runtime)

| Tool | Purpose |
|------|---------|
| eval_expression | Eval s-expression, render if Widget |
| get_state | Read atom values |
| set_state | Write atom values |
| screenshot | Capture rendered widget as PNG |
| register_tool | Register new MCP tool with Lisp handler |

### Level 2 Tools (Dart Self-Modification)

| Tool | Purpose |
|------|---------|
| dart_edit | Read or write any Dart source file in the project |
| pubspec_add | Add a dependency to pubspec.yaml + flutter pub get |
| hot_reload | Trigger hot reload (preserves VM state) |
| hot_restart | Trigger hot restart (replays current.lisp) |
| dart_analyze | Run dart analyze, return errors |
| build_errors | Get current compiler/runtime errors |

### Session Tools

| Tool | Purpose |
|------|---------|
| save_session | Save current.lisp (auto-called before reload) |
| load_session | Replay a saved .lisp file |
| list_sessions | List saved sessions |
| export_definitions | Export only definitions, skip transient |
| save_to_prelude | Append to prelude_user.lisp (survives all sessions) |

### MCP Resources

| Resource | URI | Description |
|----------|-----|-------------|
| environment | flutterlisp://state/environment | Current Lisp env |
| project_files | flutterlisp://project/files | List of Dart source files |
| build_status | flutterlisp://project/status | Current build errors |

---

## WAT/WASM Compute Layer (Phase 3)

WAT is s-expressions. The LLM writes compute in WAT and UI in Lisp.
No syntax switching.

Register `defwasm` that compiles WAT → WASM, instantiates, registers
exports back into the Lisp engine. This runs at near-native speed for
compute-heavy functions while the Lisp layer handles UI composition.

---

## Implementation Order

### Phase 1: Bootstrap (Week 1)

1. **Vendor nukata, write NukataEngine** — test basic eval
2. **State atoms** — def!, deref, swap!, reset!, watch
3. **Session store** — save, replay, boot sequence
4. **Canvas screen + chat panel** — type s-expressions, see widgets
5. **widget_bindings.dart skeleton** — just the extractKeywords helper,
   maybe `text` and `column` as seed examples for the LLM to learn
   the pattern from

### Phase 2: Self-Evolution (Week 2)

6. **Claude API integration** — streaming via anthropic_sdk_dart
7. **Stream evaluator** — buffer tokens, eval complete expressions
8. **MCP server with Level 1 tools** — eval, state, screenshot
9. **MCP Level 2 tools** — dart_edit, pubspec_add, hot_reload,
   hot_restart, dart_analyze, build_errors
10. **The self-evolution loop** — LLM detects missing binding, writes
    Dart code, saves state, reloads, retries. Test end-to-end.

### Phase 3: Polish + WASM (Week 3)

11. **Self-healing** — LLM reads build errors after reload, fixes, retries
12. **WAT/WASM** — defwasm, compile, instantiate, register
13. **Inspector panel** — live atoms, registered functions, build status
14. **Production freeze** — tooling to snapshot current bindings into
    a release-ready AOT build

---

## Security

- Lisp layer: only registered functions callable. No file/network/FFI access.
- Dart edits: scoped to the project directory. LLM cannot edit system files.
- MCP tools can be gated with capability grants.
- Eval timeout prevents infinite loops.
- WASM runs in sandboxed linear memory.

In development mode, the LLM has broad edit access to project files.
For production, Level 2 tools are disabled — only Level 1 (Lisp) operates.

---

## Production Deployment

Development and production are different modes:

**Development (debug/profile):**
- Both Level 1 and Level 2 active
- LLM can write Dart, add packages, hot reload
- App evolves in real-time
- widget_bindings.dart grows

**Production (release, AOT):**
- Level 1 only — Lisp eval, state, composition
- Level 2 disabled — no Dart edits, no hot reload
- All bindings frozen from development phase
- New composite widgets still creatable from existing bindings
- New logic still writable in Lisp
- App update required only for new primitive bindings

The transition: when the app is ready, run `flutter build` on the
evolved codebase. Whatever bindings the LLM accumulated during
development are now compiled in permanently.

---

## Open Questions

1. **Hot reload vs hot restart detection:** Can we detect whether a change
   requires restart (new dependency) vs reload (code change only)?
   `flutter pub get` exit code or watching for pubspec changes.

2. **Race conditions:** LLM triggers reload while StreamEvaluator has
   buffered tokens. Need to pause the stream, save, reload, resume.

3. **Multiple simultaneous edits:** LLM might need to edit multiple Dart
   files before a reload makes sense. Batch edits, single reload.

4. **iOS production:** iOS review guidelines prohibit downloading and
   executing code. Level 1 Lisp is fine (it's an interpreter, like a
   game scripting engine). Level 2 is development-only anyway.

5. **Binding quality:** LLM-generated Dart bindings may be suboptimal.
   Consider a review/cleanup step before production freeze.
