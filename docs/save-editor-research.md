# Save-editor research ledger

## Outcome

The supplied Traditional Chinese DOS release has a stable 384-character
catalogue. Each catalogue entry in `BAKDATA.R3` maps by the same zero-based
index to an 18-byte record in every `MSAVE?.R3S`. This supports a useful editor
without changing the original game folder.

The implementation deliberately separates two kinds of state:

- **Save-local:** faction, troop count, class, level, experience, and eight item
  bytes are present in `MSAVE?.R3S`. The editor writes troop count, class,
  level, experience, and individually selected item slots.
- **Shared base data:** name, portrait/appearance metadata, leadership,
  strength, and intelligence are present in `BAKDATA.R3`. The editor writes
  only the three verified attributes in the wrapper's private copy.

## Local binary evidence

All offsets below are zero-based file offsets for the exact files supplied with
this project.

### `MSAVE?.R3S`

- Expected length: `0x2255` / 8,789 bytes.
- Character table: `0x0695`.
- Record count: 384.
- Record size: 18 bytes.
- Table end: `0x0695 + (384 × 18) = 0x2195`.

| Record offset | Size | Meaning | Editor behavior |
|---:|---:|---|---|
| `+00` | 1 | force/faction code (`80`–`8E`) | read-only |
| `+01` | 1 | leader/member marker | read-only |
| `+02` | 3 | record signature (`00 00 64`, or zeroed tail records) | validation only |
| `+05` | 2 | current troop count, little-endian | recalculated |
| `+07` | 1 | class code (`00`–`12`) | editable |
| `+08` | 1 | level | editable, `1`–`99` |
| `+09` | 1 | experience | editable, `0`–`99` |
| `+0A` | 8 | carried item codes `00`–`3E`; `FF` means empty | editable per slot |

Spot checks against the local slot:

- Liu Bei at `0x0695`: class `00`, level 1, 500 troops.
- Guan Yu at `0x06A7`: class `06`, level 1, 500 troops, item `0C`.
- Zhang Fei at `0x06B9`: class `06`, level 1, 500 troops, item `0F`.
- Zhao Yun at `0x0A4F`: class `06`, level 11, 1,100 troops.
- Zhuge Liang at `0x0F5F`: class `0F`, level 30, 1,750 troops.

These addresses also match the independently published per-character offsets.

### Item catalogue

The exact item catalogue for this Traditional Chinese release is stored in
`BAKDATA.R3`:

- Table offset: `0x0D00`.
- Record count: 63 (`00`–`3E`).
- Record size: 16 bytes.
- Name: `+00`–`+0C`, Big5, zero-terminated and space-padded.
- Item parameter bytes: `+0D` and `+0E`, displayed nowhere and left read-only.
- Category code: `+0F`, observed range `00`–`05`.

The editor decodes names from the local table instead of maintaining a
handwritten list. It validates known Big5 signatures before enabling the
catalogue:

| Code | Name | Category |
|---:|---|---|
| `00` | 遁甲天書 | 兵種變更 |
| `07` | 赤兔馬 | 馬 |
| `0C` | 青龍偃月刀 | 武器 |
| `0F` | 蛇矛 | 武器 |
| `3E` | 吳子兵法 | 防禦／輔助 |

The private save independently corroborates the mapping: Guan Yu carries
`0C`, Zhang Fei carries `0F`, and Lü Bu carries `07` and `0E`. PEKO's original
1995 DOS unit editor states that it edits all 63 item types in
`MSAVE0.R3S`–`MSAVE4.R3S`. Together with the local fixed table and the eight
save bytes, this establishes the item IDs and mutation scope without borrowing
another release's offsets.

### `BAKDATA.R3`

- Expected length: 19,328 bytes.
- Character table: `0x1100`.
- Record count: 384.
- Record size: 21 bytes.
- Name: first six bytes, Big5, terminated early by `00`.
- Leadership: `+17`.
- Strength: `+18`.
- Intelligence: `+19`.

The attribute interpretation is supported by canonical characters:

| Character | Leadership | Strength | Intelligence |
|---|---:|---:|---:|
| Liu Bei | 91 | 75 | 64 |
| Guan Yu | 100 | 98 | 80 |
| Zhang Fei | 83 | 99 | 42 |
| Zhao Yun | 87 | 98 | 84 |
| Zhuge Liang | 94 | 44 | 100 |

The parser also checks raw Big5 name signatures for Liu Bei, Guan Yu, Zhang
Fei, Zhao Yun, and Zhuge Liang before enabling base-attribute writes.

### Class catalogue and troop formula

The exact 19 null-terminated Traditional Chinese class labels occur in
`MAIN.EXE` from `0x37BF8`. The base troop table starts at `0x37F58`; the growth
table starts at `0x37F6C`.

Maximum troops are:

```text
base troops + growth × (level - 1)
```

This reproduces the local records exactly, including Zhao Yun
(`500 + 60 × 10 = 1,100`) and Zhuge Liang
(`300 + 50 × 29 = 1,750`).

## Safety decisions

1. The original `SGYJ` folder remains read-only. Edits target only the private
   Application Support copy.
2. A save must be exactly 8,789 bytes and all 384 records must pass faction,
   signature, class, level, and experience checks.
3. `BAKDATA.R3` must have the expected length, natural attribute ranges, and
   known character-name signatures.
4. Mutations are allow-listed by byte offset. Item changes are restricted to
   one of the eight `+0A`–`+11` bytes and only accept `00`–`3E` or `FF`.
   Faction, leader markers, names, appearances, portraits, story state, item
   definitions, and unknown fields are not writable.
5. Liu Bei's class is limited to codes `00`–`02`; editor-author documentation
   warns that his special hard-coded appearance can make other class changes
   unstable.
6. Each apply creates timestamped backups of both the selected `MSAVE?.R3S`
   and `BAKDATA.R3`, writes atomically, reparses both files, and compares every
   byte. A failed transaction restores the prior data.
7. Writes are disabled while the DOS game is running.
8. The item picker does not modify class, attributes, item definitions, or any
   adjacent record byte. Every item edit remains staged until Apply creates a
   backup and verifies the atomic write.

## Sources

- PEKO's original DOS unit-editor listing identifies `MSAVE?.R3S` slots 0–4
  and documents level, experience, and item editing:
  <https://www.vector.co.jp/download/file/dos/game/fh020454.html>
- The author of the long-running base-data editor documents all 384
  `BAKDATA.R3` characters, Big5 names, the three 0–100 attributes, classes,
  backup behavior, and Liu Bei's class risk:
  <https://www.xycq.org.cn/forum/thread-109977-1-1.html>
- The same research thread records the exact `00`–`12` class order and
  executable class-data locations:
  <https://www.xycq.org.cn/forum/viewthread.php?authoruid=29062&tid=109977>
- A record-level reverse-engineering write-up documents the 18-byte MSAVE
  layout, force codes, class codes, and troop formula:
  <https://huaweicloud.csdn.net/6707cceae2ce0119e0a23d45.html>
- An independent address list corroborates the local offsets for story
  characters:
  <https://www.1man.info/2020/04/blog-post.html>
