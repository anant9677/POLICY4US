# POLICY4US 0.3.3

*Part of the GIS4US family of research tools.*

POLICY4US is a desktop app for macOS and Windows that treats policy texts as data. Everything in it is an **established, citable method** of corpus-assisted discourse analysis (Baker et al. 2008) and content analysis (Krippendorff 2004), together with built-in validation and a replication package. All processing happens locally on your own machine -- nothing is uploaded anywhere.

> **Design rule for v0.2:** an unvalidated default counts as an untested measurement claim, so POLICY4US ships none. The dictionary is your own instrument. The modal classes come from a published grammar. Every statistic follows its original formula, and the tests check those formulas against hand calculations or reference implementations.

---

## Install

### Easiest: download the ready-made installer

Grab the latest build for your platform from the Releases page:
**https://github.com/anant9677/POLICY4US/releases/latest**

- **macOS:** download `POLICY4US-<version>-macOS.dmg`, open it, drag POLICY4US into Applications. It bundles its own copy of R and every package, so **no R install and no Terminal needed** -- just double-click to run it afterwards. It opens in its own native window (not a browser tab).
- **Windows:** download `POLICY4US-<version>-x64.exe` and run the installer. This first Windows build is Phase 1: it wraps the app but does **not** bundle R yet, so R 4.1+ and the packages in `packages.txt` need to already be installed on that machine (run `install.sh`'s package-install step, or install them manually).

**First-launch security warnings are expected right now, on both platforms** -- this is an independently-published app without a (paid) code-signing certificate yet, not a sign anything is wrong:
- **macOS** will say it "cannot check [the app] for malicious software." Right-click the app (not double-click) and choose **Open**, or go to System Settings > Privacy & Security and click **Open Anyway**. Details and how to remove this permanently: `mac/NOTARIZATION.md`.
- **Windows** will show "Windows protected your PC." Click **More info**, then **Run anyway**. Details and how to remove this permanently: `desktop/CODE_SIGNING.md`.

### From source (for development, or to build it yourself)

1. **R 4.1 or newer.** If R is not installed, get it from https://cran.r-project.org/bin/macosx/. On Apple silicon (M1/M2/M3), use the *arm64* .pkg.
2. Unzip into `~/Downloads/restR/`, then run in Terminal:

```bash
bash ~/Downloads/restR/POLICY4US/install.sh --test
```

The installer does the following:
- installs the R packages;
- syntax-checks every file;
- runs all 419 tests;
- builds `~/Applications/POLICY4US.app` and opens it.

| Task | Command |
|---|---|
| Update | `bash install.sh` again |
| Uninstall | `bash install.sh --uninstall` |
| Log | `~/Library/Logs/POLICY4US.log` |
| Build a distributable, self-contained .dmg | `bash mac/build_dmg.sh` (see `mac/NOTARIZATION.md` to also sign/notarize it) |

Closing the window stops R. Reloading the page does not stop it. While POLICY4US runs, its icon stays in the Dock; to quit, close the POLICY4US window rather than using Quit from the Dock. If no window connects within 2 minutes (for example, the browser failed to open), R stops by itself.

---

## Workflow and methods

The **Guide** tab walks through this exact order, step by step, with what to check before moving on. The **Methods & References** tab gives every method below its formula and a clickable DOI/ISBN, so you can verify each one directly against its source. Both are collapsible: open only the step or method you need, and any number can be open at once.

| Tab | Method | Reference |
|---|---|---|
| **1 Documents** | Text extraction (PDF, DOCX, PPTX, ODT, RTF, HTML, TXT, MD -- pick files or a whole folder at once), cleaning, SHA-256 checksum of every original file, cleaned-text download | - |
| **2 Overview** | Words, types, sentences, mean sentence length; **frequency list** per 10,000 words with range | standard corpus practice |
| **3 Keywords** | Keyness: log-likelihood G2 as in the UCREL calculator (2-cell form); **Log Ratio** effect size; critical values 3.84 / 6.63 / 10.83 / 15.13 | Dunning 1993; Rayson & Garside 2000; Hardie 2014 |
| **4 Collocates** | Window collocates (L/R span) with **MI**, **t-score** and **LL**; minimum co-occurrence | Church & Hanks 1990; Church et al. 1991; Dunning 1993; Evert 2008 |
| **5 Concordance** | KWIC lines and **dispersion** plot | standard corpus practice |
| **6 Dictionary** | Dictionary-based content analysis with **your own** categories. Counts per 10,000 words, term breakdown, version id, save/load as .txt | Krippendorff 2004 |
| **7 Modality** | Modal verbs and semi-modals in Biber et al.'s three semantic classes, per 1,000 words | Biber et al. 1999; Fairclough 2003 |
| **8 Validation** | Random sample of matches (seed recorded) coded Relevant / Not relevant, giving **precision with a Wilson 95% CI**. A blind sheet goes to a second coder, giving **Cohen's kappa** and **Krippendorff's alpha** | Wilson 1927; Cohen 1960; Krippendorff 2004; Grimmer & Stewart 2013 |
| **9 Export** | Excel workbook, **replication package (.zip)**, a cited **methods note** written from your exact settings, and project save/open | - |
| **Guide** | Step-by-step walkthrough of the workflow above: what each step does, why it comes where it does, what to check before moving on | - |
| **Methods & References** | The formula, the citation and a verifiable DOI/ISBN/URL link for every statistic in this table, plus the live methods note for your current run | - |

### Recommended order (makes the analysis defensible)

1. Upload the corpus. Check each label, year and the cleaned text.
2. Explore inductively with Frequency, Keywords, Collocates and Concordance.
3. Write the dictionary from theory/literature plus step 2, then **freeze** it (*Save .txt*; note its version id).
4. **Validate** in tab 8:
   - code at least 50 hits per category;
   - report precision with its 95% CI;
   - have a second coder do 10–20% of the hits;
   - report kappa and alpha (benchmarks: alpha ≥ 0.80, or ≥ 0.667 for tentative conclusions).
5. Export the replication package and the methods note, and deposit them (OSF/Zenodo).

### What changed from v0.1 (removed because it was not an established, tested method)

- **Removed the default theme dictionary** ("Numbers & Growth", "Nature & Sustainability" ...). It was my own construction and had never been validated.
- **Removed the 5-level modality lexicon** (Binding / Commitment / Advisory / Aspirational / Possibility) and the "strongest modality" priority rule. They are replaced by the published Biber et al. (1999) classes.
- **Removed the "Modality x Theme" chart.** It was an untested composite measure.
- **Removed the chi-squared keyness option** (log-likelihood is the recommended statistic) and the **type-token ratio** (it depends on text length).

### Things to know

- **Matches are not meanings.** Always check them in Concordance and in Validation.
- **Scanned PDFs have no text layer.** POLICY4US warns you when this happens. Run OCR first (for example *ocrmypdf*).
- **Text cleaning uses heuristics.** It removes repeating headers and footers and re-flows wrapped lines. Check the preview; the cleaned texts are archived in the replication package so that reviewers can see exactly what was analysed.
- **Keywords compare corpora.** Compare documents of similar genre, and report the target, reference, minimum frequency and threshold (the methods note does this for you).
- **Two forms of G2.** POLICY4US uses the Rayson & Garside (2000) form used by the UCREL log-likelihood calculator. Some software reports the full 4-cell G2 (Dunning 1993), which gives slightly different values but the same direction. The test suite documents the difference.
- **"shall" in Biber et al.** Biber et al. place "shall" under volition/prediction. In legal drafting it usually signals obligation. If you move it, the lexicon version id changes and the methods note reports the change.

---

## Tests (419 expectations)

- **Reference checks:**
  - G2 against a hand calculation of the Rayson & Garside formula, and against quanteda's 4-cell G2;
  - collocation O/E/MI/t/LL against a worked hand example;
  - the Wilson CI against `prop.test(correct = FALSE)`;
  - kappa and alpha against the `irr` package (`kappa2`, `kripp.alpha`);
  - SHA-256 against the system `sha256sum`/`shasum`.
  - every reference in the **Methods & References** tab has exactly one verifiable identifier (DOI, URL or ISBN) and is actually cited by the method card that uses it, so a typo'd or missing citation fails the build rather than shipping silently.
- **Behaviour:** text cleaning, the matching engine, the Biber classes (including the month "May"), sampling reproducibility, import/export, the replication package contents, and every Shiny module (`shiny::testServer`).
- **What the tests cannot show:** whether *your* dictionary measures what you intend. That is what tab 8 is for.

To run the tests manually:

```r
setwd("~/Downloads/restR/POLICY4US/tests"); testthat::test_dir("testthat")
```

## Code structure (golem-style modules)

```
app.R                 entry point (Shiny auto-loads R/)
R/utils_text.R        normalisation, header/footer removal, re-flow, labels, years
R/fct_ingest.R        PDF / DOCX / PPTX / ODT / RTF / HTML / TXT reading, checksums, document table
R/fct_categories.R    list parser, Biber lexicon, regex engine, hit extraction, version id
R/fct_analysis.R      sentences, frequency, keyness, collocates, KWIC, category profiles
R/fct_validation.R    sampling, Wilson CI, precision, Cohen's kappa, Krippendorff's alpha
R/fct_plots.R         ggplot2 figures (Okabe-Ito palette)
R/fct_export.R        references, methods note, Excel, replication package, project save/load
R/mod_*.R             one Shiny module per tab
tests/testthat/       unit, reference and module tests
mac/                  launcher, start.R, window opener, Info.plist, icon, dependency installer
desktop/              Electron shell for the Windows .exe build (electron-builder + NSIS)
.github/workflows/    CI that builds the Windows installer on a real Windows runner
```

## References

Baker, P., Gabrielatos, C., KhosraviNik, M., Krzyzanowski, M., McEnery, T., & Wodak, R. (2008). A useful methodological synergy? Combining critical discourse analysis and corpus linguistics to examine discourses of refugees and asylum seekers in the UK press. *Discourse & Society, 19*(3), 273-306.
Benoit, K., et al. (2018). quanteda: An R package for the quantitative analysis of textual data. *JOSS, 3*(30), 774.
Biber, D., Johansson, S., Leech, G., Conrad, S., & Finegan, E. (1999). *Longman Grammar of Spoken and Written English*. Longman.
Church, K. W., & Hanks, P. (1990). Word association norms, mutual information, and lexicography. *Computational Linguistics, 16*(1), 22-29.
Church, K., Gale, W., Hanks, P., & Hindle, D. (1991). Using statistics in lexical analysis. In U. Zernik (Ed.), *Lexical Acquisition* (pp. 115-164). Erlbaum.
Cohen, J. (1960). A coefficient of agreement for nominal scales. *Educational and Psychological Measurement, 20*(1), 37-46.
Dunning, T. (1993). Accurate methods for the statistics of surprise and coincidence. *Computational Linguistics, 19*(1), 61-74.
Evert, S. (2008). Corpora and collocations. In A. Ludeling & M. Kyto (Eds.), *Corpus Linguistics: An International Handbook* (Vol. 2, pp. 1212-1248). de Gruyter.
Fairclough, N. (2003). *Analysing Discourse: Textual Analysis for Social Research*. Routledge.
Grimmer, J., & Stewart, B. M. (2013). Text as data. *Political Analysis, 21*(3), 267-297.
Hardie, A. (2014). *Log Ratio - an informal introduction*. CASS, Lancaster University.
Krippendorff, K. (2004). *Content Analysis: An Introduction to Its Methodology* (2nd ed.). Sage.
Rayson, P., & Garside, R. (2000). Comparing corpora using frequency profiling. *Proceedings of the Workshop on Comparing Corpora*, ACL 2000, 1-6.
Wilson, E. B. (1927). Probable inference, the law of succession, and statistical inference. *JASA, 22*(158), 209-212.

## Licence, citation and development note

MIT licence (see `LICENSE`). Citation metadata is in `CITATION.cff`. Cite the Zenodo DOI of the version you used.

**DOI.** All versions (concept DOI, always resolves to the latest): https://doi.org/10.5281/zenodo.24238710. This version, 0.3.2: https://doi.org/10.5281/zenodo.24652284.
Development note: the code was written with the assistance of Claude (Anthropic) and checked by the author against the test suite.

## Roadmap (your own extensions, later)

AI-assisted WPR and argumentation coding with human review, a social actor matrix, and diachronic comparison matrices. These will be added as clearly separated, opt-in modules that go through the same validation layer.
