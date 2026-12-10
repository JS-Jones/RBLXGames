# Requests to the lib/ and Kit owners (from game 002)
1. **Durable save:** add `Data.SaveNow(player): boolean` (lib/Data.luau:168-181 swallows errors) and `Store.saveNow(h): boolean` (lib/Kit/Server/Store.luau:186-199 uses task.spawn). The fake backend needs failure injection. Needed for an idempotent ProcessReceipt. Game 002 implements a game-side equivalent until these exist.
2. **`Data.WasNew(player)`:** true when GetAsync returned nil and the load succeeded. Needed for invite rewards.
3. **QA-21, Currency overflow:** two 1e308 credits make the balance `inf`, which breaks the JSON save (lib/Kit/Server/Currency.luau:81-88). Refuse a credit whose sum isn't finite or goes over a cap. Game 002 clamps on its own side meanwhile.
