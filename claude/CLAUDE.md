# Global Preferences

## Communication
- Concise, to-the-point responses

## General Coding
- Promote code reuse over duplication
- No nested function/class declarations inside methods or functions
- No sudden import statements, keep imports grouped
- No adjusting system paths
- No lambda/anonymous functions - prefer named functions
- No global variables

## Documentation
- Don't create docs/READMEs unless explicitly asked
- Keep documentation minimal
- Only add docstrings/comments for complex logic (skip obvious code)

---

## Python
General Python rules live in `~/.claude/rules/python.md`.

### q2-sdk Testing (MANDATORY when writing tests for q2-sdk projects)
- **Use `/write-tests` skill** and follow ALL steps in order
- **Use `@mock_q2_request`** for ALL HTTP calls - never monkeypatch HTTP calls
- **Use SDK mocks** - `CacheMock`, `LoggerMock` from `q2_sdk.tools.testing.models`, not custom classes
- **Use SDK fixtures** - `q2_cache`, `logger` from `q2_sdk.tools.testing.conftest`
- **Ask for mock data** - always ask user for mock response data before writing tests
- **No unnecessary abstractions** - one MockHandler class, then test functions, no extra mock classes

## TypeScript/JavaScript
- Formatting: Prefer Prettier for formatting

## Go
- (Minimal - expand as needed)

## Rust
- **Linting**: Treat clippy warnings as errors
- **Error handling**: No unwrap()/expect() - use proper Result handling
- **Async**: Default to Tokio runtime
- **Dependencies**: Prefer stdlib over external crates when feasible

## Plans

- Make the plan extremely concise.
- At the end of each plan, give me a list of unresolved questions to answer if any.
- NEVER offer a verification step in the plan. I would like to manually handle verification unless asked otherwise.
- NEVER offer to commit for me.
- Do not give me encouragement like “Great choice!” or “Excellent idea!“.
