# Reach of the kernel: sizes by class

Kernel now: 21,723 lines, 8,585.0 cccc points (mean of cyclomatic 9,082 and cognitive 8,088). At HEAD: 11,440 lines, 4,363.0 points.

Each cell is lines / cccc points. Lines are counted with the comment and blank lines that precede a toplevel form, so a row sums to the file. "meta" is in-package, declaim and trailing lines. "R0 ran": functions that ran in the dynamic sample of default solve-task; "R0 not run": static R0 functions that did not; "R0 data": structures, variables and load-time forms in R0.

## The 21 new files

| file | file total | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 | meta |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| abstraction | 411 / 138 | · | · | · | · | 158 / 50 | 193 / 67 | · | 58 / 22 | · | · |
| agenda | 1,663 / 607 | · | · | · | · | 1,514 / 562 | 127 / 41 | · | 11 / 3 | 3 / 2 | · |
| bindings | 206 / 66 | · | · | · | · | · | 205 / 66 | · | · | · | · |
| context | 131 / 60 | · | · | · | 45 / 19 | · | · | · | 85 / 40 | · | · |
| coordinates | 606 / 286 | · | 20 / 13 | · | 585 / 273 | · | · | · | · | · | · |
| demand | 1,210 / 555 | · | · | · | 1,164 / 548 | 10 / 5 | · | · | 28 / 2 | · | · |
| forest | 349 / 136 | · | 6 / 3 | · | 341 / 132 | · | · | · | · | · | · |
| function-space | 199 / 90 | · | · | · | 46 / 22 | 151 / 68 | · | · | · | · | · |
| obligations | 146 / 54 | · | · | · | 145 / 54 | · | · | · | · | · | · |
| observations | 677 / 297 | · | · | · | 671 / 296 | · | · | · | 3 / 0 | · | · |
| positions | 306 / 136 | · | · | · | 305 / 136 | · | · | · | · | · | · |
| productions | 359 / 123 | · | · | · | 267 / 103 | 90 / 20 | · | · | · | · | · |
| required | 398 / 200 | · | · | · | 393 / 200 | · | · | · | · | · | · |
| retries | 95 / 28 | · | · | · | · | 47 / 12 | 47 / 15 | · | · | · | · |
| schemes | 290 / 128 | · | · | · | 6 / 2 | · | · | · | 282 / 126 | · | · |
| sections | 139 / 50 | · | · | · | · | · | 138 / 50 | · | · | · | · |
| separators | 635 / 297 | 336 / 200 | 167 / 58 | 11 / 0 | 109 / 35 | · | · | · | 11 / 4 | · | · |
| transfer | 110 / 24 | · | · | · | · | · | · | · | 103 / 24 | 6 / 0 | · |
| transport | 248 / 105 | · | · | · | 247 / 105 | · | · | · | · | · | · |
| uniform | 119 / 49 | · | 18 / 11 | 15 / 0 | 58 / 29 | · | · | · | 27 / 9 | · | · |
| validation | 403 / 166 | · | · | · | 44 / 12 | 333 / 143 | · | · | 24 / 10 | · | · |
| witness | 131 / 42 | · | · | · | 128 / 42 | · | · | · | · | · | · |
| **all new files** | 8,831 / 3,635 | 336 / 200 | 211 / 85 | 26 / 0 | 4,554 / 2,010 | 2,303 / 859 | 710 / 238 | · | 632 / 241 | 9 / 2 | 50 |

## Pre-existing files: forms that are new since HEAD

| file | total | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| codec | 33 / 14 | · | 33 / 14 | · | · | · | · | · | · | · |
| eval | 3 / 0 | · | · | 3 / 0 | · | · | · | · | · | · |
| evidence | 20 / 6 | · | 8 / 2 | · | · | · | · | · | 12 / 4 | · |
| laws | 59 / 29 | · | · | · | 3 / 0 | 11 / 3 | · | · | 45 / 26 | · |
| library | 25 / 6 | 17 / 4 | · | · | · | 8 / 2 | · | · | · | · |
| load | 5 / 0 | · | · | 5 / 0 | · | · | · | · | · | · |
| ops | 214 / 61 | 65 / 40 | · | 101 / 10 | 14 / 4 | 16 / 0 | · | · | 18 / 7 | · |
| probe | 54 / 33 | 36 / 24 | 18 / 10 | · | · | · | · | · | · | · |
| record | 4 / 0 | · | · | · | 4 / 0 | · | · | · | · | · |
| reflect | 130 / 70 | · | · | · | · | 107 / 57 | · | · | 23 / 13 | · |
| reorient | 26 / 14 | 6 / 0 | · | · | 7 / 3 | 13 / 10 | · | · | · | · |
| store | 28 / 10 | 22 / 9 | · | 6 / 1 | · | · | · | · | · | · |
| synth | 509 / 221 | 191 / 112 | 137 / 75 | 67 / 0 | 114 / 34 | · | · | · | · | · |
| task | 305 / 130 | 261 / 124 | 9 / 4 | 22 / 0 | 13 / 3 | · | · | · | · | · |
| terms | 52 / 22 | 34 / 16 | 10 / 3 | 4 / 0 | 4 / 2 | · | · | · | · | · |
| values | 7 / 2 | · | · | 7 / 2 | · | · | · | · | · | · |
| vocab | 39 / 26 | · | 39 / 26 | · | · | · | · | · | · | · |
| wake | 18 / 7 | 12 / 7 | · | 5 / 0 | 1 / 0 | · | · | · | · | · |
| **all** | 1,531 / 652 | 644 / 334 | 254 / 134 | 220 / 14 | 160 / 48 | 155 / 73 | · | · | 98 / 49 | · |

## Pre-existing files: forms that existed at HEAD and whose code changed (the whole form is counted)

