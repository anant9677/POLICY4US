# fct_export.R -----------------------------------------------------------------
# Provenance (checksums, versions), cited methods note, Excel export,
# replication package and project save/load.

APP_VERSION <- "0.3.2"

# Every reference used anywhere in POLICY4US (methods note, replication package,
# Export tab, Methods & References tab), as structured records rather than
# plain strings, so the app can show a verifiable link (DOI, or the best
# available stable identifier) next to every citation, not just the author/year.
# `doi`/`url`/`isbn` are mutually exclusive: at most one is set, in that order
# of preference. All were checked against the publisher/ACL-Anthology/DOI
# record itself (not guessed from the citation's shape) when this list was
# last reviewed (2026-11-29) -- see the "How these were checked" note in the
# Methods & References tab. A reference with none of the three genuinely has
# no stable online identifier (true of several pre-2000 edited-volume
# chapters and books); that is stated as such, never left silently blank.
REFERENCES <- list(
  list(key = "rayson_garside_2000", used_for = "Keyness: log-likelihood G2 critical values and reporting convention",
       citation = "Rayson, P., & Garside, R. (2000). Comparing corpora using frequency profiling. In Proceedings of the Workshop on Comparing Corpora (ACL 2000), 1-6.",
       doi = "10.3115/1117729.1117730"),
  list(key = "dunning_1993", used_for = "Keyness G2 formula; collocation log-likelihood (LL)",
       citation = "Dunning, T. (1993). Accurate methods for the statistics of surprise and coincidence. Computational Linguistics, 19(1), 61-74.",
       url = "https://aclanthology.org/J93-1003/"),
  list(key = "hardie_2014", used_for = "Keyness: Log Ratio effect size",
       citation = "Hardie, A. (2014). Log Ratio - an informal introduction. ESRC Centre for Corpus Approaches to Social Science (CASS), Lancaster University.",
       url = "https://cass.lancs.ac.uk/log-ratio-an-informal-introduction/"),
  list(key = "church_hanks_1990", used_for = "Collocation: Mutual Information (MI)",
       citation = "Church, K. W., & Hanks, P. (1990). Word association norms, mutual information, and lexicography. Computational Linguistics, 16(1), 22-29.",
       url = "https://aclanthology.org/J90-1003/"),
  list(key = "church_et_al_1991", used_for = "Collocation: t-score",
       citation = "Church, K., Gale, W., Hanks, P., & Hindle, D. (1991). Using statistics in lexical analysis. In U. Zernik (Ed.), Lexical Acquisition (pp. 115-164). Hillsdale, NJ: Erlbaum.",
       note = "Pre-DOI-era edited-volume chapter; no stable online identifier found."),
  list(key = "evert_2008", used_for = "Collocation: LL via a 2x2 contingency table",
       citation = "Evert, S. (2008). Corpora and collocations. In A. Ludeling & M. Kyto (Eds.), Corpus Linguistics: An International Handbook (Vol. 2, pp. 1212-1248). Berlin: De Gruyter Mouton.",
       doi = "10.1515/9783110213881.2.1212"),
  list(key = "krippendorff_2004", used_for = "Dictionary-based content analysis; Krippendorff's alpha",
       citation = "Krippendorff, K. (2004). Content Analysis: An Introduction to Its Methodology (2nd ed.). Thousand Oaks, CA: Sage.",
       isbn = "978-0-7619-1544-7"),
  list(key = "biber_et_al_1999", used_for = "Modality: semantic classes of modal/semi-modal verbs",
       citation = "Biber, D., Johansson, S., Leech, G., Conrad, S., & Finegan, E. (1999). Longman Grammar of Spoken and Written English. Harlow: Longman.",
       isbn = "0-582-23725-4"),
  list(key = "fairclough_2003", used_for = "Modality read as a marker of commitment",
       citation = "Fairclough, N. (2003). Analysing Discourse: Textual Analysis for Social Research. London: Routledge.",
       isbn = "978-0-415-25893-7"),
  list(key = "wilson_1927", used_for = "Validation: 95% confidence interval for precision",
       citation = "Wilson, E. B. (1927). Probable inference, the law of succession, and statistical inference. Journal of the American Statistical Association, 22(158), 209-212.",
       doi = "10.2307/2276774"),
  list(key = "cohen_1960", used_for = "Inter-coder reliability: Cohen's kappa",
       citation = "Cohen, J. (1960). A coefficient of agreement for nominal scales. Educational and Psychological Measurement, 20(1), 37-46.",
       doi = "10.1177/001316446002000104"),
  list(key = "grimmer_stewart_2013", used_for = "Why dictionary hits are validated, not trusted outright",
       citation = "Grimmer, J., & Stewart, B. M. (2013). Text as data: The promise and pitfalls of automatic content analysis methods for political texts. Political Analysis, 21(3), 267-297.",
       doi = "10.1093/pan/mps028"),
  list(key = "baker_et_al_2008", used_for = "Overall approach: corpus-assisted discourse studies",
       citation = "Baker, P., Gabrielatos, C., KhosraviNik, M., Krzyzanowski, M., McEnery, T., & Wodak, R. (2008). A useful methodological synergy? Combining critical discourse analysis and corpus linguistics to examine discourses of refugees and asylum seekers in the UK press. Discourse & Society, 19(3), 273-306.",
       doi = "10.1177/0957926508088962"),
  list(key = "benoit_et_al_2018", used_for = "Software: quanteda (tokenisation, corpus and dfm engine)",
       citation = "Benoit, K., Watanabe, K., Wang, H., Nulty, P., Obeng, A., Muller, S., & Matsuo, A. (2018). quanteda: An R package for the quantitative analysis of textual data. Journal of Open Source Software, 3(30), 774.",
       doi = "10.21105/joss.00774")
)

