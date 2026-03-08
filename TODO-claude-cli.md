# TODO: Claude CLI Integration

## Cleanup
- [ ] Remove verbose debug tracing from claude_cli.dart (which, PID, PATH, per-line logging)
- [ ] Remove debug logging from stream_evaluator.dart
- [ ] Consolidate `systemPrompt` and `systemPromptBuilder` into one pattern

## Reliability
- [ ] Add timeout for Claude CLI process (kill after N seconds)
- [ ] Handle process crash / SIGKILL gracefully
- [ ] Retry logic on transient failures (rate limit, network)
- [ ] Show streaming text in chat panel while Claude is generating

## Stream Evaluator
- [ ] Stream-eval s-expressions from stdout in parallel to MCP tool_use (currently only MCP path works)
- [ ] Handle partial expressions at stream end (flush buffer)
- [ ] Surface eval errors back to chat panel

## System Prompt
- [ ] Filter env dump to only user-defined atoms (exclude builtins)
- [ ] Include engine.systemPromptFragment for dialect-specific syntax
- [ ] Cap state dump size to avoid exceeding CLI arg limits

## UX
- [ ] Show spinner/indicator while Claude CLI is running
- [ ] Cancel button for in-flight prompts
- [ ] Chat history persistence across hot restarts
- [ ] Display Claude's text responses (not just tool calls) in chat

## Architecture
- [ ] Consider conversation mode (--resume) for multi-turn context
- [ ] Evaluate whether MCP tool_use path or raw s-expression streaming is better
- [ ] Support switching models (haiku for fast, opus for complex)
