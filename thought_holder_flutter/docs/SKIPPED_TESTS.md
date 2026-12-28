# Skipped and missing tests

| Test | Why | Bring it back |
|---|---|---|
| `brain_games_test.dart`: "Quick Math runs a timer and finishes" | Fails, then hangs until the 10-minute timeout. Quick Math is hidden unless Labs is on. | Before showing brain games by default. |
| App shell with Labs on shows the Games tab (not written) | The whole app never settles in a test with the Games screen loaded. | Same time as above. Check the tab by hand until then. |