| file | total | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| codec | 130 / 56 | 51 / 26 | 4 / 0 | · | · | · | · | · | 75 / 30 | · |
| eval | 48 / 18 | 24 / 14 | 24 / 4 | · | · | · | · | · | · | · |
| evidence | 58 / 10 | 4 / 0 | 7 / 3 | 22 / 0 | · | 8 / 2 | · | · | 17 / 6 | · |
| kernel | 53 / 2 | · | · | 34 / 0 | · | 19 / 2 | · | · | · | · |
| law | 63 / 20 | · | · | · | 63 / 20 | · | · | · | · | · |
| laws | 91 / 37 | · | · | · | · | · | · | · | 91 / 37 | · |
| library | 58 / 13 | 35 / 4 | 15 / 8 | · | · | · | · | · | 8 / 2 | · |
| ops | 86 / 28 | 52 / 28 | · | 34 / 0 | · | · | · | · | · | · |
| probe | 85 / 42 | 12 / 12 | · | · | 4 / 0 | · | · | · | 69 / 30 | · |
| record | 144 / 24 | · | · | 51 / 0 | 93 / 24 | · | · | · | · | · |
| reflect | 436 / 147 | · | · | · | · | 322 / 116 | · | · | 114 / 31 | · |
| reorient | 256 / 94 | 111 / 31 | · | · | 73 / 26 | · | · | · | 72 / 37 | · |
| store | 127 / 34 | 78 / 34 | · | 49 / 0 | · | · | · | · | · | · |
| synth | 2,050 / 880 | 1,528 / 679 | 257 / 126 | 68 / 0 | 197 / 74 | · | · | · | · | · |
| task | 227 / 75 | 175 / 74 | · | 39 / 0 | · | · | · | · | 13 / 2 | · |
| terms | 86 / 54 | 67 / 36 | 19 / 18 | · | · | · | · | · | · | · |
| values | 54 / 34 | 48 / 34 | · | 6 / 0 | · | · | · | · | · | · |
| vocab | 162 / 60 | · | 4 / 0 | 5 / 0 | 61 / 30 | 92 / 30 | · | · | · | · |
| wake | 287 / 94 | 32 / 19 | 18 / 10 | 21 / 0 | 150 / 40 | 66 / 25 | · | · | · | · |
| **all** | 4,501 / 1,725 | 2,217 / 991 | 348 / 170 | 329 / 0 | 641 / 216 | 507 / 174 | · | · | 459 / 174 | · |

## Pre-existing files: unchanged since HEAD (moved forms count as unchanged)

| file | total | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| codec | 95 / 24 | 81 / 20 | · | 5 / 0 | · | · | · | · | 9 / 4 | · |
| eval | 134 / 39 | 93 / 30 | · | 19 / 0 | 16 / 9 | · | · | · | 6 / 0 | · |
| evidence | 6 / 2 | · | · | · | · | · | · | · | 6 / 2 | · |
| kernel | 45 / 4 | 35 / 4 | 8 / 0 | 2 / 0 | · | · | · | · | · | · |
| law | 197 / 80 | · | · | 34 / 0 | 163 / 80 | · | · | · | · | · |
| laws | 152 / 69 | · | 39 / 24 | · | 48 / 31 | · | · | · | 65 / 14 | · |
| ledger | 60 / 14 | 18 / 12 | · | 39 / 1 | · | 3 / 2 | · | · | · | · |
| library | 24 / 4 | 7 / 3 | · | · | · | 17 / 2 | · | · | · | · |
| ops | 143 / 23 | 39 / 14 | 38 / 8 | 66 / 0 | · | · | · | · | · | · |
| probe | 41 / 4 | 5 / 2 | · | 24 / 0 | · | · | · | · | 12 / 3 | · |
| record | 115 / 42 | 5 / 4 | · | · | 65 / 28 | 45 / 10 | · | · | · | · |
| reflect | 598 / 203 | · | · | · | · | 422 / 155 | · | · | 171 / 44 | 5 / 4 |
| reorient | 286 / 86 | 37 / 14 | · | 44 / 0 | 92 / 33 | · | · | · | 113 / 39 | · |
| store | 795 / 324 | 429 / 190 | 61 / 28 | 61 / 0 | 59 / 30 | 15 / 8 | · | · | 170 / 69 | · |
| synth | 2,038 / 784 | 1,370 / 604 | 215 / 116 | 292 / 0 | 139 / 58 | 11 / 4 | · | · | 11 / 2 | · |
| task | 139 / 50 | 114 / 44 | 17 / 6 | 8 / 0 | · | · | · | · | · | · |
| terms | 235 / 90 | 161 / 74 | 9 / 2 | 31 / 0 | 34 / 13 | · | · | · | · | · |
| values | 138 / 72 | 66 / 49 | 26 / 21 | 40 / 0 | · | 2 / 1 | · | · | 4 / 0 | · |
| vocab | 413 / 168 | · | 44 / 20 | 25 / 0 | 143 / 66 | 201 / 82 | · | · | · | · |
| wake | 1,116 / 493 | 33 / 17 | 28 / 12 | 20 / 0 | 940 / 425 | 72 / 30 | · | · | 23 / 9 | · |
| **all** | 6,770 / 2,574 | 2,493 / 1,079 | 485 / 236 | 710 / 2 | 1,699 / 774 | 788 / 293 | · | · | 590 / 186 | 5 / 4 |

## Totals per class

| group | total | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| new file | 8,781 / 3,635 | 336 / 200 | 211 / 85 | 26 / 0 | 4,554 / 2,010 | 2,303 / 859 | 710 / 238 | · | 632 / 241 | 9 / 2 |
| old file, new | 1,531 / 652 | 644 / 334 | 254 / 134 | 220 / 14 | 160 / 48 | 155 / 73 | · | · | 98 / 49 | · |
| old file, changed | 4,501 / 1,725 | 2,217 / 991 | 348 / 170 | 329 / 0 | 641 / 216 | 507 / 174 | · | · | 459 / 174 | · |
| old file, unchanged | 6,770 / 2,574 | 2,493 / 1,079 | 485 / 236 | 710 / 2 | 1,699 / 774 | 788 / 293 | · | · | 590 / 186 | 5 / 4 |
| all | 21,583 / 8,585 | 5,690 / 2,604 | 1,298 / 626 | 1,285 / 15 | 7,054 / 3,048 | 3,753 / 1,398 | 710 / 238 | · | 1,779 / 650 | 14 / 6 |

meta lines (not in any class): 140. cccc points outside any toplevel form: 0.0.

### The same, as shares of the new code (new files plus new forms of old files)

|  | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| lines | 980 (10%) | 465 (5%) | 246 (2%) | 4,714 (46%) | 2,458 (24%) | 710 (7%) | 0 (0%) | 730 (7%) | 9 (0%) |
| cccc | 534 (12%) | 219 (5%) | 14 (0%) | 2,058 (48%) | 932 (22%) | 238 (6%) | 0 (0%) | 290 (7%) | 2 (0%) |

### Added lines and added cccc points by class

Added lines: lines of the present file that `diff` against HEAD marks as added or changed, counted in the form that holds them (a new file is all added). Added cccc: the points of a new form, or the points of a changed form minus the points of the form of the same kind and name at HEAD. This is the best measure here of "the new code".

|  | total | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| new files | 8,781 / 3,627 | 336 / 196 | 211 / 85 | 26 / 0 | 4,554 / 2,010 | 2,303 / 859 | 710 / 238 | · | 632 / 236 | 9 / 2 |
| old files | 2,584 / 710 | 1,191 / 376 | 358 / 146 | 141 / 14 | 346 / 14 | 291 / 84 | · | · | 257 / 76 | · |
| all | 11,365 / 4,337 | 1,527 / 573 | 569 / 231 | 167 / 14 | 4,900 / 2,024 | 2,594 / 943 | 710 / 238 | · | 889 / 312 | 9 / 2 |
| share of lines | 100% | 13.4% | 5.0% | 1.5% | 43.1% | 22.8% | 6.2% | 0.0% | 7.8% | 0.1% |
| share of cccc | 100% | 13.2% | 5.3% | 0.3% | 46.7% | 21.7% | 5.5% | 0.0% | 7.2% | 0.0% |