#' The one stable identifier for a reference record, as a markup-free string,
#' in the fixed preference order doi > url > isbn > "no stable identifier found".
reference_identifier <- function(ref) {
  if (!is.null(ref$doi))  return(paste0("https://doi.org/", ref$doi))
  if (!is.null(ref$url))  return(ref$url)
  if (!is.null(ref$isbn)) return(paste0("ISBN ", ref$isbn))
  "no stable online identifier found"
}

#' One reference as a single plain-text line (citation + identifier), for
#' references.txt and the Excel export -- never for in-app display (that
#' needs a clickable link; see mod_methods.R / mod_export.R).
reference_line <- function(ref) paste0(ref$citation, "  [", reference_identifier(ref), "]")

REFERENCES_TEXT <- vapply(REFERENCES, reference_line, character(1))

#' One reference's identifier as a clickable in-app link (DOI/URL), or a
#' plain muted note when the reference genuinely has no stable one.
reference_link <- function(ref) {
  if (!is.null(ref$doi)) {
    href <- paste0("https://doi.org/", ref$doi)
    return(shiny::tags$a(href = href, target = "_blank", rel = "noopener", paste("DOI:", ref$doi)))
  }
  if (!is.null(ref$url)) {
    return(shiny::tags$a(href = ref$url, target = "_blank", rel = "noopener", "link"))
  }
  if (!is.null(ref$isbn)) {
    return(shiny::tags$span(class = "text-muted", paste("ISBN", ref$isbn)))
  }
  shiny::tags$span(class = "text-muted fst-italic", ref$note %||% "no stable online identifier found")
}

#' SHA-256 of a file (input integrity / provenance)
file_sha256 <- function(path) digest::digest(file = path, algo = "sha256")

pkg_versions <- function() {
  p <- c("quanteda", "quanteda.textstats", "stringi", "pdftools", "officer", "shiny", "digest")
  paste(sprintf("%s %s", p, vapply(p, function(x) as.character(utils::packageVersion(x)), "")),
        collapse = "; ")
}

session_text <- function() {
  paste(c(paste("POLICY4US", APP_VERSION), utils::capture.output(utils::sessionInfo()),
          paste("poppler (PDF engine):", tryCatch(pdftools::poppler_config()$version, error = function(e) "unknown"))),
        collapse = "\n")
}

