# Note to colleagues, December 11 2026 

I’ve been trying to unify the discrete hypergraph in lisploop (which is basically a relational database, seeded and connected through VM computation) with deep learning vector representations & our continuous hypergraph implementation. 
Program synthesis, like pretty much any other problem-solving task, comes down to search.  Since it's in a discrete space, it is combinatorial search order O(b^d) where b is the branching factor (number of operators or library members) and d is the depth (maximum depth of the AST).  Lisploop currently runs out of steam around depth 12, which is already enough to make it superhuman and super-codex on a few tasks.  This shallow limit is related to Amdhal's law, roughly the curse of dimensionality; decreasing depth by growing the library is constrained my Milton's utility problem (to know which library primitives to select, you need to do more computation..)

One way to attack the curse by looking for equivalences, which in the kernel are always guarded or behind an if statement: "if this holds, these things are the same".  Equivalences quotient hypothesis space dramatically because they themselves can be abstract symbolic expressions - they can describe whole branches and regions of search space.   They can also be propagators, like the laws of algebra.  Lisploop learns them through observational equivalence: executing statements on the VM given some real data and seeing what happens.  The results are hashed, which makes equivalence testing within one table O(1) = fast. 

The issue is that this one fast form of equivalence is not very general, only scales so far, and does not induce new abstractions.  Anti-unification does generate denovo abstractions (find a pattern, record the substitutions that make it true in different contexts), is a linear time deterministic algorithm, but again it's rather restricted.  Both are instances of the graph isomorphism problem, which allows you to do "pretty much all" the space-factorization that is desired: 

- Library primitives are common patterns in the DAG or execution graph, lifted per context. 
- Search heuristics are common patterns in the search tree, modulo expressions evaluated on them.
- Search strategies are higher-order functions that pattern search, given library functions and the fibers that define them.  (Fibers are where the graph gets promoted to a hypergraph..)
- Sudoku strategies are exactly lifted graph isomorphisms on propagation chains rather than search graphs. 

Primary issue is that solving graph isomorphism is NP-hard, and so must be attacked tangentally, or using domain-specific algorithms. Some are unavoidable, I think, like inverse-indexing solvers. Others are not, yet AI agents are prone to smuggling 'monkeypatches' into the kernel.   The other issue is that it's not the whole of the solution; you still need to do top-down enumerative synthesis to generate new spaces, which then can be aligned via isomorphism.  In the real world you also need graph inference: given data and experiments, these n things are related by some conserved computation (like a map).  (How this relates to the contested idea of 'causality' is open..)

Graph isomorphism can be approximated via color refinement: start with all nodes as the same color, each node makes a multiset of all the colors of its neighbors and uses a hash of that to update its color, repeat until no node changes color.  This algorithm is limited to 1-hop Weisfeiler-Leman or 1-WL discrimination: many graphs, even simple ones like two triangles vs one hexagon, cannot be distinguished with it.  In the absence of additional information (like node particulars or position encoding), graph neural networks and transformers are bound by the same 1-WL limit.  This limits the representations they can compute, and hence representations they can learn.  Hypergraph, being a two-hop operation, is not bound by this limit - it can tell a hexagon and two triangles apart even without position encoding.  (The fact that it's trivial with posenc is a lesson worth internallizing, though I do not claim to have done so.)

Which brings us to the AI-generated content: 
--------------------
B. How Deep Learning solves this implicitly in ℝᵈ—and what it trades away 
 
 Your connection to docs/prompt4.md:187-200 is exact: 
 • GNN message passing and Transformer self-attention are continuous, differentiable 1- 
 WL quotienting. Summing/pooling transformed neighbor vectors (∑ⱼ αᵢⱼVxⱼ) is a 
 permutation-invariant multiset hash into ℝᵈ. Isomorphic subgraphs automatically map to 
 identical vectors, and nearly isomorphic structures land nearby, giving DL one uniform 
 algorithm (matrix multiply + softmax) for O(1) approximate addressing across every 
 level. 
 • Why DL still hits an algorithmic wall on synthesis—and why v2 needs exact discrete 
 fibers alongside coarse geometry: 
	 1. Smooth embeddings blur |fiber| = 0, |fiber| = 1, and |fiber| = 2: In ℝᵈ, an 
	 impostor fitting 84/85 rows sits right next to truth. In store.lisp, |fiber| = 0 
	 certifies 100% branch elimination, and |fiber| = 1 materializes an exact :target 
	 column that collapses O(bd₁+d₂) → O(bd₁ + bd₂). 
	 2. 1-WL ceiling still applies to DL: Standard GNNs and un-anchored attention are 
	 provably bounded by 1-WL; to break regular symmetries they also rely on symmetry- 
	 breaking individualization (positional encodings, random node features, or 
	 autoregressive token sampling). 
	 3. Where DL-like geometry does fit in v2: As the lossy heuristic addressing layer 
	 (vocab.lisp’s words tuple)
--------------------
"permutation-invariant multiset hash into \mathbb{R}^d" is just a fancy way of saying what the "Faith and fate" paper said: transformers match flattened subgraphs.  Now that I've banged my head against lisploop for a month or so, I really respect / understand this essential simplification.  To not match flattened graphs, you need signals with higher arity than the edges themselves; I think this is what Gemini means by fibers above; contextual creation of fibers is of course a lift, abstraction.  It means that the messages are compositional in-and-of themselves, not flattened vectors.  Kevin's (RIP, so to speak) many experiments all were pushing against this same 1-WP limit, think. 

Flat matching allows for self-organization, though, and with this generalization where continuous geometries mathematically hold.  In cases where it's not (and I'm unsure what fraction of problems this is), then it can be exponentially less efficient in both samples and compute.  This is consistent with the post from last week where vector embeddings are asymptotically representation efficient, but only quadratically compute efficient.  We need to make them exponentially compute efficient, too, which means topological induction: removing connectivity between spaces .. but oh wait, isn't that the same problem as partitioning and quotienting search space?!?

Yes, and it leads us to a strange-loop.  I said in some of the old blog posts that it's a generator function for abstractions, and I think that remains correct; another way of putting it is that its the active form of the statement "conservation is conserved".  The four examples of graph isomorphism are the same algorithm applied to different data and different abstraction levels.  Making an algorithm to implement this observed symmetry is very hard, though: 

- Coercing AI agents to code it up elegantly runs against the problem that this is new & outside most all training data
- It's very hard to make a meta-system that is more efficient than a direct evaluator search.  The meta level almost always adds more cost than it saves, which is again Milton's utility problem.  
- It may not be possible to induce topological spaces without going through a geometric relaxation first; the brain, with its extensive super high-d hardware, is basically an example to the contrary.  Even if it is possible, i'm not sure if I've formulated the problem soundly enough to formulate an algorithm.  
- The deeper problem is that I simply am learning all these things as I go along, and know for certain that this understanding is incomplete and wrong in many ways.  But hey - that's research! 