Added lines outside any form (meta): 70. Forms of HEAD that no longer exist: 24 functions, 115 cccc points, so the net growth is 4,222 points and 10,283 lines.

## Functions only (defun, defmacro, defmethod), counts

| group | functions | R0 ran | R0 not run | R0 data | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| new file | 614 | 22 | 16 | · | 301 | 176 | 51 | · | 46 | 2 |
| old file, new | 119 | 49 | 23 | 7 | 16 | 15 | · | · | 9 | · |
| old file, changed | 178 | 84 | 18 | · | 34 | 20 | · | · | 22 | · |
| old file, unchanged | 547 | 255 | 44 | 3 | 135 | 65 | · | · | 44 | 1 |
| all | 1458 | 410 | 101 | 10 | 486 | 276 | 51 | · | 121 | 3 |

## Lines and cccc points per file, HEAD and now

| file | lines HEAD | lines now | change | cccc HEAD | cccc now | change |
|---|---:|---:|---:|---:|---:|---:|
| abstraction | new | 411 | +411 | new | 138.0 | +138.0 |
| agenda | new | 1663 | +1,663 | new | 607.0 | +607.0 |
| bindings | new | 206 | +206 | new | 65.5 | +65.5 |
| codec | 230 | 259 | +29 | 85.0 | 94.0 | +9.0 |
| context | new | 131 | +131 | new | 59.5 | +59.5 |
| coordinates | new | 606 | +606 | new | 286.0 | +286.0 |
| demand | new | 1210 | +1,210 | new | 555.0 | +555.0 |
| eval | 187 | 195 | +8 | 55.5 | 57.0 | +1.5 |
| evidence | 63 | 85 | +22 | 11.5 | 18.0 | +6.5 |
| forest | new | 349 | +349 | new | 135.5 | +135.5 |
| function-space | new | 199 | +199 | new | 89.5 | +89.5 |
| kernel | 96 | 99 | +3 | 5.5 | 5.5 | +0.0 |
| law | 272 | 261 | -11 | 106.0 | 100.0 | -6.0 |
| laws | 245 | 303 | +58 | 101.5 | 135.0 | +33.5 |
| ledger | 61 | 61 | +0 | 14.0 | 14.0 | +0.0 |
| library | 91 | 110 | +19 | 17.0 | 24.0 | +7.0 |
| load | 5 | 5 | +0 | 0.0 | 0.0 | +0.0 |
| obligations | new | 146 | +146 | new | 54.5 | +54.5 |
| observations | new | 677 | +677 | new | 297.0 | +297.0 |
| ops | 314 | 447 | +133 | 57.5 | 112.5 | +55.0 |
| package | 13 | 13 | +0 | 0.0 | 0.0 | +0.0 |
| positions | new | 306 | +306 | new | 136.0 | +136.0 |
| probe | 141 | 181 | +40 | 48.0 | 80.0 | +32.0 |
| productions | new | 359 | +359 | new | 123.0 | +123.0 |
| record | 239 | 264 | +25 | 63.0 | 66.5 | +3.5 |
| reflect | 1144 | 1173 | +29 | 411.0 | 420.0 | +9.0 |
| reorient | 527 | 569 | +42 | 171.5 | 193.0 | +21.5 |
| required | new | 398 | +398 | new | 200.0 | +200.0 |
| retries | new | 95 | +95 | new | 27.5 | +27.5 |
| schemes | new | 290 | +290 | new | 128.5 | +128.5 |
| sections | new | 139 | +139 | new | 49.5 | +49.5 |
| separators | new | 635 | +635 | new | 297.0 | +297.0 |
| store | 924 | 951 | +27 | 356.5 | 368.0 | +11.5 |
| synth | 4054 | 4625 | +571 | 1,688.5 | 1,884.0 | +195.5 |
| task | 369 | 676 | +307 | 122.5 | 255.5 | +133.0 |
| terms | 311 | 376 | +65 | 137.5 | 166.5 | +29.0 |
| transfer | new | 110 | +110 | new | 24.5 | +24.5 |
| transport | new | 248 | +248 | new | 105.0 | +105.0 |
| uniform | new | 119 | +119 | new | 49.0 | +49.0 |
| validation | new | 403 | +403 | new | 165.5 | +165.5 |
| values | 196 | 202 | +6 | 104.0 | 107.0 | +3.0 |
| vocab | 571 | 615 | +44 | 226.5 | 255.0 | +28.5 |
| wake | 1387 | 1422 | +35 | 580.5 | 594.5 | +14.0 |
| witness | new | 131 | +131 | new | 42.0 | +42.0 |
| **total** | 11440 | 21723 | +10,283 | 4,363.0 | 8,585.0 | +4,222.0 |

## R1 by switch

"alone": functions that become reachable from solve-task when this one special is made free and every other stays at its default. "needed": R1 functions that no single switch unlocks and that stay unreachable while this special keeps its default. Lines / cccc as above.

