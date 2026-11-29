# POLICY4US news

## 0.3.1 (2026-11-29)

- The nine cards in **Guide** and the nine cards in **Methods & References** are now a collapsible accordion instead of nine cards stacked open at once: each tab opens with its first card expanded and the rest collapsed to a one-line heading, and any number of cards can be expanded at the same time (expanding one never closes another). Nothing moved, was reworded, or changed meaning -- same nine steps, same nine methods, same citations -- only how much of the page is visible before you choose to open something.
- Fixed a test (`test-plots.R`) that failed under ggplot2 4.x (R 4.6+): it checked a plot label that ggplot2 >= 4.0 only fills in once the plot is rendered, not when it is built. No analysis, plotting or export code changed -- the plots themselves were never wrong, only the test was checking them the wrong way on newer ggplot2.

## 0.3.0 (2026-11-29)

- New **Methods & References** tab: every statistic POLICY4US reports (keyness G2 + Log Ratio, MI/t-score/LL collocates, dictionary-based content analysis, Biber et al. modality classes, Wilson CI, Cohen's kappa, Krippendorff's alpha) now has its formula, its citation, and a clickable DOI/ISBN link shown in the app itself, so a reader can check the method without leaving POLICY4US. The reference list (`REFERENCES`) is now a structured record per citation (what it's used for, and a verified DOI, URL or ISBN) rather than a flat text list; the Export tab and the replication package's `references.txt` draw from the same structured list, so the app and the exported package can never disagree about a citation.
- New **Guide** tab: a step-by-step walkthrough of all nine numbered tabs, in the order they are meant to be used, explaining what each step does, why it comes where it does, and what to check before moving to the next one (including the step 3-5 <-> step 6 loop, and the "freeze the dictionary before validating" rule).
- Both tabs are documentation only: no analysis code, no statistic, and no default changed.
- New tests cover the reference data's internal consistency, the identifier-formatting helpers, that every Methods card actually cites a reference that exists, and that the Guide covers all nine steps in order; the live-browser smoke test now also visits both new tabs.

## 0.2.4 (2026-11-15)

- Document labels no longer repeat the year when the label already contains it ("Tourism Policy 1982", not "Tourism Policy 1982 (1982)"); a test covers this.
- Documentation and methods-note wording tidied. No changes to any statistic.

## 0.2.3 (2026-11-15), doi:10.5281/zenodo.24238788

- The name is written in capitals, POLICY4US, everywhere (app, window title, files, exports, methods note).
- README and CITATION.cff carry the Zenodo DOIs.
- No changes to the analysis code.

## 0.2.2 (2026-11-15), doi:10.5281/zenodo.24238711

- First public release.
