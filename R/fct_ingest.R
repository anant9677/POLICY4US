# fct_ingest.R ---------------------------------------------------------------
# Reading policy documents (PDF / DOCX / PPTX / ODT / RTF / HTML / TXT / MD)
# into clean text.
#
# Not supported: legacy binary .doc (Word 97-2003) and .wpd (WordPerfect).
# Both are proprietary binary formats with no reliable pure-R reader -- every
# option needs an external system tool (antiword, catdoc, LibreOffice/soffice
# headless) that is not guaranteed to exist on a user's machine, unlike every
# format below, which is parsed entirely by R packages the app already
# bundles. Convert a .doc to .docx or .pdf first (e.g. Word's own "Save As",
# or LibreOffice) and re-upload.

SUPPORTED_EXT <- c("pdf", "docx", "pptx", "odt", "rtf", "html", "htm", "txt", "md")

#' Read DOCX paragraphs and table cells in document order
read_docx_text <- function(path) {
  s <- officer::docx_summary(officer::read_docx(path))
  s <- s[!is.na(s$text) & nzchar(trimws(s$text)), , drop = FALSE]
  if (!nrow(s)) return("")
  # one paragraph per element; table cells become their own paragraphs
  paste(s$text, collapse = "\n\n")
}

#' Read PPTX slide text, one string per slide -- so header/footer cleanup
#' (remove_running_lines) and n_pages both treat slides the way PDF pages
#' are treated (a repeated "Confidential - Slide N" footer is exactly the
#' kind of thing that function is for).
read_pptx_text <- function(path) {
  s <- officer::pptx_summary(officer::read_pptx(path))
  s <- s[!is.na(s$text) & nzchar(trimws(s$text)), , drop = FALSE]
  if (!nrow(s)) return("")
  ids <- unique(s$slide_id)
  ids <- ids[order(suppressWarnings(as.numeric(ids)))]
  vapply(ids, function(i) paste(s$text[s$slide_id == i], collapse = "\n"), character(1))
}

#' Read ODT (OpenDocument Text) body paragraphs/headings. ODT is a zip of
#' XML, same shape as DOCX, so this mirrors read_docx_text() but walks
#' content.xml directly -- officer only reads Microsoft formats, not ODF.
#' Returns ONE string (like DOCX): an ODT has no reliable page concept, so
#' it should not be split into pseudo-"pages" for remove_running_lines().
read_odt_text <- function(path) {
  tmp <- tempfile()
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  utils::unzip(path, files = "content.xml", exdir = tmp)
  content <- file.path(tmp, "content.xml")
  if (!file.exists(content)) {
    stop("This .odt file has no content.xml - it may not be a valid OpenDocument file.", call. = FALSE)
  }
  doc <- xml2::read_xml(content)
  ps <- xml2::xml_find_all(doc, ".//*[local-name()='p' or local-name()='h']")
  txt <- trimws(xml2::xml_text(ps))
  paste(txt[nzchar(txt)], collapse = "\n\n")
}

#' Read RTF text. striprtf::read_rtf() returns one element per paragraph;
#' collapsed into ONE string (like DOCX/ODT above) rather than passed through
#' as separate "pages" -- RTF paragraphs are not pages, and feeding many of
#' them to remove_running_lines() risks wrongly stripping any short phrase
#' that happens to repeat verbatim across several paragraphs.
read_rtf_text <- function(path) {
  txt <- striprtf::read_rtf(path)
  paste(txt[!is.na(txt)], collapse = "\n\n")
}

#' Read HTML/HTM visible body text (script/style content stripped out first
#' so neither pollutes the extracted text).
read_html_text <- function(path) {
  doc <- xml2::read_html(path, encoding = "UTF-8")
  bad <- xml2::xml_find_all(doc, "//script|//style")
  if (length(bad)) xml2::xml_remove(bad)
  body <- xml2::xml_find_first(doc, "//body")
  if (inherits(body, "xml_missing")) xml2::xml_text(doc) else xml2::xml_text(body)
}

#' Read one policy file.
#' @param path         path on disk (may be a temp upload path)
#' @param original_name original file name (used for extension, label, year)
#' @return list(text, n_pages, ext, warning)
read_policy_file <- function(path, original_name = basename(path)) {
  ext <- tolower(tools::file_ext(original_name))
  if (!ext %in% SUPPORTED_EXT) {
    stop(sprintf("Unsupported file type '.%s' - use PDF, DOCX, PPTX, ODT, RTF, HTML, TXT or MD.", ext), call. = FALSE)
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
    pptx = tryCatch(read_pptx_text(path), error = function(e)
      stop(sprintf("Could not read this PPTX file (%s).", conditionMessage(e)), call. = FALSE)),
    odt  = tryCatch(read_odt_text(path), error = function(e)
      stop(sprintf("Could not read this ODT file (%s).", conditionMessage(e)), call. = FALSE)),
    rtf  = tryCatch(read_rtf_text(path), error = function(e)
      stop(sprintf("Could not read this RTF file (%s).", conditionMessage(e)), call. = FALSE)),
    html = ,
    htm  = tryCatch(read_html_text(path), error = function(e)
      stop(sprintf("Could not read this HTML file (%s).", conditionMessage(e)), call. = FALSE)),
    txt  = ,
    md   = paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  )
  n_pages <- if (ext %in% c("pdf", "pptx")) length(pages) else NA_integer_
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
