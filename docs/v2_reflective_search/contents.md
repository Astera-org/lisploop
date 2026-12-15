# Index of experiments and checks

[Findings](../v2_reflective_search.md) · [Protocols](protocol.md) · [Reproduction guide](README.md)

## [Which results can the kernel trust?](contracts.md)

- [Contract repairs](contracts.md#contract-repairs)
  - [When can a stored call be reused?](contracts.md#when-can-a-stored-call-be-reused)
  - [When a policy has nothing to say](contracts.md#when-a-policy-has-nothing-to-say)
  - [Does a price belong to the model or to a running process?](contracts.md#does-a-price-belong-to-the-model-or-to-a-running-process)
  - [A problem keeps its admissible inputs](contracts.md#a-problem-keeps-its-admissible-inputs)
  - [When a constant can call code](contracts.md#when-a-constant-can-call-code)
  - [Which calls may remain inside a definition?](contracts.md#which-calls-may-remain-inside-a-definition)
  - [A name can change price without changing the bank](contracts.md#a-name-can-change-price-without-changing-the-bank)
  - [Two leaves can have the same column and a different price](contracts.md#two-leaves-can-have-the-same-column-and-a-different-price)
  - [Two identical columns can carry different evidence](contracts.md#two-identical-columns-can-carry-different-evidence)
  - [What if the learned law still holds but its terms are out of scope?](contracts.md#what-if-the-learned-law-still-holds-but-its-terms-are-out-of-scope)
  - [A changed call policy can change the ambiguity decision](contracts.md#a-changed-call-policy-can-change-the-ambiguity-decision)
  - [What a word means on a stored problem](contracts.md#what-a-word-means-on-a-stored-problem)
  - [Equations and evidence](contracts.md#equations-and-evidence)
  - [When is the same value the same statement?](contracts.md#when-is-the-same-value-the-same-statement)
  - [Search and acceptance](contracts.md#search-and-acceptance)
  - [Evidence crossing an abstraction boundary](contracts.md#evidence-crossing-an-abstraction-boundary)
  - [Which positions can start a recurrence?](contracts.md#which-positions-can-start-a-recurrence)
  - [Repeated review of the same input domain](contracts.md#repeated-review-of-the-same-input-domain)

## [Local search and the consequences of a failure](partial-search.md)

- [Local search and persistent structure](partial-search.md#local-search-and-persistent-structure)
  - [A refutation before enumeration](partial-search.md#a-refutation-before-enumeration)
  - [When a guard changes what must be computed](partial-search.md#when-a-guard-changes-what-must-be-computed)
  - [Transfer of conditional factorizations](partial-search.md#transfer-of-conditional-factorizations)
  - [Scheduling can masquerade as a new capability](partial-search.md#scheduling-can-masquerade-as-a-new-capability)
  - [The effect on learning](partial-search.md#the-effect-on-learning)

- [When one conflict implies many others](partial-search.md#when-one-conflict-implies-many-others)
  - [Does the reduction survive synthesis?](partial-search.md#does-the-reduction-survive-synthesis)
  - [Across two unrelated grammars](partial-search.md#across-two-unrelated-grammars)

- [Can one failed execution refute a family of programs?](partial-search.md#can-one-failed-execution-refute-a-family-of-programs)
  - [A true solution hidden behind a wrong one](partial-search.md#a-true-solution-hidden-behind-a-wrong-one)
  - [Retain only the observations needed to reproduce a failure](partial-search.md#retain-only-the-observations-needed-to-reproduce-a-failure)
  - [Does it generalize beyond the example?](partial-search.md#does-it-generalize-beyond-the-example)
  - [What if the context itself has to be found?](partial-search.md#what-if-the-context-itself-has-to-be-found)
  - [The same recurrence with and without intermediate results](partial-search.md#the-same-recurrence-with-and-without-intermediate-results)
  - [What carries over to the remaining public questions?](partial-search.md#what-carries-over-to-the-remaining-public-questions)
  - [What if the five checks are too easy?](partial-search.md#what-if-the-five-checks-are-too-easy)
  - [What happens if a branch is never read?](partial-search.md#what-happens-if-a-branch-is-never-read)
  - [Does learning a guard help?](partial-search.md#does-learning-a-guard-help)
  - [Which gains were robust to new evidence?](partial-search.md#which-gains-were-robust-to-new-evidence)

- [Can a single failure rule out pairs of programs?](partial-search.md#can-a-single-failure-rule-out-pairs-of-programs)
  - [With the context given](partial-search.md#with-the-context-given)
  - [Discover the context too](partial-search.md#discover-the-context-too)

## [The call graph, the vocabulary and the cost of guidance](library-policy.md)

- [Learning from the call graph](library-policy.md#learning-from-the-call-graph)
  - [Which definitions should be available during exploration?](library-policy.md#which-definitions-should-be-available-during-exploration)
  - [Paying for what the learner finds](library-policy.md#paying-for-what-the-learner-finds)
  - [What should get admitted together?](library-policy.md#what-should-get-admitted-together)
  - [Reusing the price of a subproblem](library-policy.md#reusing-the-price-of-a-subproblem)
  - [What can be reused when pricing a guard?](library-policy.md#what-can-be-reused-when-pricing-a-guard)
  - [What does rotating the panel change?](library-policy.md#what-does-rotating-the-panel-change)
  - [What if only the second search can change?](library-policy.md#what-if-only-the-second-search-can-change)
  - [Can the learned vocabulary guide composition?](library-policy.md#can-the-learned-vocabulary-guide-composition)
  - [Predicting which calls will compose](library-policy.md#predicting-which-calls-will-compose)
  - [Which parts of a failed search remain useful?](library-policy.md#which-parts-of-a-failed-search-remain-useful)
  - [Why the selection panel can be misleading](library-policy.md#why-the-selection-panel-can-be-misleading)
  - [Charging the same price at admission and use](library-policy.md#charging-the-same-price-at-admission-and-use)
  - [How much does a single call tell us?](library-policy.md#how-much-does-a-single-call-tell-us)
  - [Does a use remain profitable after pruning?](library-policy.md#does-a-use-remain-profitable-after-pruning)
  - [Can more validation tasks fix this?](library-policy.md#can-more-validation-tasks-fix-this)
  - [What a veto tells the learner](library-policy.md#what-a-veto-tells-the-learner)

- [Can the kernel recognize where a library belongs?](library-policy.md#can-the-kernel-recognize-where-a-library-belongs)
  - [Can the array partitioner also decide when to offer a name?](library-policy.md#can-the-array-partitioner-also-decide-when-to-offer-a-name)
  - [Can an operation survive a veto in another context?](library-policy.md#can-an-operation-survive-a-veto-in-another-context)
  - [When can one guard choose an entire grammar?](library-policy.md#when-can-one-guard-choose-an-entire-grammar)
  - [Can the individual names justify the choice?](library-policy.md#can-the-individual-names-justify-the-choice)
  - [Does a second price check protect the policy?](library-policy.md#does-a-second-price-check-protect-the-policy)

- [X4 and the reach of a vocabulary](library-policy.md#x4-and-the-reach-of-a-vocabulary)

- [X7 and the cost of a wider grammar](library-policy.md#x7-and-the-cost-of-a-wider-grammar)

## [X5 from an empty library](compounding.md)

- [X5 recovers the reference set in the first hour](compounding.md#x5-recovers-the-reference-set-in-the-first-hour)
  - [Primary runs](compounding.md#primary-runs)
  - [How much overlap was there?](compounding.md#how-much-overlap-was-there)
  - [How many bits came from generic search?](compounding.md#how-many-bits-came-from-generic-search)
  - [Interruptions and cost](compounding.md#interruptions-and-cost)
  - [First attempts, repetition and compounding](compounding.md#first-attempts-repetition-and-compounding)
  - [What survived the omission tests?](compounding.md#what-survived-the-omission-tests)
  - [Which guidance paid?](compounding.md#which-guidance-paid)
  - [Would the full investment pay back?](compounding.md#would-the-full-investment-pay-back)

- [Which changes survive an independent ten-hour run?](compounding.md#which-changes-survive-an-independent-ten-hour-run)
  - [What was available by hour ten?](compounding.md#what-was-available-by-hour-ten)
  - [Which names earned their place?](compounding.md#which-names-earned-their-place)
  - [How much did the next nine hours buy?](compounding.md#how-much-did-the-next-nine-hours-buy)
  - [What happened between 87 and 93?](compounding.md#what-happened-between-87-and-93)
  - [A failure during collection](compounding.md#a-failure-during-collection)

- [Can a failure predict which problem to revisit?](compounding.md#can-a-failure-predict-which-problem-to-revisit)
  - [Ordering the work already observed](compounding.md#ordering-the-work-already-observed)
  - [Changing the queue during learning](compounding.md#changing-the-queue-during-learning)
  - [Is an early admission a useful admission?](compounding.md#is-an-early-admission-a-useful-admission)

- [When is a repeated computation worth saving?](compounding.md#when-is-a-repeated-computation-worth-saving)

- [What has to happen before a new definition can earn a return?](compounding.md#what-has-to-happen-before-a-new-definition-can-earn-a-return)
  - [Learning new arguments and opening old calls](compounding.md#learning-new-arguments-and-opening-old-calls)
  - [When the archived code can be useful without a name](compounding.md#when-the-archived-code-can-be-useful-without-a-name)
  - [The value of a definition inside another program](compounding.md#the-value-of-a-definition-inside-another-program)

- [Does an operation survive a change of context?](compounding.md#does-an-operation-survive-a-change-of-context)
  - [The counterfactual for four apparently useful definitions](compounding.md#the-counterfactual-for-four-apparently-useful-definitions)
  - [Can the kernel name a recurring computation it was never asked for?](compounding.md#can-the-kernel-name-a-recurring-computation-it-was-never-asked-for)
  - [Do the recurring computations matter on another curriculum?](compounding.md#do-the-recurring-computations-matter-on-another-curriculum)

- [The three-pass coarsening test fails](compounding.md#the-three-pass-coarsening-test-fails)
  - [Repeating the curriculum with the integrated kernel](compounding.md#repeating-the-curriculum-with-the-integrated-kernel)

## [Abstraction over functions and programs about the store](depth-and-store.md)

- [X6 passes the stated depth-two test](depth-and-store.md#x6-passes-the-stated-depth-two-test)
  - [Beyond the exact examples](depth-and-store.md#beyond-the-exact-examples)
  - [Transfer to three functions](depth-and-store.md#transfer-to-three-functions)
  - [A different consumer of the same equivalence classes](depth-and-store.md#a-different-consumer-of-the-same-equivalence-classes)
  - [Is a question worth buying?](depth-and-store.md#is-a-question-worth-buying)
  - [Can the solver discover both missing arguments of a learned equation?](depth-and-store.md#can-the-solver-discover-both-missing-arguments-of-a-learned-equation)
  - [What must a missing function return?](depth-and-store.md#what-must-a-missing-function-return)
  - [Can a call answer a question that depends on another call?](depth-and-store.md#can-a-call-answer-a-question-that-depends-on-another-call)

- [X8 can describe several operations of its own store](depth-and-store.md#x8-can-describe-several-operations-of-its-own-store)
  - [Is there a legal input that distinguishes the rivals?](depth-and-store.md#is-there-a-legal-input-that-distinguishes-the-rivals)

## [Bringing a definition to a new type or input distribution](transfer.md)

- [What can persist across changes of value?](transfer.md#what-can-persist-across-changes-of-value)
  - [What licenses sharing an action?](transfer.md#what-licenses-sharing-an-action)
  - [What survives the full solver?](transfer.md#what-survives-the-full-solver)
  - [Using the same proof to transfer a function](transfer.md#using-the-same-proof-to-transfer-a-function)
  - [Equivalence of unfinished programs](transfer.md#equivalence-of-unfinished-programs)

- [Which implementation will still fit a new task?](transfer.md#which-implementation-will-still-fit-a-new-task)
  - [What did the extra definition buy?](transfer.md#what-did-the-extra-definition-buy)
  - [Where can a ground operation do useful work?](transfer.md#where-can-a-ground-operation-do-useful-work)
  - [What can the kernel pass to a learned function?](transfer.md#what-can-the-kernel-pass-to-a-learned-function)
  - [Does it compose in a different order?](transfer.md#does-it-compose-in-a-different-order)

- [Does the checkpoint itself contain what is needed?](transfer.md#does-the-checkpoint-itself-contain-what-is-needed)
  - [When a new name changes every old price](transfer.md#when-a-new-name-changes-every-old-price)
  - [Paying for the option to generalize](transfer.md#paying-for-the-option-to-generalize)

- [How much of a learned operation should transfer?](transfer.md#how-much-of-a-learned-operation-should-transfer)
  - [How much comes from earlier recipes?](transfer.md#how-much-comes-from-earlier-recipes)
  - [Can the kernel learn the choice?](transfer.md#can-the-kernel-learn-the-choice)
  - [A distribution that removes that cue](transfer.md#a-distribution-that-removes-that-cue)
  - [Can the known grammar rule out a placement?](transfer.md#can-the-known-grammar-rule-out-a-placement)
  - [Scheduler cost in a larger library](transfer.md#scheduler-cost-in-a-larger-library)

## [Using a requirement to divide a search](requirements.md)

- [The value can move even if the rule examines it](requirements.md#the-value-can-move-even-if-the-rule-examines-it)
  - [Which part of the change helped?](requirements.md#which-part-of-the-change-helped)
  - [Let the observation be refuted](requirements.md#let-the-observation-be-refuted)
  - [Check what counted as a public success](requirements.md#check-what-counted-as-a-public-success)
  - [Which variable supplied the element?](requirements.md#which-variable-supplied-the-element)
  - [What did a *successful* call fail to distinguish?](requirements.md#what-did-a-successful-call-fail-to-distinguish)
  - [Is ambiguity useful with a finite oracle?](requirements.md#is-ambiguity-useful-with-a-finite-oracle)
  - [What the integrated policy does](requirements.md#what-the-integrated-policy-does)
  - [Can a failure escape the branch in which it occurred?](requirements.md#can-a-failure-escape-the-branch-in-which-it-occurred)
  - [A successful refutation can make another answer more likely](requirements.md#a-successful-refutation-can-make-another-answer-more-likely)

- [How one more prefix can starve an entire search](requirements.md#how-one-more-prefix-can-starve-an-entire-search)
  - [Separate the two sources of evidence](requirements.md#separate-the-two-sources-of-evidence)
  - [Away from the prefix tests](requirements.md#away-from-the-prefix-tests)

## [Solving for missing function arguments](open-programs.md)

- [Can a learned open computation pay for itself?](open-programs.md#can-a-learned-open-computation-pay-for-itself)
  - [The cost of a shortcut](open-programs.md#the-cost-of-a-shortcut)
  - [What survived on the four reserved draws?](open-programs.md#what-survived-on-the-four-reserved-draws)
  - [Trying the same book on unrelated tasks](open-programs.md#trying-the-same-book-on-unrelated-tasks)

- [What if a learned operation can call several unknown functions?](open-programs.md#what-if-a-learned-operation-can-call-several-unknown-functions)
  - [A counterexample that reaches a library call](open-programs.md#a-counterexample-that-reaches-a-library-call)
  - [A trial on dictionaries that actually exist](open-programs.md#a-trial-on-dictionaries-that-actually-exist)

- [Choosing compatible definitions](open-programs.md#choosing-compatible-definitions)
  - [Turning differences under a binder into parameters](open-programs.md#turning-differences-under-a-binder-into-parameters)
  - [Sharing exclusions during dictionary search](open-programs.md#sharing-exclusions-during-dictionary-search)
  - [An independently checkable optimum](open-programs.md#an-independently-checkable-optimum)
  - [Does the learned dictionary pay for itself?](open-programs.md#does-the-learned-dictionary-pay-for-itself)
  - [Can different calls support the same output?](open-programs.md#can-different-calls-support-the-same-output)
  - [When one more example helps](open-programs.md#when-one-more-example-helps)

- [Which part of a failed call must persist?](open-programs.md#which-part-of-a-failed-call-must-persist)
  - [Shortening an explanation can hurt the next split](open-programs.md#shortening-an-explanation-can-hurt-the-next-split)
  - [Does the change help the actual releases?](open-programs.md#does-the-change-help-the-actual-releases)

- [Reusing one row when an answer changes](open-programs.md#reusing-one-row-when-an-answer-changes)
  - [How much gets through the rest of the solver?](open-programs.md#how-much-gets-through-the-rest-of-the-solver)
  - [Under a deployed dictionary and a finite teacher](open-programs.md#under-a-deployed-dictionary-and-a-finite-teacher)

## [Finding where a function argument belongs](learning-arguments.md)

- [Learning the missing arguments during discovery](learning-arguments.md#learning-the-missing-arguments-during-discovery)
  - [A small case that can be followed by hand](learning-arguments.md#a-small-case-that-can-be-followed-by-hand)
  - [What the switches do](learning-arguments.md#what-the-switches-do)
  - [A chart must determine the arguments of its answer](learning-arguments.md#a-chart-must-determine-the-arguments-of-its-answer)
  - [Did a potentially useful name ever get a trial?](learning-arguments.md#did-a-potentially-useful-name-ever-get-a-trial)
  - [How could an unusable name pass every trial?](learning-arguments.md#how-could-an-unusable-name-pass-every-trial)
  - [What should qualify as a possible use?](learning-arguments.md#what-should-qualify-as-a-possible-use)
  - [How much can a position map cost?](learning-arguments.md#how-much-can-a-position-map-cost)
  - [When do two position searches ask the same question?](learning-arguments.md#when-do-two-position-searches-ask-the-same-question)
  - [Does better scheduling on mirrors buy anything on new questions?](learning-arguments.md#does-better-scheduling-on-mirrors-buy-anything-on-new-questions)
  - [What repeats on two additional draws?](learning-arguments.md#what-repeats-on-two-additional-draws)
  - [Which part of a missing function problem is already settled?](learning-arguments.md#which-part-of-a-missing-function-problem-is-already-settled)
  - [What could the original admission decision have known?](learning-arguments.md#what-could-the-original-admission-decision-have-known)
  - [Does the extra vote help a deployed model?](learning-arguments.md#does-the-extra-vote-help-a-deployed-model)
  - [What can be reused from a price?](learning-arguments.md#what-can-be-reused-from-a-price)
  - [Who kept the alternative?](learning-arguments.md#who-kept-the-alternative)

## [What a library and a solver can learn together](joint-learning.md)

- [When does a partial decision justify sharing work?](joint-learning.md#when-does-a-partial-decision-justify-sharing-work)
  - [One additional public ARC solution](joint-learning.md#one-additional-public-arc-solution)

- [What can an answer tell us about a missing function?](joint-learning.md#what-can-an-answer-tell-us-about-a-missing-function)
  - [How much work do the restrictions save by themselves?](joint-learning.md#how-much-work-do-the-restrictions-save-by-themselves)
  - [Which change matters in the full scheduler?](joint-learning.md#which-change-matters-in-the-full-scheduler)
  - [How much generalizes to new tasks?](joint-learning.md#how-much-generalizes-to-new-tasks)
  - [Do counterexamples recover the lost generality?](joint-learning.md#do-counterexamples-recover-the-lost-generality)
  - [Which part of an unsolved problem can be shared?](joint-learning.md#which-part-of-an-unsolved-problem-can-be-shared)
  - [Returning a function problem to the solver](joint-learning.md#returning-a-function-problem-to-the-solver)
  - [Does that work for anything besides parity?](joint-learning.md#does-that-work-for-anything-besides-parity)
  - [When does a second search depend on the first dictionary?](joint-learning.md#when-does-a-second-search-depend-on-the-first-dictionary)

- [How much relation search reaches an X5 task?](joint-learning.md#how-much-relation-search-reaches-an-x5-task)
  - [What happens to old guards?](joint-learning.md#what-happens-to-old-guards)
  - [A learned operation can be in the wrong dictionary](joint-learning.md#a-learned-operation-can-be-in-the-wrong-dictionary)
  - [Limiting repeated ordinary searches](joint-learning.md#limiting-repeated-ordinary-searches)
  - [Is it the extra types or the search?](joint-learning.md#is-it-the-extra-types-or-the-search)

- [Learning with the solver that will use the dictionary](joint-learning.md#learning-with-the-solver-that-will-use-the-dictionary)
  - [When can a learned name fill a hole?](joint-learning.md#when-can-a-learned-name-fill-a-hole)
  - [What changes at service time?](joint-learning.md#what-changes-at-service-time)
  - [What did the route policy actually buy?](joint-learning.md#what-did-the-route-policy-actually-buy)
  - [What changes during training?](joint-learning.md#what-changes-during-training)
  - [A stronger consumer can train a weaker library](joint-learning.md#a-stronger-consumer-can-train-a-weaker-library)
  - [Two ways to lose at the catalog checkpoint](joint-learning.md#two-ways-to-lose-at-the-catalog-checkpoint)
  - [Was the changed definition responsible?](joint-learning.md#was-the-changed-definition-responsible)
  - [Does priority alone improve the release?](joint-learning.md#does-priority-alone-improve-the-release)

## [Learning from counterexamples and asking for more information](counterexamples.md)

- [Two uses of counterexamples](counterexamples.md#two-uses-of-counterexamples)
  - [An external, finite oracle](counterexamples.md#an-external-finite-oracle)
  - [Inside one problem](counterexamples.md#inside-one-problem)
  - [Which work does a quotient save?](counterexamples.md#which-work-does-a-quotient-save)

- [Can a counterexample preserve the work of a search?](counterexamples.md#can-a-counterexample-preserve-the-work-of-a-search)
  - [What is conserved](counterexamples.md#what-is-conserved)
  - [Checking the boundary](counterexamples.md#checking-the-boundary)
  - [What is recovered on the earlier tasks?](counterexamples.md#what-is-recovered-on-the-earlier-tasks)
  - [Does the reduction repeat with different teachers?](counterexamples.md#does-the-reduction-repeat-with-different-teachers)

- [Which evidence should cross a counterexample?](counterexamples.md#which-evidence-should-cross-a-counterexample)
  - [What if the oracle rejected the preferred program?](counterexamples.md#what-if-the-oracle-rejected-the-preferred-program)

- [A different order exposes an ambiguity](counterexamples.md#a-different-order-exposes-an-ambiguity)
  - [What did the final observation conceal?](counterexamples.md#what-did-the-final-observation-conceal)
  - [What could the teacher settle?](counterexamples.md#what-could-the-teacher-settle)
  - [Does searching for other histories still help on two new draws?](counterexamples.md#does-searching-for-other-histories-still-help-on-two-new-draws)
  - [What runs in the kernel](counterexamples.md#what-runs-in-the-kernel)
  - [When both kinds of calls use the same check](counterexamples.md#when-both-kinds-of-calls-use-the-same-check)
  - [An interruption is not a counterexample](counterexamples.md#an-interruption-is-not-a-counterexample)
  - [A simpler rival can also run out of time](counterexamples.md#a-simpler-rival-can-also-run-out-of-time)

- [Which question should the solver ask?](counterexamples.md#which-question-should-the-solver-ask)
  - [When 32 oracle rows still leave an ambiguity](counterexamples.md#when-32-oracle-rows-still-leave-an-ambiguity)
  - [When labels are scarce](counterexamples.md#when-labels-are-scarce)

## [Positions, values and ARC-AGI-1](grids.md)

- [Rectangular inputs, positions and values](grids.md#rectangular-inputs-positions-and-values)
  - [What can positions alone explain?](grids.md#what-can-positions-alone-explain)
  - [Can this work away from grids?](grids.md#can-this-work-away-from-grids)
  - [When a position supplies an argument](grids.md#when-a-position-supplies-an-argument)
  - [Ambiguity depends on the input space](grids.md#ambiguity-depends-on-the-input-space)
  - [How often should the kernel run its own candidate?](grids.md#how-often-should-the-kernel-run-its-own-candidate)

- [When can a larger address search pay for itself?](grids.md#when-can-a-larger-address-search-pay-for-itself)
  - [Sharing a rule across spaces](grids.md#sharing-a-rule-across-spaces)
  - [Which axes correspond?](grids.md#which-axes-correspond)
  - [Does a balanced action help?](grids.md#does-a-balanced-action-help)
  - [Reusing a surviving hypothesis](grids.md#reusing-a-surviving-hypothesis)
  - [What if one length is zero?](grids.md#what-if-one-length-is-zero)
  - [When the first observation can be empty](grids.md#when-the-first-observation-can-be-empty)

- [ARC-AGI-1 on the reserved half](grids.md#arc-agi-1-on-the-reserved-half)
  - [What survives a change of representation?](grids.md#what-survives-a-change-of-representation)

## [Learning a grammar from checked solutions](learned-grammars.md)

- [From syntax to a proposal](learned-grammars.md#from-syntax-to-a-proposal)

- [What the unrestricted diagnostic measures](learned-grammars.md#what-the-unrestricted-diagnostic-measures)

  - [Which results survive the original permissions?](learned-grammars.md#which-results-survive-the-original-permissions)

- [Paying for proposals inside a real search](learned-grammars.md#paying-for-proposals-inside-a-real-search)

  - [Development under a fixed solver](learned-grammars.md#development-under-a-fixed-solver)

- [An independent finite check](learned-grammars.md#an-independent-finite-check)

  - [A cutoff is shared across attempts](learned-grammars.md#a-cutoff-is-shared-across-attempts)

- [What happens on new tasks?](learned-grammars.md#what-happens-on-new-tasks)

  - [Which programs were actually new?](learned-grammars.md#which-programs-were-actually-new)

- [Would the ordinary policy test choose well?](learned-grammars.md#would-the-ordinary-policy-test-choose-well)

## [Can a learned equation suggest a program with missing arguments?](open-contexts.md)

- [Turning a side into a search](open-contexts.md#turning-a-side-into-a-search)

- [A change in the reserve can look like a change in knowledge](open-contexts.md#a-change-in-the-reserve-can-look-like-a-change-in-knowledge)

- [Two draws with the functions hidden](open-contexts.md#two-draws-with-the-functions-hidden)

- [A general equation can disappear before the solver runs](open-contexts.md#a-general-equation-can-disappear-before-the-solver-runs)

  - [Do more hours make the equations available?](open-contexts.md#do-more-hours-make-the-equations-available)

  - [Would access to a single side have helped?](open-contexts.md#would-access-to-a-single-side-have-helped)

- [What must an unknown body return?](open-contexts.md#what-must-an-unknown-body-return)

  - [Which observations are necessary?](open-contexts.md#which-observations-are-necessary)

  - [Frozen X5 dictionaries](open-contexts.md#frozen-x5-dictionaries)

  - [Hidden functions](open-contexts.md#hidden-functions)

  - [Would the accepted answers still pass?](open-contexts.md#would-the-accepted-answers-still-pass)

- [When a reply determines the next question](open-contexts.md#when-a-reply-determines-the-next-question)

  - [What the kernel retains](open-contexts.md#what-the-kernel-retains)

  - [Measuring both successes and exhaustions](open-contexts.md#measuring-both-successes-and-exhaustions)

  - [Conditional answers in service](open-contexts.md#conditional-answers-in-service)

  - [Did the new programs learn the intended computation?](open-contexts.md#did-the-new-programs-learn-the-intended-computation)

## [Which rows must a decision separate?](position-results.md)

- [A small counterexample that survives a change of test](position-results.md#a-small-counterexample-that-survives-a-change-of-test)

- [When does indexing pay?](position-results.md#when-does-indexing-pay)

- [Which observations could help on a grid?](position-results.md#which-observations-could-help-on-a-grid)

- [From an array to an ordinary program](position-results.md#from-an-array-to-an-ordinary-program)

- [Where did the budget go on the pilot?](position-results.md#where-did-the-budget-go-on-the-pilot)

- [What information did the reviewer have?](position-results.md#what-information-did-the-reviewer-have)

- [What survived two further draws?](position-results.md#what-survived-two-further-draws)

- [Did positions help on real training tasks?](position-results.md#did-positions-help-on-real-training-tasks)

## [What reaches a released model in X5?](x5-releases.md)

- [A new composition sample after repairing priority](x5-releases.md#a-new-composition-sample-after-repairing-priority)

  - [Where did the extra definitions go?](x5-releases.md#where-did-the-extra-definitions-go)

  - [What if only the solver changes?](x5-releases.md#what-if-only-the-solver-changes)

  - [Is the investment worth it?](x5-releases.md#is-the-investment-worth-it)

- [When a local change alters the learned dictionary](x5-releases.md#when-a-local-change-alters-the-learned-dictionary)

  - [What actually answered the questions?](x5-releases.md#what-actually-answered-the-questions)

  - [Did later definitions help?](x5-releases.md#did-later-definitions-help)

- [When can an old operation take a new function as an argument?](x5-releases.md#when-can-an-old-operation-take-a-new-function-as-an-argument)

  - [Cost at the end of the run](x5-releases.md#cost-at-the-end-of-the-run)

  - [Do the two interventions help each other?](x5-releases.md#do-the-two-interventions-help-each-other)

  - [Where the learned parameters go](x5-releases.md#where-the-learned-parameters-go)

  - [Which layer accounts for service?](x5-releases.md#which-layer-accounts-for-service)

- [Is a good dependency a good search choice?](x5-releases.md#is-a-good-dependency-a-good-search-choice)