| special | default | fns alone | lines / cccc alone | fns needed | lines / cccc needed | files |
|---|---:|---:|---:|---:|---:|---:|
| `*open-calls*` | nil | 75 | 1,176 / 539 | 22 | 343 / 181 | demand 64, required 20, obligations 12, forest 10 |
| `*coordinate-mode*` | nil | 65 | 997 / 444 | 0 | 2 / 0 | coordinates 44, positions 21, separators 6 |
| `*refine-requirements*` | nil | 62 | 937 / 433 | 0 | · | demand 51, forest 10, obligations 8, uniform 2 |
| `*use-linear-pullbacks*` | nil | 60 | 711 / 320 | 0 | · | observations 64, synth 3, terms 1, schemes 1 |
| `*vocabulary*` | nil | 10 | 117 / 35 | 40 | 528 / 214 | wake 31, vocab 12, record 8, synth 1 |
| `*use-wake*` | nil | 0 | · | 38 | 502 / 196 | wake 29, vocab 10, probe 1 |
| `*use-packed-witnesses*` | nil | 0 | · | 21 | 470 / 180 | productions 14, forest 11, uniform 3, task 1 |
| `*use-clique-cuts*` | nil | 25 | 315 / 122 | 0 | · | reorient 18, synth 9, ops 1 |
| `*required-answers*` | nil | 0 | · | 19 | 304 / 160 | required 20 |
| `*scope-policy*` | nil | 1 | 4 / 1 | 16 | 287 / 109 | productions 16, context 4, task 3 |
| `*use-dual-charts*` | nil | 22 | 265 / 106 | 0 | · | reorient 18, law 6, ops 1 |
| `*use-problem-memo*` | nil | 21 | 262 / 95 | 0 | · | synth 29, store 3, vocab 1 |
| `*witness-basis*` | nil | 15 | 182 / 61 | 0 | · | witness 13, synth 6, forest 2, productions 1 |
| `*witness-ops*` | nil | 15 | 182 / 61 | 0 | · | witness 13, synth 6, forest 2, productions 1 |
| `*use-degree-transport*` | nil | 13 | 149 / 64 | 0 | · | transport 13 |
| `*record*` | nil | 12 | 148 / 47 | 0 | · | record 13, synth 1 |
| `*refutation-book*` | nil | 0 | · | 8 | 132 / 52 | demand 8, validation 1 |
| `*use-laws*` | nil | 2 | 127 / 54 | 0 | · | law 3 |
| `*defer-mode*` | nil | 9 | 113 / 56 | 0 | · | vocab 9, store 1 |
| `*use-order-transport*` | nil | 5 | 98 / 42 | 0 | · | transport 5 |
| `*function-laws*` | nil | 6 | 97 / 54 | 0 | · | laws 4, function-space 3 |
| `*use-conflict-cuts*` | t | 3 | 54 / 15 | 0 | · | separators 3 |
| `*call-contexts*` | nil | 1 | 12 / 6 | 3 | 39 / 22 | demand 4 |
| `*position-table*` | nil | 0 | · | 2 | 34 / 12 | uniform 3 |
| `*size-measure*` | :tree | 2 | 34 / 13 | 0 | · | terms 2 |
| `*refinement-fits*` | nil | 2 | 32 / 12 | 0 | · | validation 2 |
| `*price-by-names*` | nil | 2 | 30 / 8 | 0 | · | synth 2 |
| `*pace-witnesses*` | nil | 0 | · | 1 | 26 / 5 | forest 1 |
| `*energy*` | nil | 2 | 16 / 9 | 0 | · | eval 2 |
| `*name-prices*` | nil | 1 | 14 / 3 | 0 | · | synth 1 |
| `*library-interface*` | nil | 0 | 7 / 0 | 0 | · | ops 1 |
| `*stage-witnesses*` | nil | 0 | · | 1 | 5 / 2 | task 1 |
| `*index-counts*` | nil | 0 | · | 0 | 2 / 0 | coordinates 1 |

R1 against the X5 agenda (lines / cccc; static columns nest left to right):

|  | total | static: default X5 agenda | static: x5.py options free | static: agenda, any kernel switch | no agenda reach | ran: X5 quick, defaults | ran: X5 quick, defaults or 13 flags on |
|---|---:|---:|---:|---:|---:|---:|---:|
| all R1 | 7,054 / 3,048 | 2,884 / 1,174 | 5,810 / 2,494 | 7,054 / 3,048 | · | 574 / 246 | 3,032 / 1,435 |
| R1 in the 21 new files | 4,554 / 2,010 | 574 / 215 | 3,478 / 1,533 | 4,554 / 2,010 | · | 165 / 64 | 2,588 / 1,233 |

## R2b by x5.py option (the runner of gates/x5.lisp)

| special set by an x5.py flag | fns | lines / cccc | files |
|---|---:|---:|---:|
| `*infer-callbacks*` | 27 | 398 / 132 | abstraction 15, bindings 14 |
| `*section-pricing*` | 10 | 138 / 50 | sections 11 |
| `*rank-retries*` | 5 | 62 / 21 | retries 4, agenda 1 |
| `*placement-order*` | 3 | 46 / 12 | agenda 4 |
| `*stage-witnesses*` | 3 | 38 / 14 | agenda 3 |
| `*nominate-solutions*` | 3 | 21 / 5 | agenda 3 |
| `*acquisition-policy*` | 1 | 8 / 2 | agenda 1 |

R2b forms no single option unlocks: 1 (16 lines); of these 0 (0 lines) are reached only from gates/x5-score.lisp or gates/x5-account.lisp.

## Dynamic cross-check

Default solve-task, 5 result files: 410 functions ran (5,690 lines, 2,604 cccc). Static R0 has 511 functions. Ran but not static R0: 0.

| group | functions | static R0 | lines / cccc | ran | lines / cccc |
|---|---:|---:|---:|---:|---:|
| new file | 611 | 38 | 547 / 285 | 22 | 336 / 200 |
| old file, new | 111 | 72 | 898 / 468 | 49 | 644 / 334 |
| old file, changed | 178 | 102 | 2,565 / 1,161 | 84 | 2,217 / 991 |
| old file, unchanged | 544 | 299 | 2,978 / 1,316 | 255 | 2,493 / 1,079 |

Functions that ran, new file (22):

- separators.lisp: split-pair-p, missed-pair, check-coordinates, check-columns, address-conflict-p, map-chart-keys, improve-chart, consider-chart-tuple*, extend-chart, independent-support-p, active-rows, supported-coordinate, guard-masks, cut-support, leaf-depth-bound, conditional-chart, partition-classes, partition-plan, partition-sources, guard-bank, instantiate-partition, guarded-chart-route

Static R0 that did not run, new file (16):

- coordinates.lisp: rectangular-axes (via check-input-domain)
- forest.lisp: forest-data-p (via uniform-instance-p)
- separators.lisp: unsupported-rows (via index-coordinate), supported-keys (via conditional-chart), chart-witnesses (via index-coordinate), index-coordinate (via conditional-chart), orient-tests (via conditional-chart), surviving-sides (via viable-tests), viable-tests (via conditional-chart), support-counts (via order-guards), predictive-rows (via order-guards), association (via order-guards), order-guards (via conditional-chart), planning-price (via guarded-chart-route), partition-child (via instantiate-partition)
- uniform.lisp: uniform-instance-p (via define-entry)

Functions that ran, old file, new (49):

- library.lisp: captured-library-names, form-entry
- ops.lisp: current-definition-p, compiled-imports, accessible-dependencies-p, definition-enabled-p, active-library, bounded-result-depth-p, map-op-inputs
- probe.lisp: probe-generator, first-undefined
- reorient.lisp: solver-statement
- store.lisp: conflicting-rows, bank-literal-p
- synth.lisp: chart-depth, comparison-permitted-p, reusable-call-p, stride-realizes-map-p, prefix-links, prefix-fold-route, add-fold-routes, cheapest-step, supported-chart-p, witness-site-p, add-root-routes, add-projection-routes, initial-routes, perform-problem-step
- task.lisp: task-leaves, tentative-search-p, finish-at-cutoff, bounded-root-pass, check-input-domain, program-contractions, review-reader, solver-enabled-p, policy-basis, constant-parameters, note-rival, settle-root, defer-provisional-scope, review-candidate, solve-once, staged-search-p, search-plan
- terms.lisp: term-definitions, term-in-scope-p, parse-identifier
- wake.lisp: live-vocabulary

Static R0 that did not run, old file, new (23):

