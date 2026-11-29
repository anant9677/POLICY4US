# utils_text.R ---------------------------------------------------------------
# Low-level text helpers: character normalisation, running header/footer
# removal, line re-flowing, labels and year guessing.

PAGE_NUM_RE <- "^(page\\s*)?[- ]*\\d{1,4}[- ]*(\\s*(of|/)\\s*\\d{1,4})?$|^[ivx]{1,5}$"
BULLET_RE   <- "^([-*]\\s|\\(?[0-9]{1,3}[.)]\\s|\\(?[a-zA-Z][.)]\\s|\\(?[ivxIVX]{1,5}[.)]\\s)"

#' Normalise typographic characters that break matching
normalise_chars <- function(x) {
  # parallel vectors (not names) so UTF-8 survives non-UTF-8 locales
  # zero-width / soft-hyphen / BOM: ICU treats them as ignorable, so use regex
  x <- stringi::stri_replace_all_regex(x, "[\\x{00AD}\\x{200B}\\x{FEFF}]", "")
  from <- intToUtf8(c(0xFB01, 0xFB02, 0xFB00, 0xFB03, 0xFB04,
                      0x2018, 0x2019, 0x201C, 0x201D, 0x2013, 0x2014, 0x2212,
                      0x2022, 0x25AA, 0x25CF, 0x25E6, 0x2023, 0xF0B7, 0x00A0), multiple = TRUE)
  bul  <- "- "   # all bullet glyphs become an ASCII "- " bullet
  to   <- c("fi", "fl", "ff", "ffi", "ffl",
            "'", "'", "\"", "\"", "-", "-", "-",
            bul, bul, bul, bul, bul, bul, " ")
  stringi::stri_replace_all_fixed(x, from, to, vectorize_all = FALSE)
}

#' Remove lines that repeat on many pages (running headers / footers).
#' Digits are masked so "2 of 6" and "3 of 6" count as the same line.
remove_running_lines <- function(pages, min_share = 0.5) {
  n <- length(pages)
  if (n < 3) return(pages)
  split_lines <- strsplit(pages, "\n", fixed = TRUE)
  norm <- function(l) gsub("\\d+", "#", trimws(gsub("\\s+", " ", l)))
  keys <- lapply(split_lines, function(l) {
    t <- trimws(l)
    unique(norm(l[nzchar(t) & nchar(t) <= 160]))
  })
  freq <- table(unlist(keys))
  running <- names(freq)[freq >= max(3, ceiling(min_share * n))]
  if (!length(running)) return(pages)
  vapply(split_lines, function(l) paste(l[!(norm(l) %in% running)], collapse = "\n"),
         character(1))
}

#' Re-flow hard-wrapped lines into paragraphs.
#' A line break is kept when the previous line ends a sentence, the next line
#' starts a bullet/number, or the previous line looks like a heading.
reflow_lines <- function(lines) {
  out <- vector("list", length(lines))
  k <- 0L
  buf <- ""
  flush <- function() {
    if (nzchar(buf)) { k <<- k + 1L; out[[k]] <<- buf }
    buf <<- ""
  }
  for (ln in lines) {
    if (!nzchar(ln)) { flush(); next }
    if (!nzchar(buf)) { buf <- ln; next }
    if (grepl("[A-Za-z]-$", buf) && grepl("^[a-z]", ln)) {        # hyphenated wrap
      buf <- paste0(sub("-$", "", buf), ln); next
    }
    ends_sentence <- grepl("[.:;!?]([\"')\\]]*)$", buf)
    is_bullet     <- grepl(BULLET_RE, ln, perl = TRUE)
    is_heading    <- nchar(buf) <= 80 && grepl("^[A-Z0-9]", ln) &&
                     !grepl("[,(&-]$", buf) &&
                     !grepl("\\b(of|the|and|to|in|for|a|an|on|with|by|or|at|from|as|its|their)$",
                            buf, ignore.case = TRUE)
    if (ends_sentence || is_bullet || is_heading) { flush(); buf <- ln; next }
    buf <- paste(buf, ln)
  }
  flush()
  paste(unlist(out[seq_len(k)]), collapse = "\n\n")
}

#' Full cleaning pipeline: pages (character vector) -> one clean string
#' with paragraphs separated by blank lines.
clean_policy_text <- function(pages) {
  pages <- enc2utf8(as.character(pages))
  pages[is.na(pages)] <- ""
  pages <- gsub("\r\n?", "\n", pages)
  pages <- normalise_chars(pages)
  pages <- remove_running_lines(pages)
  txt   <- paste(pages, collapse = "\n\n")
  lines <- strsplit(txt, "\n", fixed = TRUE)[[1]]
  lines <- trimws(gsub("[ \t\f\v]+", " ", lines))
  lines <- lines[!(nzchar(lines) & grepl(PAGE_NUM_RE, lines, perl = TRUE, ignore.case = TRUE))]
  reflow_lines(lines)
}

#' Human-readable label from a file name
make_label <- function(file_name) {
  x <- tools::file_path_sans_ext(basename(file_name))
  x <- trimws(gsub("[_]+|\\s+", " ", x))
  if (nchar(x) > 45) x <- paste0(substr(x, 1, 44), "...")
  x
}

#' Guess a policy year from file name, else from the opening text
guess_year <- function(file_name, text = "") {
  rx <- "(19[5-9][0-9]|20[0-4][0-9])"
  y <- regmatches(file_name, gregexpr(rx, file_name))[[1]]
  if (length(y)) return(as.integer(y[1]))
  head_txt <- substr(text, 1, 3000)
  y <- regmatches(head_txt, gregexpr(paste0("\\b", rx, "\\b"), head_txt, perl = TRUE))[[1]]
  if (length(y)) return(as.integer(names(sort(table(y), decreasing = TRUE))[1]))
  NA_integer_
}

#' Unique, syntactic document id
make_doc_id <- function(label, existing = character(0)) {
  base <- tolower(gsub("[^A-Za-z0-9]+", "_", label))
  base <- gsub("^_+|_+$", "", base)
  if (!nzchar(base)) base <- "doc"
  id <- base
  i <- 1L
  while (id %in% existing) { i <- i + 1L; id <- paste0(base, "_", i) }
  id
}

#' Display label "Label (Year)"
display_label <- function(label, year) {
  # Do not repeat the year when the label already contains it (e.g. "Tourism Policy 1982").
  has_year <- !is.na(year) & vapply(seq_along(label), function(i)
    grepl(paste0("\\b", year[i], "\\b"), label[i]), logical(1))
  ifelse(is.na(year) | has_year, label, paste0(label, " (", year, ")"))
}
