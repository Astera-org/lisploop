# The effect of naming: three measures of a fit

*Implementation notes. This text was moved out of `v2/README.md` on 3 December 2026 and is
as it stood at commit `01e2eb3`. It is a record: its figures are of the dates it gives, and later
changes are not carried into it. The current state is in `../README.md`. Where this text says
"above" or "below", or names a section, it means the README of that commit; the list of notes
at the end of `../README.md` says which note each section went to.*

## The effect of naming

`make naming` runs the same three ladders under three measures of a fit. Nothing else differs between the runs of one count of distractors. The switch is `*price-by-names*`, and it is `nil` by default.

- *By its place in the search* (`nil`, the default): one bit and the logarithm of the count of candidates that were compared before the fit. This is decision 2.
- *By the flat price of its names* (`t`): the code of its term (`codec.lisp`), in which each operator costs the bits to pick one of the names in scope.
- *By names priced by use* (`:use`): the same code, with each name priced by minus the logarithm of its share of the uses in accepted programs. This is the plan's price of a name (§7.1, change 5). It was built on 2 December, at your ruling, as a measurement. Every name in scope starts with one use, so a name that no program has used still has a price, and the prices are the lengths of a complete prefix code.

**The counts of use enter nothing but the bits of a fit.** They are read once, when a task starts (`*name-counts*`). No size of a term, no level of a bank, no order of enumeration and no prediction of the scheduler reads them, so a search under any of the three measures enumerates the same candidates in the same order until a fit is judged. A test checks that sizes do not depend on the counts, and that a small task returns the same program under all three measures. With the switch at its default, none of the code that prices names runs.

For the ladder, the accepted programs are the definitions of the 51 functions in `gates/results/library.sexp`: 188 applications of 22 names. `length` is applied 31 times, `+` 25, `at` 22, `<` 18, `scan` and `-` 11 each, `tabulate`, `gather` and `where` 10 each, `*` 9, `if` 8 and `fold` 6. With no distractor in scope a name costs 5 bits at the flat price. By use `length` costs 2.6 bits, `+` 2.9, `at` 3.1, `scan` 4.1, `tabulate` 4.2, `*` 4.3, `if` 4.5 and `fold` 4.8, and a name that was never used costs 7.6.

| Distractors | Measure of a fit | Sound | Not determined | Unsolved | Impostors | Cells |
|--:|:--|--:|--:|--:|--:|--:|
| 0 | its place in the search | 12 | 4 | 0 | 0 | 186 million |
| 0 | the flat price of its names | 8 | 8 | 0 | 0 | 33 million |
| 0 | names priced by use | 8 | 7 | 1 | 0 | 419 million |
| 20 | its place in the search | 10 | 3 | 2 | 1 | 926 million |
| 20 | the flat price of its names | 8 | 6 | 2 | 0 | 1,054 million |
| 20 | names priced by use | 8 | 4 | 4 | 0 | 1,747 million |
| 40 | its place in the search | 11 | 2 | 1 | 2 | 824 million |
| 40 | the flat price of its names | 8 | 5 | 3 | 0 | 1,672 million |
| 40 | names priced by use | 8 | 4 | 4 | 0 | 2,071 million |

All nine rows were measured on 2 December with the kernel as it now is. The rows by place therefore differ from the table of the section before this one, which is older than the exact scheduler, the early comparison and the audit fixes; which of those moved a count was not isolated.

