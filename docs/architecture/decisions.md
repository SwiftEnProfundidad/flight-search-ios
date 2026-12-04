# Architecture decision

Build the flight board as vertical features. The search policy owns its repository contract. The data adapter owns CKAN requests, mapping and the in-memory cache. Presentation owns the lifetime of a user's search. Detail reads the selected operation without another request. Composition connects concrete dependencies at the app boundary.

Use Swift 6 concurrency checking, an actor for mutable shared cache state and the main actor for UI state. Use an injectable monotonic clock for expiry and a controllable wait for typing. Use XCTest through public contracts. Keep examples and tests ahead of their production increment. Preserve the observed red, green and refactor checkpoints in the local delivery history.