#' Auto-generated methods paragraph documenting exactly what was run, with citations
methods_note <- function(docs, themes, lexicon, keyness_settings = NULL,
                         colloc_settings = NULL, precision = NULL, agreement = NULL) {
  docs_txt <- paste(sprintf("%s [%s; SHA-256 %s...]", docs$display, docs$file,
                            substr(ifelse(is.na(docs$sha256), "n/a", docs$sha256), 1, 12)),
                    collapse = "; ")
  out <- c(
    paste0("Corpus. The corpus comprised ", nrow(docs), " policy documents: ", docs_txt, ". ",
           "Text was extracted from the original files (pdftools/poppler for PDF, officer for DOCX), cleaned ",
           "(running headers/footers and page numbers removed, hyphenated line-breaks re-joined, wrapped lines re-flowed) ",
           "and segmented into sentences with ICU boundary rules. Word counts exclude punctuation, numbers and symbols. ",
           "The cleaned texts are archived in the replication package."),
    paste0("Approach. The analysis follows corpus-assisted discourse studies, combining frequency, keyword, collocation and ",
           "concordance analysis with qualitative reading (Baker et al., 2008), implemented with quanteda (Benoit et al., 2018).")
  )
  if (!is.null(keyness_settings)) {
    out <- c(out, sprintf(paste0(
      "Keywords. Keyness was computed with the log-likelihood statistic G2 (Dunning, 1993) as specified by Rayson and Garside (2000), ",
      "with Log Ratio as effect size (Hardie, 2014; 0.5 added to zero frequencies). Target: %s. Reference: %s. ",
      "Minimum combined frequency %d; English stop-words %s. Keywords are reported at G2 >= %.2f (%s, 1 d.f.)."),
      paste(keyness_settings$target, collapse = ", "), paste(keyness_settings$reference, collapse = ", "),
      keyness_settings$min_count, if (keyness_settings$remove_stopwords) "excluded" else "included",
      keyness_settings$threshold, names(LL_CRITICAL)[match(keyness_settings$threshold, LL_CRITICAL)]))
  }
  if (!is.null(colloc_settings)) {
    out <- c(out, sprintf(paste0(
      "Collocation. Collocates of '%s' (f = %d) were identified in a window of %d words left and %d right within documents ",
      "(N = %d words), reporting Mutual Information (Church & Hanks, 1990), t-score (Church et al., 1991) and log-likelihood ",
      "(Dunning, 1993; Evert, 2008); minimum co-occurrence frequency %d."),
      colloc_settings$node, colloc_settings$f_node, colloc_settings$span_left, colloc_settings$span_right,
      colloc_settings$N, colloc_settings$min_freq))
  }
  if (length(themes)) {
    out <- c(out, sprintf(paste0(
      "Dictionary. A researcher-defined dictionary of %d categories (%s; version %s) was applied to every sentence ",
      "(dictionary-based content analysis; Krippendorff, 2004); frequencies are normalised per 10,000 words."),
      length(themes), paste(sprintf("%s: %d terms", names(themes), lengths(themes)), collapse = "; "),
      category_hash(themes)))
  }
  if (length(lexicon)) {
    out <- c(out, sprintf(paste0(
      "Modality. Modal verbs and semi-modals were counted in the semantic classes of Biber et al. (1999) (%s; lexicon version %s) ",
      "and normalised per 1,000 words; modality is read as a marker of commitment (Fairclough, 2003)."),
      paste(names(lexicon), collapse = ", "), category_hash(lexicon)))
  }
  if (!is.null(precision) && nrow(precision)) {
    out <- c(out, paste0(
      "Validation. For each category a random sample of matches was drawn (seed recorded) and coded as relevant or not; ",
      "precision is reported with Wilson 95% confidence intervals (Wilson, 1927): ",
      paste(sprintf("%s %.2f [%.2f, %.2f], n = %d", precision$category, precision$precision,
                    precision$ci95_lower, precision$ci95_upper, precision$coded), collapse = "; "), "."))
  }
  if (!is.null(agreement) && nrow(agreement)) {
    all <- agreement[agreement$list == "All", ]
    out <- c(out, sprintf(paste0(
      "Inter-coder reliability. A second coder independently coded %d of the sampled matches: %.1f%% agreement, ",
      "Cohen's kappa = %.3f (Cohen, 1960), Krippendorff's alpha (nominal) = %.3f (Krippendorff, 2004)."),
      all$units, all$percent_agreement, all$cohen_kappa, all$krippendorff_alpha))
  }
  out <- c(out, paste0("Software. POLICY4US ", APP_VERSION, " (R ", getRversion(), "; ", pkg_versions(), "), run on ",
                       format(Sys.Date(), "%d %B %Y"), ". Full session information is included in the replication package."))
  paste(out, collapse = "\n\n")
}

