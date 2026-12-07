# Learnings: gameplay-engineer

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- Characters can take a moment to load after PlayerAdded: use CharacterAdded and WaitForChild("Humanoid") rather than assuming player.Character exists.
- RemoteEvent arguments can be anything an exploiter sends: type-check, range-check and rate-limit them on the server.
- Never yield inside a round loop without a timeout; a stuck round is a BLOCKER.