- codec.lisp: fresh-binders (via rename-variables), rename-variables (via canonical-term), substitute-free (via pullback-ast-fiber)
- evidence.lisp: current-solver-evidence-p (via solver-enabled-p)
- probe.lisp: product-generator (via made-up-rows)
- synth.lisp: direct-replay-p (via reusable-call-p), report-search-defect (via classify-task-status), place-types-fit-p (via data-places-fit-p), data-places-fit-p (via active-hof-entries), pull-hof-fold (via pull-hof-node), choice-demand (via pull-hof-choice), pull-hof-choice (via pull-hof-node), compose-inputs-p (via open-hof-entries), supplied-bindings (via hof-bindings), open-hof-binding (via pullback-ast-fiber), hof-bindings (via plan-hof-entries), plan-hof-entries (via hof-library-route), open-hof-entries (via hof-library-route)
- task.lisp: reserve-witnesses (via solve-rows)
- terms.lisp: literal-operator (via term-definitions)
- vocab.lisp: word-entries (via vocabulary-definitions), vocabulary-definitions (via live-vocabulary), word-dictionary (via entry-admitted-on-root-p)

Functions that ran, old file, changed (84):

- codec.lisp: emit-value*, emit-term*
- eval.lisp: ev*, run-term*
- evidence.lisp: term-operators*
- library.lisp: define-entry*, load-library*
- ops.lisp: in-scope-p*, define-op*, op-instances*
- probe.lisp: made-up-rows*
- reorient.lisp: term-table*, reorient-term*
- store.lisp: add-constant*, apply-op-column*, stage-candidate*
- synth.lisp: wanted*, make-problem*, eval-one-root-coord*, omit-from-bank-p*, new-shared-bank*, requirement-rows*, meets-requirement-p*, scope-names*, place*, note-near-miss*, set-confirm-limit*, macro-conditional-supported-p*, offer*, small-bool-masks*, find-split*, leaf-route*, bound-var*, solve-map-subproblem*, pullback-column-for*, solve-oob-pad-hole*, try-one-pullback*, try-cross-space-pullbacks*, find-endomap-stride*, try-one-endomap*, try-tabulate-maps*, tabulate-route*, offer-determined*, where-route*, where-index-route*, scan-route*, prefix-fold-endomap*, make-probe-grid-fold*, fold-route*, aggregate-functions*, entry-admitted-on-root-p*, position-element-partners*, determining-chart-level2*, defer-behind-leaf-cost*, chart-route*, hof-entry-spec*, active-hof-entries*, pullback-witness-route*, add-sequence-routes*, add-scalar-routes*, make-routes*, live-routes*, confirming-under-policy-p*, policy-route-multiplier*, effective-route-cost*, execute-route-step*, step-problem*, advance*
- task.lisp: root-problem*, solve-rows*, task-probe-rows*, fitting-program-variants*, find-rival*, classify-task-status*, check-fuzz-undefined*, solve-task*, read-task*
- terms.lisp: const*, value->sexp*, term->sexp*, parse-term*
- values.lisp: cell=*, value-of-type-p*
- wake.lisp: kw-attach-bank*

Static R0 that did not run, old file, changed (18):

- codec.lisp: canonical-term (via pullback-ast-fiber)
- eval.lisp: define-function (via toplevel:task.lisp:19), primitive-fnval (via sexp->value)
- evidence.lisp: certificate-current-p (via current-solver-evidence-p)
- library.lisp: library-entry-ast (via pullback-ast-fiber)
- synth.lisp: tuple-route (via make-routes), injective-place-bindings (via hof-bindings), match-entry-probe-cols (via eval-entry-probe-on-root), eval-entry-probe-on-root (via problem-guard-features), problem-guard-features (via entry-admitted-on-root-p), unfold-hof-spine (via pullback-ast-fiber), pull-hof-call (via pull-hof-node), pull-hof-node (via pullback-ast-fiber), pullback-ast-fiber (via open-hof-entries), hof-library-route (via make-routes)
- terms.lisp: sexp->value (via parse-term)
- vocab.lisp: word-entry-for-type (via value-label)
- wake.lisp: kw-atom-eval (via kw-cell-label)

(* marks a function that existed at HEAD and was changed.)

X5 quick agenda at the defaults of x5.py: 680 functions ran (8,952 lines). Static default-X5 reach has 994 functions. Ran but not in it: 0.

| group |  | functions | lines / cccc | R0 | R1 | R2a | R2b | R2c | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| new file | ran in default solve-task too | 22 | 336 / 200 | 22 | · | · | · | · | · | · |
| new file | ran in X5 only | 147 | 1,780 / 727 | · | 15 | 132 | · | · | · | · |
| old file, new | ran in default solve-task too | 46 | 623 / 329 | 46 | · | · | · | · | · | · |
| old file, new | ran in X5 only | 29 | 256 / 94 | 11 | 10 | 8 | · | · | · | · |
| old file, changed | ran in default solve-task too | 80 | 2,115 / 966 | 80 | · | · | · | · | · | · |
| old file, changed | ran in X5 only | 31 | 629 / 246 | 9 | 10 | 12 | · | · | · | · |
| old file, unchanged | ran in default solve-task too | 247 | 2,385 / 1,035 | 247 | · | · | · | · | · | · |
| old file, unchanged | ran in X5 only | 78 | 828 / 363 | 15 | 20 | 43 | · | · | · | · |

X5 quick run, functions that ran per new file: abstraction 14, agenda 91, forest 1, function-space 11, productions 1, separators 22, validation 17, witness 12

New-file functions in the static default-X5 reach: 253; of these 169 ran.

X5 runs with option flags (dyn-x5-options.tsv): 216 more functions ran that ran in neither run above; by class: R0 3, R1 174, R2a 4, R2b 35

## Census of new special variables

72 new defvar / defparameter / defconstant since HEAD (90 at HEAD, 160 now). Removed: *guard-probe-specs*, *kernel-reorient-cache*.

| file | new | switch | cap | data | state | meter | table | constant |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| synth | 29 | 18 | 3 | 3 | 5 | · | · | · |
| agenda | 15 | 14 | · | · | · | · | 1 | · |
| validation | 5 | 1 | · | · | 3 | 1 | · | · |
| demand | 4 | · | · | · | · | 4 | · | · |
| ops | 2 | · | · | · | 1 | · | 1 | · |
| wake | 2 | · | · | · | 2 | · | · | · |
| task | 2 | · | · | · | 1 | 1 | · | · |
| forest | 2 | · | · | · | 1 | 1 | · | · |
| observations | 2 | · | · | · | · | 1 | 1 | · |
| obligations | 2 | · | · | · | · | 1 | · | 1 |
| eval | 1 | · | · | · | · | 1 | · | · |
| reorient | 1 | · | · | 1 | · | · | · | · |
| coordinates | 1 | · | · | · | · | 1 | · | · |
| uniform | 1 | · | · | · | · | · | 1 | · |
| retries | 1 | 1 | · | · | · | · | · | · |
| required | 1 | · | · | · | · | 1 | · | · |
| productions | 1 | · | · | · | · | 1 | · | · |
| **total** | 72 | 34 | 3 | 4 | 13 | 13 | 4 | 1 |