#' Write the full analysis workbook
write_analysis_xlsx <- function(path, sheets) {
  sheets <- sheets[!vapply(sheets, is.null, logical(1))]
  sheets <- lapply(sheets, function(df) {
    df <- as.data.frame(df)
    for (j in seq_along(df)) if (is.factor(df[[j]])) df[[j]] <- as.character(df[[j]])
    for (j in seq_along(df)) if (is.character(df[[j]])) df[[j]] <- substr(df[[j]], 1, 32000)
    df
  })
  names(sheets) <- substr(names(sheets), 1, 31)
  writexl::write_xlsx(sheets, path)
  invisible(path)
}

#' Replication package: cleaned texts, checksums, dictionary/lexicon, results,
#' methods note, references, session info and the project file, zipped.
write_replication_zip <- function(zipfile, docs, dict_text, lex_text, sheets, methods, project_args) {
  root <- file.path(tempfile("policy4us_rep_"), "POLICY4US_replication")
  dir.create(file.path(root, "cleaned_texts"), recursive = TRUE)
  for (i in seq_len(nrow(docs))) {
    writeLines(docs$text[i], file.path(root, "cleaned_texts", paste0(docs$doc_id[i], ".txt")), useBytes = TRUE)
  }
  utils::write.csv(data.frame(doc_id = docs$doc_id, label = docs$label, year = docs$year,
                              original_file = docs$file, sha256_original = docs$sha256,
                              sha256_cleaned_text = vapply(docs$text, function(t)
                                digest::digest(t, algo = "sha256", serialize = FALSE), ""),
                              stringsAsFactors = FALSE),
                   file.path(root, "checksums.csv"), row.names = FALSE)
  writeLines(dict_text, file.path(root, "dictionary.txt"))
  writeLines(lex_text, file.path(root, "modality_lexicon.txt"))
  write_analysis_xlsx(file.path(root, "results.xlsx"), sheets)
  writeLines(methods, file.path(root, "methods_note.txt"))
  writeLines(REFERENCES_TEXT, file.path(root, "references.txt"))
  writeLines(session_text(), file.path(root, "session_info.txt"))
  do.call(save_project, c(list(path = file.path(root, "project.rds")), project_args))
  writeLines(c(
    "POLICY4US replication package",
    paste("Created:", format(Sys.time(), "%Y-%m-%d %H:%M %Z"), "| POLICY4US", APP_VERSION),
    "",
    "cleaned_texts/       text exactly as analysed",
    "checksums.csv        SHA-256 of each original file and of each cleaned text",
    "dictionary.txt       researcher dictionary used (version id in methods_note.txt)",
    "modality_lexicon.txt modal classes used (Biber et al. 1999)",
    "results.xlsx         all result tables, incl. validation codes",
    "methods_note.txt     methods paragraph with citations",
    "references.txt       full references",
    "session_info.txt     R and package versions",
    "project.rds          open in POLICY4US (7 Export > Open project) to reproduce everything",
    "",
    "To verify inputs: compare the SHA-256 of your original files with checksums.csv",
    "(macOS Terminal: shasum -a 256 <file>)."
  ), file.path(root, "README.txt"))
  old <- setwd(dirname(root)); on.exit(setwd(old))
  files <- list.files("POLICY4US_replication", recursive = TRUE, full.names = TRUE)
  utils::zip(zipfile, files, flags = "-qr9X")
  invisible(zipfile)
}

#' Save / load a project (.rds)
save_project <- function(path, docs, dict_text, lex_text, validation) {
  saveRDS(list(app = "POLICY4US", version = APP_VERSION, saved = Sys.time(),
               docs = docs, dict_text = dict_text, lex_text = lex_text, validation = validation),
          path)
  invisible(path)
}

load_project <- function(path) {
  p <- tryCatch(readRDS(path), error = function(e) NULL)
  # Project files saved under earlier development names still open.
  if (!is.list(p) || !isTRUE(p$app %in% c("POLICY4US", "Policy4US", "PolicyLens"))) {
    stop("This is not a POLICY4US project file.", call. = FALSE)
  }
  need <- c("doc_id", "label", "year", "file", "text")
  if (!all(need %in% names(p$docs))) stop("Project file is missing document data.", call. = FALSE)
  parse_category_text(p$dict_text, allow_empty = TRUE)
  parse_category_text(p$lex_text)
  if (is.null(p$validation)) p$validation <- empty_validation()
  if (is.null(p$validation$dict_version)) p$validation$dict_version <- rep(NA_character_, nrow(p$validation))
  if (is.null(p$docs$sha256)) p$docs$sha256 <- NA_character_
  p
}
