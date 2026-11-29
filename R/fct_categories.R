# fct_categories.R -------------------------------------------------------------
# Category lists (researcher's dictionary + modality lexicon) and the regex
# engine that turns them into matchers. One engine is used for every count in
# the app, so each number can be traced back to concrete sentences.
#
# Format (one category per line):
#   Category name: term, term*, multi word phrase, =CaseSensitive
#   * at the end/start = any word ending/beginning ; '#' starts a comment
#   a leading '=' makes that term case-sensitive (e.g. '=may' skips 'May 1992')

# The dictionary is the researcher's instrument: POLICY4US ships NO default
# categories (an unvalidated default would be an untested measurement claim).
DEFAULT_THEMES <- paste(
  "# Your dictionary - one category per line:   Category: term, term*, multi word phrase",
  "# * = any ending (sustainab* -> sustainable, sustainability). Derive terms from theory/literature,",
  "# refine with Keywords + Concordance, then FREEZE it and validate precision in the Validation tab.",
  "# Example (remove the leading # to use):",
  "# Example category: example term, exampl*",
  sep = "\n")

# Modal verb classes after Biber, Johansson, Leech, Conrad & Finegan (1999),
# Longman Grammar of Spoken and Written English: central modals + semi-modals
# grouped by meaning. '=may' is case-sensitive so the month 'May' is not counted.
BIBER_LEXICON <- paste(
  "# Modal classes: Biber et al. (1999) Longman Grammar of Spoken and Written English",
  "# '=may' is case-sensitive so the month 'May' is not counted",
  "Permission/possibility/ability: can, could, =may, might",
  "Obligation/necessity: must, should, had better, have to, has to, had to, have got to, has got to, got to, need to, needs to, needed to, ought to, is supposed to, are supposed to, was supposed to, were supposed to, be supposed to",
  "Volition/prediction: will, would, shall, is going to, are going to, am going to, was going to, were going to, be going to",
  sep = "\n")
DEFAULT_LEXICON <- BIBER_LEXICON

#' Parse category text into a named list of term vectors.
#' allow_empty = TRUE returns list() when only comments/blank lines are given.
parse_category_text <- function(txt, allow_empty = FALSE) {
  lines <- strsplit(paste(txt, collapse = "\n"), "\n", fixed = TRUE)[[1]]
  lines <- trimws(sub("#.*$", "", lines))
  lines <- lines[nzchar(lines)]
  if (!length(lines)) {
    if (allow_empty) return(list())
    stop("No categories defined.", call. = FALSE)
  }
  bad <- !grepl(":", lines, fixed = TRUE)
  if (any(bad)) {
    stop("Each line must look like 'Category: term1, term2*'. Problem line: '",
         lines[bad][1], "'", call. = FALSE)
  }
  nm   <- trimws(sub(":.*$", "", lines))
  vals <- sub("^[^:]*:", "", lines)
  if (any(!nzchar(nm))) stop("A category name is empty.", call. = FALSE)
  if (anyDuplicated(nm)) stop("Duplicate category: '", nm[duplicated(nm)][1], "'", call. = FALSE)
  terms <- lapply(strsplit(vals, ",", fixed = TRUE), function(v) {
    v <- trimws(v)
    v <- v[nzchar(v)]
    # lower-case everything except case-sensitive '=' terms
    v <- ifelse(startsWith(v, "="), v, tolower(v))
    unique(v)
  })
  empty <- lengths(terms) == 0
  if (any(empty)) stop("Category '", nm[empty][1], "' has no terms.", call. = FALSE)
  if (any(vapply(terms, function(t) any(t %in% c("*", "=")), logical(1)))) {
    stop("A term cannot be only '*' or '='.", call. = FALSE)
  }
  stats::setNames(terms, nm)
}

#' Short fingerprint of a parsed category list (dictionary version id).
#' Comments/whitespace do not change it; any term change does.
category_hash <- function(cats) {
  if (!length(cats)) return("none")
  canon <- paste(sprintf("%s: %s", names(cats), vapply(cats, paste, "", collapse = ", ")),
                 collapse = "\n")
  substr(digest::digest(canon, algo = "sha256", serialize = FALSE), 1, 12)
}