Feature switches (category by hand, see CATEGORY in sizes.py):

| switch | where | default | first line of docstring or comment |
|---|---:|---:|---:|
| `*use-order-transport*` | synth.lisp:90 | `nil` | Experimentally lift a multiset-preserving target to a relation on pairs of positions. |
| `*use-degree-transport*` | synth.lisp:92 | `nil` | Look for a selection or count factored through the degree of a learned binary relation. |
| `*coordinate-mode*` | synth.lisp:94 | `nil` | Rectangular reindexing. :PULLBACK applies inverse-image cuts. :FACTOR |
| `*use-linear-pullbacks*` | synth.lisp:101 | `nil` | Try relations on integer calls in learned programs at the root. |
| `*stage-witnesses*` | synth.lisp:112 | `nil` | Price the witness grammar and ordinary search separately. A failed |
| `*witness-sites*` | synth.lisp:116 | `:root` | Where the separate composition grammar competes. :PROJECTED uses it |
| `*use-packed-witnesses*` | synth.lisp:123 | `nil` | Keep alternatives between refutations within a witness bank. |
| `*pace-witnesses*` | synth.lisp:124 | `nil` | Let the scheduler reconsider a packed witness after each price level. |
| `*choose-witness-row*` | synth.lisp:125 | `nil` | Start with an inexpensive row refuting direct copies where possible. |
| `*refine-witnesses*` | synth.lisp:127 | `t` | When NIL, use the same witness search space on every row from the start. |
| `*refine-requirements*` | synth.lisp:211 | `nil` | Try a trace of actual calls before sampled enumeration when the |
| `*open-calls*` | synth.lisp:230 | `nil` | Try all missing function arguments of a library call together. |
| `*required-answers*` | synth.lisp:235 | `nil` | Interpret the output constraint before searching missing arguments. |
| `*call-contexts*` | synth.lisp:242 | `nil` | With :BRANCH open calls, fill the function parameters of typed |
| `*observe-steps*` | synth.lisp:247 | `:predicate` | Only on the joint call route. NIL executes the whole row. |
| `*use-conflict-cuts*` | synth.lisp:273 | `t` | Keep row pairs with unlike targets as necessary conditions for subsequent charts. |
| `*guarded-projections*` | synth.lisp:278 | `t` | Search the supports separately when a guard exposes smaller sufficient coordinates. |
| `*stop-on-search-defect*` | synth.lisp:1126 | `nil` | Stop at an invalid intermediate offer or failed verification, even |
| `*use-validation-witnesses*` | validation.lisp:115 | `t` | Early refutation for changes which must strictly dominate an incumbent. |
| `*rank-retries*` | retries.lisp:7 | `nil` |  |
| `*learn-productions*` | agenda.lisp:10 | `nil` | Offer the syntax of earlier solutions as a paid policy on composition. |
| `*acquisition-policy*` | agenda.lisp:248 | `:standard` |  |
| `*use-nomination-support*` | agenda.lisp:377 | `nil` | Shortlist additions by realized reuse before pricing removals. This |
| `*joint-dictionary*` | agenda.lisp:381 | `nil` | Price each addition and removal simultaneously in both searches. |
| `*nominate-solutions*` | agenda.lisp:385 | `nil` | When enabled, offer the calls made together by each checked solution |
| `*composition-only*` | agenda.lisp:390 | `nil` | Restrict dictionary growth to the compositional proposal grammar. |
| `*placement-order*` | agenda.lisp:393 | `nil` | Offer additions to the two search spaces separately, then test each |
| `*share-validation-prices*` | agenda.lisp:409 | `t` |  |
| `*fixed-module-panel*` | agenda.lisp:411 | `nil` | Only for a run whose identity binds the code, settings and immutable |
| `*probe-unseen-placements*` | agenda.lisp:547 | `nil` | Give an uncalled proposal eligible for only one view an isolated |
| `*section-pricing*` | agenda.lisp:809 | `nil` | Also propose repeated strict subcomputations. :NET prices the |
| `*infer-callbacks*` | agenda.lisp:812 | `nil` | Nominate compatible higher-order definitions during an abstraction |
| `*confirm-model*` | agenda.lisp:1019 | `nil` | Require each change of guidance to improve on the full model block |
| `*nominate-contexts*` | agenda.lisp:1569 | `nil` | Offer a general expression from a function experiment for admission |

Who sets each of these (a textual search for a binding or assignment; "docs" counts the Lisp scripts under docs/ that do, which are not roots of any class):

| variable | category | default | kernel files | gates | tests | docs |
|---|---:|---:|---:|---:|---:|---:|
| `*quotient-solvers*` | data | `:auto` | agenda | · | · | 0 |
| `*function-laws*` | data | `nil` | agenda observations reflect task transfer | x5-score x6-depth x6 | discovery required | 12 |
| `*use-order-transport*` | switch | `nil` | · | x5-score x5 | discovery | 35 |
| `*use-degree-transport*` | switch | `nil` | · | x5-score x5 | discovery | 34 |
| `*coordinate-mode*` | switch | `nil` | coordinates | arc1 | discovery observations | 5 |
| `*use-linear-pullbacks*` | switch | `nil` | observations transfer | x5-score x5 | discovery observations | 13 |
| `*scope-policy*` | data | `nil` | agenda observations productions task transfer | x5-score x6-depth x7 | discovery interface kernel observations productions | 36 |
| `*stage-witnesses*` | switch | `nil` | task | x5-score x5 | discovery interface observations productions | 33 |
| `*witness-sites*` | switch | `:root` | task transfer | · | discovery observations productions | 3 |
| `*local-witness-size*` | cap | `nil` | transfer | · | discovery | 3 |
| `*witness-basis*` | data | `nil` | observations productions task | · | · | 3 |
| `*use-packed-witnesses*` | switch | `nil` | transfer | x5-score x5 x6-depth | discovery observations productions | 55 |
| `*pace-witnesses*` | switch | `nil` | · | · | discovery productions | 2 |
| `*choose-witness-row*` | switch | `nil` | · | · | discovery | 3 |
| `*forest-limit*` | cap | `400000` | · | · | demand discovery | 2 |
| `*refine-witnesses*` | switch | `t` | · | x5-score x6-depth | productions | 6 |
| `*refine-requirements*` | switch | `nil` | · | x5-score x5 | bindings demand observations | 39 |
| `*open-calls*` | switch | `nil` | · | x5-score x5 | bindings required | 30 |
| `*required-answers*` | switch | `nil` | · | x5-score x5 | required | 5 |
| `*call-contexts*` | switch | `nil` | agenda task | · | required | 3 |
| `*observe-steps*` | switch | `:predicate` | · | · | bindings | 4 |
| `*use-conflict-cuts*` | switch | `t` | coordinates | x5-score | discovery phase2 | 6 |
| `*separator-budget*` | cap | `64` | · | · | phase2 | 2 |
| `*guarded-projections*` | switch | `t` | · | · | phase2 | 3 |
| `*stop-on-search-defect*` | switch | `nil` | · | common | demand discovery | 0 |
| `*use-validation-witnesses*` | switch | `t` | · | · | discovery observations | 4 |
| `*rank-retries*` | switch | `nil` | · | x5 | discovery | 1 |
| `*learn-productions*` | switch | `nil` | · | x5 | productions | 0 |
| `*acquisition-policy*` | switch | `:standard` | · | x5 | discovery | 7 |
| `*use-nomination-support*` | switch | `nil` | · | x5 | discovery | 2 |
| `*joint-dictionary*` | switch | `nil` | agenda | x5 | · | 9 |
| `*nominate-solutions*` | switch | `nil` | · | x5 | discovery | 6 |
| `*composition-only*` | switch | `nil` | · | x5 | discovery | 5 |
| `*placement-order*` | switch | `nil` | · | x5 | bindings | 10 |
| `*share-validation-prices*` | switch | `t` | · | · | discovery observations | 4 |
| `*fixed-module-panel*` | switch | `nil` | · | x5 | discovery productions | 5 |
| `*probe-unseen-placements*` | switch | `nil` | · | x5 | bindings | 0 |
| `*section-pricing*` | switch | `nil` | · | x5 | · | 1 |
| `*infer-callbacks*` | switch | `nil` | · | x5 | bindings | 4 |
| `*confirm-model*` | switch | `nil` | · | x5 | discovery productions | 3 |
| `*nominate-contexts*` | switch | `nil` | · | x5 | · | 0 |

