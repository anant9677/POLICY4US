# fct_ingest.R ---------------------------------------------------------------
# Reading policy documents (PDF / DOCX / TXT / MD) into clean text.

SUPPORTED_EXT <- c("pdf", "docx", "txt", "md")

#' Read DOCX paragraphs and table cells in document order
read_docx_text <- function(path) {
  s <- officer::docx_summary(officer::read_docx(path))
  s <- s[!is.na(s$text) & nzchar(trimws(s$text)), , drop = FALSE]
  if (!nrow(s)) return("")
  # one paragraph per element; table cells become their own paragraphs
  paste(s$text, collapse = "\n\n")
}

#' Read one policy file.
#' @param path         path on disk (may be a temp upload path)
#' @param original_name original file name (used for extension, label, year)
#' @return list(text, n_pages, ext, warning)
read_policy_file <- function(path, original_name = basename(path)) {
  ext <- tolower(tools::file_ext(original_name))
  if (!ext %in% SUPPORTED_EXT) {
    stop(sprintf("Unsupported file type '.%s' - use PDF, DOCX, TXT or MD.", ext), call. = FALSE)
  }
  pages <- switch(ext,
    pdf  = tryCatch(pdftools::pdf_text(path), error = function(e) {
      msg <- conditionMessage(e)
      if (grepl("password|encrypt", msg, ignore.case = TRUE)) {
        stop("This PDF is password-protected. Remove the password (e.g. with Preview > Export, or your PDF reader's Remove Security option) and re-upload.", call. = FALSE)
      }
      stop(sprintf("Could not read this PDF (%s). It may be corrupted -- try re-exporting or re-saving it.", msg), call. = FALSE)
    }),
    docx = read_docx_text(path),
    txt  = ,
    md   = paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  )
  n_pages <- if (ext == "pdf") length(pages) else NA_integer_
  text <- clean_policy_text(pages)

  warn <- character(0)
  if (!nzchar(trimws(text))) {
    warn <- c(warn, "No text could be extracted.")
  } else if (ext == "pdf" && nchar(text) / max(n_pages, 1) < 200) {
    warn <- c(warn, "Very little text per page - this may be a scanned PDF that needs OCR.")
  }
  list(text = text, n_pages = n_pages, ext = ext, warning = paste(warn, collapse = " "))
}

#' Empty documents table (the app's central state)
empty_docs <- function() {
  data.frame(doc_id = character(0), label = character(0), year = integer(0),
             file = character(0), ext = character(0), n_pages = integer(0),
             n_chars = integer(0), warning = character(0), sha256 = character(0),
             text = character(0), stringsAsFactors = FALSE)
}

#' Read a set of files and append them to an existing docs table.
#' Returns list(docs = updated table, errors = named character vector)
add_documents <- function(docs, paths, names) {
  errors <- character(0)
  for (i in seq_along(paths)) {
    res <- tryCatch(read_policy_file(paths[i], names[i]),
                    error = function(e) e)
    if (inherits(res, "error")) {
      errors[names[i]] <- conditionMessage(res)
      next
    }
    label <- make_label(names[i])
    row <- data.frame(
      doc_id  = make_doc_id(label, docs$doc_id),
      label   = label,
      year    = guess_year(names[i], res$text),
      file    = names[i],
      ext     = res$ext,
      n_pages = as.integer(res$n_pages),
      n_chars = nchar(res$text),
      warning = res$warning,
      sha256  = file_sha256(paths[i]),
      text    = res$text,
      stringsAsFactors = FALSE
    )
    docs <- rbind(docs, row)
  }
  list(docs = docs, errors = errors)
}

#' Order documents chronologically (undated last) and add display labels
order_docs <- function(docs) {
  docs <- docs[order(is.na(docs$year), docs$year, docs$label), , drop = FALSE]
  docs$display <- make.unique(display_label(docs$label, docs$year), sep = " #")
  rownames(docs) <- NULL
  docs
}
