# Session: 2026-12-15 — JMP theoretical model: cdf notation Q&A

## Objective
Answer conceptual/notation questions about the theoretical model in
`writeup/.../job_app_jmp.tex` (Setup subsection, line 257; Channel B appendix ~lines 859-890).

## Changes Made
- None to the paper. Q&A only.

## Key Points Discussed
| Question | Answer |
|----------|--------|
| ∂F(·;m)/∂m ≤ 0 vs ∂F(θ;m)/∂m ≤ 0 | Use θ form (already in text); recommend adding "for all θ ∈ (0, θ̄)" |
| Is ∂F/∂m = f? | No — f = ∂F/∂θ; link is only via cross-partial ∂f/∂m = ∂(∂F/∂m)/∂θ |
| Does ∂F/∂m < 0 mean negative probability? | No — rate of change, F stays in [0,1] |
| Is Θ the same as F(·;m)? | No; Θ not used in model (only preamble font redefinition) |
| Is the support random? | No — fixed set (0, θ̄), independent of m (needed for vanishing boundary term) |
| Meaning of "θ drawn from F(·;m)" | θ random, F gives probabilities; utility observes draw, regulator knows only F |

- Proposed rewrite "θ is a realization of random variable Θ with cdf F(·;m)": not wrong, more precise; flagged parallel c ~ G(·;m) sentence (line 261) for consistency, Θ unused elsewhere, "both of which depend", add support-invariant-in-m clause.

## Open Questions / Next Steps
- Optional edit: add "for all θ ∈ (0, θ̄)" after the FOSD assumption at line 257 (not yet made; awaiting user).

## Implementation (after user chose realization-style notation)
- Fast-forwarded local master to origin/master bc84825 (Overleaf merge already on GitHub; overleaf/main identical for job_app_jmp.tex).
- job_app_jmp.tex line 257: "both depend" fix -> "where F and f depend on pollution m but the support does not"; added F(θ;m)=Pr(Θ≤θ).
- line 295: distribution of compliance-cost type θ -> Θ.
- line 261: user's C sentence said C "is a ... cdf" -> fixed to "realization of random variable C with ... cdf G"; restored support-invariance clause; added G(c;m)=Pr(C≤c).
- pdflatex compile in scratchpad: exit 0, no errors. Not committed.
- Open: FOSD quantifier uses closed [0,θ̄] while support is open (0,θ̄) — flagged to user.
- User approved: changed quantifier to (0,θ̄); compiled OK; committed on branch, ff-merged to master, pushed to origin.