Switches and caps that no kernel file and no gate ever sets (8): `*pace-witnesses*`, `*choose-witness-row*`, `*forest-limit*`, `*observe-steps*`, `*separator-budget*`, `*guarded-projections*`, `*use-validation-witnesses*`, `*share-validation-prices*`.

Caps and data that enable a mechanism:

| variable | where | category | default | first line of docstring or comment |
|---|---:|---:|---:|---:|
| `*quotient-solvers*` | reorient.lisp:288 | data | `:auto` | With :AUTO, use the scope audit. A learned model supplies its vetted subset. |
| `*function-laws*` | synth.lisp:84 | data | `nil` | Tested higher-order equations used as proposals only, never for elimination. |
| `*scope-policy*` | synth.lisp:109 | data | `nil` |  |
| `*local-witness-size*` | synth.lisp:119 | cap | `nil` | Optional smaller size bound for a composition bank. The general |
| `*witness-basis*` | synth.lisp:122 | data | `nil` | Optional subset of the current primitive grammar for witness search. |
| `*forest-limit*` | synth.lisp:126 | cap | `400000` | Maximum stored alternatives per witness search, including refinements. |
| `*separator-budget*` | synth.lisp:276 | cap | `64` | Maximum extensions tried in witness-guided chart search. Zero retains the ordinary chart route. |

Changed defaults of variables that existed at HEAD: 

- `*guard-feature-names*` (ops.lisp:440): `(quote (ret_int ret_bool ret_seq has_seq two_seqs has_int same_len nonneg_seq has_zero m_defined m_nonconst m_in_bounds)...` -> `(append (quote (ret_int ret_bool ret_seq has_seq two_seqs has_int same_len nonneg_seq has_zero m_defined m_nonconst m_in...`

## Numeric literals in the new files (not exhaustive)

29 optional or keyword parameters default to a number, and 130 comparison or arithmetic calls have a literal other than 0, 1, -1, 2 or 1/2 as an argument (out/work-literals.tsv). Per file: separators 39, agenda 32, coordinates 14, positions 12, abstraction 9, transport 8, function-space 7, retries 6, demand 5, required 5, bindings 5, validation 4, context 4, observations 3, uniform 1, schemes 1, sections 1, transfer 1, productions 1, witness 1.

Parameter defaults: make-position-table capacity = 257; vet-entries-counterfactually budget = 1000000; solve-with-counterexamples budget = 5000000; solve-with-counterexamples rounds = 8; alternative-representatives budget = 100000; abstract-instances cap = 32; dictionary-proposals limit = 1000000; grounded-signatures limit = 128; probe-closures depth = 5; probe-closures budget = 200000; discover-function-laws body-depth = 5; discover-function-laws depth = 7; discover-function-laws budget = 5000000; section-proposals cap = 8; learn-scope-choice budget = 1000000; abstract-callbacks budget = 50000000; learn-callbacks budget = 100000000; program-grammar share = 1/8

## Structures

40 defstructs at HEAD, 100 now: 60 new, 0 removed. Slots: 345 at HEAD, 728 now.

| file | HEAD | now |
|---|---:|---:|
| abstraction | · | 3 |
| agenda | · | 5 |
| bindings | · | 1 |
| coordinates | · | 3 |
| demand | · | 5 |
| evidence | 1 | 1 |
| forest | · | 3 |
| function-space | · | 1 |
| kernel | 1 | 1 |
| laws | 2 | 3 |
| ledger | 1 | 1 |
| obligations | · | 3 |
| observations | · | 7 |
| ops | 3 | 4 |
| positions | · | 1 |
| productions | · | 4 |
| record | 1 | 1 |
| reorient | 3 | 3 |
| required | · | 3 |
| retries | · | 2 |
| schemes | · | 2 |
| sections | · | 1 |
| separators | · | 3 |
| store | 4 | 4 |
| synth | 8 | 10 |
| task | 2 | 2 |
| terms | 1 | 1 |
| transfer | · | 3 |
| uniform | · | 1 |
| validation | · | 4 |
| values | 6 | 6 |
| vocab | 3 | 3 |
| wake | 4 | 4 |
| witness | · | 1 |
| **total** | 40 | 100 |

New structures by class: R0 4, R1 34, R2a 13, R2b 3, R3 6.