#' Convert one user term into an ICU regular expression
term_to_regex <- function(term) {
  case_sensitive <- startsWith(term, "=")
  t <- if (case_sensitive) substring(term, 2) else term
  t <- trimws(t)
  lead_star  <- startsWith(t, "*")
  trail_star <- endsWith(t, "*")
  core <- gsub("^\\*|\\*$", "", t)
  # escape regex metacharacters, then translate inner '*' and whitespace
  core <- gsub("([.\\\\^$|?+()\\[\\]{}])", "\\\\\\1", core, perl = TRUE)
  core <- gsub("*", "[\\w-]*", core, fixed = TRUE)
  core <- gsub("\\s+", "\\\\s+", core, perl = TRUE)
  # word boundaries only next to word characters (so 'c++' or '(ppp)' still match)
  plain <- gsub("^\\*|\\*$", "", t)
  b_start <- if (grepl("^\\w", plain, perl = TRUE)) "\\b" else ""
  b_end   <- if (grepl("\\w$", plain, perl = TRUE)) "\\b" else ""
  rx <- paste0(if (lead_star) "[\\w-]*" else b_start,
               core,
               if (trail_star) "[\\w-]*" else b_end)
  paste0(if (case_sensitive) "(?-i:" else "(?i:", rx, ")")
}

#' One alternation regex per category (longest terms first so that
#' 'shall not' wins over 'shall' inside the same category)
compile_categories <- function(cats) {
  vapply(cats, function(terms) {
    terms <- terms[order(-nchar(terms))]
    paste0("(?:", paste(vapply(terms, term_to_regex, character(1)), collapse = "|"), ")")
  }, character(1))
}

#' Count category matches in each element of x.
#' mask = TRUE: categories are applied in order and matched text is blanked
#' out, so a phrase is only counted once (used for modality priority).
count_categories <- function(x, cats, mask = FALSE) {
  rx <- compile_categories(cats)
  out <- matrix(0L, nrow = length(x), ncol = length(rx),
                dimnames = list(NULL, names(rx)))
  s <- x
  for (j in seq_along(rx)) {
    out[, j] <- stringi::stri_count_regex(s, rx[[j]])
    if (mask) s <- stringi::stri_replace_all_regex(s, rx[[j]], " ")
  }
  out[is.na(out)] <- 0L
  out
}

#' Count each individual term (for "which words drive a category" tables)
count_terms <- function(x, cats) {
  rows <- lapply(names(cats), function(cat) {
    terms <- cats[[cat]]
    data.frame(category = cat, term = terms,
               count = vapply(terms, function(t)
                 sum(stringi::stri_count_regex(x, term_to_regex(t)), na.rm = TRUE), numeric(1)),
               stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

#' Every individual match ("hit") of one category, with its sentence.
#' Used for validation sampling: each hit can be judged relevant or not.
extract_hits <- function(sent, cats, category) {
  rx <- compile_categories(cats[category])[[1]]
  loc <- stringi::stri_locate_all_regex(sent$sentence, rx, omit_no_match = TRUE)
  n <- vapply(loc, nrow, integer(1))
  if (!sum(n)) {
    return(data.frame(hit_id = character(0), category = character(0), doc_id = character(0),
                      display = character(0), sent_key = character(0), sentence = character(0),
                      match = character(0), start = integer(0), stringsAsFactors = FALSE))
  }
  idx <- rep(seq_along(loc), n)
  st  <- unlist(lapply(loc, function(m) m[, 1]))
  en  <- unlist(lapply(loc, function(m) m[, 2]))
  data.frame(
    hit_id   = paste0(sent$sent_key[idx], "@", st),
    category = category,
    doc_id   = sent$doc_id[idx],
    display  = sent$display[idx],
    sent_key = sent$sent_key[idx],
    sentence = sent$sentence[idx],
    match    = stringi::stri_sub(sent$sentence[idx], st, en),
    start    = as.integer(st),
    stringsAsFactors = FALSE
  )
}
