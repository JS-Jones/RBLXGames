# Learnings: audio-composer

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- Uploaded audio plays only after Roblox moderation approves it. Upload early in production, and make the code silent-safe when an ID isn't ready.
- (006) Normalise to -2 dBFS before Vorbis encoding (peaks rise); filter ambience loops as if they repeat forever; check every sound through a simulated phone speaker (700 Hz to 8 kHz).
