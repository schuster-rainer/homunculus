# CLAUDE.md — Homunculus

ALLWAYS 100% BRANCH COVERAGE, TDD FIRST.
We are implementing Clojure In Dart. If you come across any code that is not clojure-reqesque, please refactor it.

## ENV

Use `rg` and `fd` for searching instead of `grep` and `find`.

## What This Is

A Flutter app where the LLM works at two levels:
- Level 1: Generates s-expressions → eval → instant widgets
- Level 2: When a binding is missing, edits the Dart source, hot reloads,
  continues where it left off. Self-heals on errors.

The app starts with zero widget bindings. The LLM writes them all.

## Read First

SPEC.md has the full architecture.

## Commands

```bash
flutter run                    # Debug mode (both levels active)
flutter run --release          # Production mode (Level 1 only)
flutter test                   # Tests
dart analyze                   # Static analysis
```

## The Two Levels

**Level 1 (Lisp, instant):**
- eval s-expressions → widgets
- State via atoms (def!, deref, swap!, watch)
- Always active, including production

**Level 2 (Dart, ~200ms reload):**
- Edit widget_bindings.dart to add new bindings
- Edit pubspec.yaml for new packages
- Save current.lisp → hot reload → replay → continue
- Self-heal: read compiler errors, fix, reload again
- Development mode only. Disabled in production.

## Critical Rules

- ALWAYS save_session before triggering hot_reload or hot_restart
- Hot reload for code changes. Hot restart for new dependencies.
- widget_bindings.dart is LLM-managed. Humans read it, LLM writes it.
- Never eval raw Dart from LLM in the Lisp layer. Only s-expressions.
- Level 2 MCP tools (dart_edit, hot_reload) disabled in release builds.

## Session Continuity

- current.lisp is the dehydrated state
- Boot sequence: prelude_user.lisp → current.lisp
- After hot restart, boot replays and you're back where you were
- ExprKind: definition, ui, expression. Only first two auto-save.

## Default Engine

nukata/lisp-in-dart, vendored in lib/engine/nukata/

## Packages

- anthropic_sdk_dart: Claude API
- mcp_dart: MCP server + dynamic tools
- path_provider: writable storage
- Everything else: added by the LLM as needed via pubspec_add tool