- **Neither price of names returns an impostor on the ladder.** By place there is one with 20 distractors in scope and two with 40. With 20, `sum-all` returns `(try (max-all (prefix-sums x0)) 0)`, which is right on 114 of 201 held-out rows, on a margin of 1.2 bits. With 40, `seq-corr` returns `(try (sum-all (zip-mul x1 x0)) 0)`, which is right on 123, on a margin of 22.7 bits, and `argmax-corr` returns a program that is right on 50, on a margin of 1.7 bits.
- **By use, the same eight programs are accepted as at the flat price, on larger margins.** With no distractors the margins are 0 to 6.6 bits larger: `inc-all` 26.0 bits against 23.0, `len-all` 5.3 against 3.0, `positions` 41.1 against 36.0, `shift-seq` 69.6 against 63.0, and `copy` 43.0 under both. The price by use is also the steadier of the two as the library grows, because a distractor that no program has used takes little of the code. Between no distractors and 40, the margin of `shift-seq` falls from 63 bits to 53 at the flat price, and from 69.6 to 68.3 by use. One margin is smaller by use. With 40 in scope `dbl-all` is solved as `(zip-sub x0 (neg-all x0))`, which calls two distractors. A name never used costs 7.9 bits there by use and 6 at the flat price, so the margin is 33.2 bits against 37.0.
- **The four sound programs that the flat price refuses are refused by use as well, and the names are a small part of the reason.** Each was traced (`gates/results/audit-3.3/removal2/diag12.out`).
    - `sum-all` has four rows. Its fold costs 30.0 bits at the flat price and 27.8 by use, and writing the four outputs out costs 23.0.
    - `prd-all` has four rows. Its fold costs 33.0 bits at the flat price and 32.2 by use, against 27.0.
    - `filter` has seven rows. Its program costs 54.0 bits at the flat price and 50.9 by use, against 50.0, so by use it is 0.9 bits short. The program applies `call`, which no definition of the library applies, so `call` costs 7.6 bits by use where it costs 5 at the flat price.
    - `map-adjacent` is refused on a part of it. The problem for its length has few distinct outputs, and it is closed as not determined: any term of 5 nodes costs at least 20 bits at the flat price, or 15.3 by use, and writing those lengths out costs 11.0.

    A fold of six nodes has two names, which are 10 of its 30 bits at the flat price. Pricing them by use gives back 2.2 bits for `sum-all` and 0.8 for `prd-all`, where 7 and 6 are wanting. So what refuses a spec of four rows is the whole code of the term set against a few outputs, and not the price of its names.
- **By use the search goes on longer before it gives a spec up.** Under either price of names a problem is closed as not determined when even the cheapest term of the next size would cost more bits than the best description without it. By use the cheapest name costs 2.6 bits and not 5, so that point comes later: for `sum-all` at 8 nodes where it came at 7, and for `prd-all` at 10 where it came at 8. `sum-all` takes 33,404 cells where it took 13,454, and `prd-all` 267,856 where it took 49,406. With no distractors, nearly all of the difference in the table is one spec: `seq-corr` runs to its whole budget of 400 million cells by use and ends unsolved, where the flat price closes it as not determined at 14.7 million. The other fifteen specs take 18.6 million cells by use and 18.2 million at the flat price.

**On the battery of X4** (`make x4-measures`: arm 2 on the 339 held-out tasks, under each measure). The counts there are of the programs that the plain arm returned on the 340 tasks kept for counts: 701 applications of 57 names. With the 51 library functions in scope a name costs 7 bits at the flat price. By use the library functions that were used most cost 4.9 to 5.1 bits, and a name that was never used costs 9.6.

| Measure of a fit | Sound | Impostors | Not determined | Unsolved | Cells |
|:--|--:|--:|--:|--:|--:|
| its place in the search (arm 2 as it is) | 298 | 6 | 10 | 25 | 2,128 million |
| the flat price of its names | 291 | 6 | 13 | 29 | 2,348 million |
| names priced by use | 295 | 6 | 9 | 29 | 2,262 million |

The flat price loses nine of the tasks that place solves soundly and gains two. The price by use loses three (`task-0213`, `task-0628`, `task-0946`) and gains none. The six impostors are the same six tasks under all three measures, so no price of names removes an impostor of the battery.

So the price by use is the better of the two prices of names, and on what was measured it does not do better than the measure by place. Against the flat price it gives larger margins, is steadier as the library grows, and loses three tasks of the battery where the flat price loses nine. Against place it returns no impostor on the ladder, where place returns up to two, and it removes none of the six on the battery. It refuses four sound programs of the ladder that place accepts, and three of the battery. What no price of names mends is the short spec: with four rows, a fold costs more bits than its outputs whatever its two names cost. The default is unchanged, and a fit is measured by its place.

Two limits of this measurement. The counts are small, and they come from other tasks: the ladder is priced by the 188 applications in the library's definitions, and the battery by the 701 applications in the plain arm's programs on the half kept for counts. And a count was taken once for each measurement, where the plan's price would follow the library as it grows.