| new structure | where | class | slots | slot names |
|---|---:|---:|---:|---:|
| library-interface | ops.lisp:118 | R1 | 3 | owner generation definitions |
| rewrite-rule | laws.lisp:152 | R3 | 3 | law from to |
| scope-policy | synth.lisp:108 | R0 | 10 | general witnesses basis witness-only factored provisional share language compose-inputs productions |
| guard-decision | synth.lisp:3160 | R0 | 3 | name test admitted |
| conflict | separators.lisp:10 | R0 | 4 | left right keys uses |
| support-index | separators.lisp:228 | R0 | 8 | key values joint nv nj veto clauses capacity |
| gate-set | separators.lisp:575 | R1 | 3 | terms sides project |
| decision | positions.lisp:8 | R1 | 4 | positive negative left right |
| index-counts | coordinates.lisp:137 | R1 | 5 | complete cuts eliminated work blocked |
| axis-space | coordinates.lisp:139 | R1 | 4 | bank back limits masks |
| linked-readings | coordinates.lisp:304 | R1 | 1 | products |
| witness-result | witness.lisp:10 | R1 | 9 | program dense rows starts candidates classes collisions status work |
| derivations | forest.lisp:14 | R1 | 4 | value cost best edges |
| forest | forest.lisp:15 | R1 | 11 | ledger visit partitions unary-reader retain-faults links visits calls splits classes merges |
| packing | forest.lisp:261 | R1 | 6 | graph bank nodes next estimate result |
| selection | uniform.lisp:76 | R1 | 3 | length fuel value |
| validation | validation.lisp:6 | R2a | 2 | task checks |
| validation-receipt | validation.lisp:65 | R2a | 2 | trial ops |
| refutation-book | validation.lisp:195 | R1 | 3 | mode old fresh |
| refinement | validation.lisp:201 | R2a | 6 | task outcome status rounds examples work |
| instance | abstraction.lisp:6 | R2a | 4 | task program checks variants |
| abstraction | abstraction.lisp:7 | R2a | 5 | entry before after definition sites |
| lot | abstraction.lisp:128 | R2b | 5 | offer sites slope mask profit |
| scheme | schemes.lisp:6 | R3 | 4 | signature params program original |
| spelling | schemes.lisp:151 | R3 | 6 | source scheme group support gain bits |
| function-space | function-space.lisp:8 | R2a | 2 | space leaves |
| retry-history | retries.lisp:9 | R2a | 2 | last models |
| retry-partition | retries.lisp:10 | R2a | 2 | weight bins |
| learning-case | agenda.lisp:14 | R2a | 3 | task oracle checks |
| ticket | agenda.lisp:15 | R2a | 4 | kind payload priority created |
| agenda | agenda.lisp:16 | R2a | 46 | version identity seed stage steps wall cpu ledger jobs catalog-size unseen pending attempts revision expansion coverage counterexamples serial entries |
| workshop | agenda.lisp:31 | R2a | 9 | state cases validation vocabulary productions case-budget trial-budget panel-size batch-size |
| campaign | agenda.lisp:375 | R2a | 13 | base baseline scope full todo stage candidates cohort changed channel revisit prices columns |
| section-site | sections.lisp:9 | R2b | 3 | instance path arguments |
| transfer-source | transfer.lisp:6 | R3 | 4 | kernel names options ground |
| transfer-view | transfer.lisp:7 | R3 | 3 | kernel policy relations |
| scope-choice | transfer.lisp:78 | R3 | 3 | default program function |
| response | observations.lisp:10 | R1 | 2 | offset weights |
| call-frame | observations.lisp:11 | R1 | 3 | ledger classes arguments |
| conditions-on-calls | observations.lisp:145 | R1 | 3 | ledger pivots equations |
| affine-site | observations.lisp:226 | R1 | 4 | entry body type slots |
| affine-job | observations.lisp:227 | R1 | 7 | inner arguments posts frame formal inquiry alignment |
| inquiry | observations.lisp:228 | R1 | 8 | terms classes binders index guards allowance empty attempts |
| affine-context | observations.lisp:235 | R1 | 6 | root ledger sites checks columns bodies |
| call-plan | obligations.lisp:5 | R1 | 7 | entry data pattern frame level fixed template |
| step-test | obligations.lisp:28 | R1 | 7 | context output target bindings step marker positions |
| obligation | obligations.lisp:59 | R1 | 5 | test row columns inputs wanted |
| demand-test | demand.lisp:12 | R1 | 4 | query next closed request |
| negative-search | demand.lisp:13 | R1 | 9 | tests inputs rows grammar prices graph fuel through rejected |
| demand-trial | demand.lisp:14 | R1 | 14 | program bindings witness cost status tested rows observed new closed revisits skipped work level |
| demand-frame | demand.lisp:16 | R1 | 16 | problem inputs columns ledger graph trial retain tests grammar select review history survivors continuation negative step-test |
| demand-query | demand.lisp:17 | R1 | 5 | values leaves claim required memo |
| answer-symbol | required.lisp:9 | R1 | 1 | id |
| answer-world | required.lisp:10 | R1 | 8 | ledger columns serial bodies sites calls selections values |
| answer-tail | required.lisp:279 | R1 | 5 | wanted steps facts key token |
| lifted-family | bindings.lisp:7 | R2b | 5 | body functions inputs sites order |
| program-grammar | productions.lisp:9 | R1 | 4 | sources partition share prepared |
| grammar-record | productions.lisp:38 | R1 | 2 | seen checks |
| grammar-access | productions.lisp:40 | R1 | 4 | names ops proofs observations |
| prepared-grammar | productions.lisp:157 | R1 | 7 | params root terminals links observations bound owner |

Structures of HEAD whose slot count changed: fnval 3->4, kernel 15->17, opdef 6->8, entry 12->16, bank 36->37, certificate 4->5, vocabulary 8->10, problem 40->47, fit 6->7, memo-entry 5->6, record 8->12, task 4->6, outcome 9->16.

## Cuts applied for R0

141 tests in live R0 code are decided by the load-time value of a special or of a structure slot (96 of them remove a reference to a kernel function, structure or variable; the rest only remove inline code). 1 cut is by hand (manual-cuts.lisp). The table is out/cut-table.tsv. Cut sites that remove a reference, counted under every special the test names:

`*scope-policy*` 16, `*vocabulary*` 10, `*price-by-names*` 8, `*record*` 6, `*witness-ops*` 5, `*energy*` 4, `*function-laws*` 4, `*refine-requirements*` 3, `*use-early-comparison*` 3, `*use-wake*` 3, `*use-clique-cuts*` 3, `*witness-basis*` 3, `*witness-sites*` 3, `*library-interface*` 2, `*prices*` 2, `*name-prices*` 2, `*size-measure*` 2, `*defer-mode*` 2, `*label-mode*` 2, `*use-dual-charts*` 2, `*open-calls*` 2, `*call-contexts*` 2, `*use-linear-pullbacks*` 2, `*use-problem-memo*` 2, `*trace-steps*` 2, `*stage-witnesses*` 2, `*kw-enumerate-fn*` 1, `*grammar*` 1, `*constants*` 1, `*alternates-kept*` 1, `*use-evidence*` 1, `*use-order-transport*` 1, `*refinement-fits*` 1, `*use-hof-routes*` 1, `*coordinate-mode*` 1, `*use-degree-transport*` 1, `*fuel-out*` 1, `*use-laws*` 1, `*task-problem-memo*` 1, `*use-conflict-cuts*` 1, `*max-size*` 1, `*witness-events*` 1

