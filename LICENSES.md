# Third-Party Licenses

## rxi/json.lua

- **Project:** json.lua 0.1.2
- **Author:** rxi
- **Source:** https://github.com/rxi/json.lua
- **Pinned revision:** `dbf4b2dd2eb7c23be2773c89eb059dadd6436f94`
- **Upstream file SHA-256:** `0EACCDA57FABC0330736DE25F45CF589821A42B5E0FE02E4E3125F7DC0BF2B7E`
- **License:** MIT

Local integration changes are limited to reading the WoW addon namespace from `...` and assigning the returned module to `Sx.JSON`. JSON parser behavior is otherwise unchanged.

```text
Copyright (c) 2020 rxi

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## AtlasLootClassic TBC source data

- **Project:** AtlasLootClassic
- **Authors listed by the TBC data module:** Okrah, Lag
- **Source:** https://github.com/Hoizame/AtlasLootClassic
- **Pinned installed version:** `v2.5.5.12275`
- **Derived files:** `Data/TBC/Metadata.lua`, `Data/TBC/Instances.lua`, `Data/TBC/Sources.lua`
- **License:** GPL-2.0-only
- **Full license text:** `Data/TBC/COPYING-AtlasLoot-GPL-2.0.txt`
- **Provenance and hashes:** `Data/TBC/README.md` and `Data/TBC/Metadata.lua`

The generated source pack normalizes instance names, boss order, and item
source relationships. AtlasLoot UI code is not included.
