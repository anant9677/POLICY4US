# mod_documents.R -- upload policies, edit label/year, remove, preview text

mod_documents_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    bslib::layout_columns(
      col_widths = c(4, 8),
      bslib::card(
        bslib::card_header("Add policy documents"),
        shiny::fileInput(ns("files"), NULL, multiple = TRUE,
                         accept = c(".pdf", ".docx", ".pptx", ".odt", ".rtf", ".html", ".htm", ".txt", ".md"),
                         buttonLabel = "Choose files",
                         placeholder = "PDF, DOCX, PPTX, ODT, RTF, HTML, TXT or MD"),
        dir_file_input(ns("folder"), NULL,
                       accept = c(".pdf", ".docx", ".pptx", ".odt", ".rtf", ".html", ".htm", ".txt", ".md"),
                       buttonLabel = "Choose folder"),
        shiny::p(class = "text-muted small",
                 "Text is extracted on your Mac - nothing is uploaded anywhere. ",
                 "\"Choose folder\" reads every supported file inside it (and its subfolders). ",
                 "Check each policy's label and year: the year sets the order on every chart."),
        shiny::actionButton(ns("remove"), "Remove selected", class = "btn-outline-danger btn-sm")
      ),
      bslib::card(
        bslib::card_header("Corpus  (double-click Label or Year, type, then click outside to save)"),
        DT::DTOutput(ns("table"), fill = FALSE)
      )
    ),
    bslib::card(
      bslib::card_header(shiny::div(class = "d-flex justify-content-between align-items-center",
        "Cleaned text preview",
        shiny::div(style = "width: 320px; margin-bottom: -1rem;",
                   shiny::selectInput(ns("preview_doc"), NULL, choices = NULL)))),
      shiny::div(class = "preview-box", shiny::textOutput(ns("preview"))),
      shiny::div(class = "small text-muted mt-2", shiny::textOutput(ns("checksum"))),
      dl_button(ns("dl_text"), "Download cleaned text (.txt)")
    )
  )
}

mod_documents_server <- function(id, r) {
  shiny::moduleServer(id, function(input, output, session) {

    # Shared by both the "Choose files" and "Choose folder" inputs -- a
    # Shiny fileInput's $datapath/$name/$size data.frame looks identical
    # either way (the folder picker just hands shiny many files at once,
    # each losing its subfolder path, which is fine: dedup is by SHA-256).
    ingest_files <- function(f) {
      if (is.null(f) || !nrow(f)) return()
      # Silently drop anything the folder picker swept up that isn't a
      # policy file at all (e.g. .DS_Store, other junk inside the folder) --
      # these aren't "errors", the user didn't choose them individually.
      ext <- tolower(tools::file_ext(f$name))
      unsupported <- !ext %in% SUPPORTED_EXT
      if (any(unsupported) && any(!unsupported)) {
        f <- f[!unsupported, , drop = FALSE]
      } else if (all(unsupported)) {
        shiny::showNotification("No supported files found there (PDF, DOCX, PPTX, ODT, RTF, HTML, TXT or MD).",
                                type = "warning", duration = 8)
        return()
      }
      # Duplicate check is by CONTENT (SHA-256), not just file name: the same
      # policy re-uploaded under a different file name (a renamed copy, a
      # re-export) would otherwise be silently double-counted, skewing every
      # normalised frequency/keyness/modality number. Checked against both
      # documents already in the corpus and against earlier files in this
      # same upload batch (two identical files chosen together).
      sha <- vapply(f$datapath, file_sha256, character(1), USE.NAMES = FALSE)
      dup <- f$name %in% r$docs$file | sha %in% r$docs$sha256 | duplicated(sha)
      if (any(dup)) {
        shiny::showNotification(paste("Already in corpus, skipped:", paste(f$name[dup], collapse = ", ")),
                                type = "warning", duration = 6)
      }
      f <- f[!dup, , drop = FALSE]
      if (!nrow(f)) return()
      docs <- r$docs
      errors <- character(0)
      shiny::withProgress(message = "Reading documents", value = 0, {
        for (i in seq_len(nrow(f))) {
          shiny::incProgress(1 / nrow(f), detail = f$name[i])
          step <- add_documents(docs, f$datapath[i], f$name[i])
          docs <- step$docs
          errors <- c(errors, step$errors)
        }
      })
      for (nm in names(errors)) {
        shiny::showNotification(paste0(nm, ": ", errors[[nm]]), type = "error", duration = 10)
      }
      new <- docs[docs$file %in% f$name & nzchar(docs$warning), , drop = FALSE]
      for (i in seq_len(nrow(new))) {
        shiny::showNotification(paste0(new$file[i], ": ", new$warning[i]), type = "warning", duration = 10)
      }
      r$docs <- docs
      r$keyness <- NULL
      r$collocates <- NULL
      r$kwic <- NULL
    }

    shiny::observeEvent(input$files, ingest_files(input$files))
    shiny::observeEvent(input$folder, ingest_files(input$folder))

    table_data <- shiny::reactive({
      d <- r$docs
      data.frame(Label = d$label, Year = d$year, File = d$file, Pages = d$n_pages,
                 Characters = d$n_chars, `SHA-256` = substr(d$sha256, 1, 12), Note = d$warning,
                 check.names = FALSE, stringsAsFactors = FALSE)
    })

    output$table <- DT::renderDT({
      DT::datatable(table_data(), rownames = FALSE, selection = "multiple",
                    editable = list(target = "cell", disable = list(columns = 2:6)),
                    options = list(dom = "t", pageLength = 500, ordering = FALSE,
                                   language = list(emptyTable = "No documents yet - choose files on the left.")))
    })

    shiny::observeEvent(input$table_cell_edit, {
      info <- input$table_cell_edit
      d <- r$docs
      i <- info$row
      if (i < 1 || i > nrow(d)) return()
      if (info$col == 0) {
        v <- trimws(as.character(info$value))
        if (nzchar(v)) d$label[i] <- v
      } else if (info$col == 1) {
        v <- trimws(as.character(info$value))
        y <- suppressWarnings(as.integer(v))
        if (nzchar(v) && (is.na(y) || y < 1800 || y > 2100)) {
          shiny::showNotification("Year must be a number such as 2022.", type = "warning")
          return()
        } else {
          d$year[i] <- y
        }
      }
      r$docs <- d
    })

    shiny::observeEvent(input$remove, {
      sel <- input$table_rows_selected
      if (!length(sel)) {
        shiny::showNotification("Select one or more rows first.", type = "message")
        return()
      }
      gone <- r$docs$doc_id[sel]
      r$docs <- r$docs[-sel, , drop = FALSE]
      r$validation <- r$validation[!r$validation$doc_id %in% gone, , drop = FALSE]
      r$keyness <- NULL
      r$collocates <- NULL
      r$kwic <- NULL
    })

    shiny::observe({
      d <- r$docs
      cur <- shiny::isolate(input$preview_doc)
      sel <- if (!is.null(cur) && cur %in% d$doc_id) cur else if (nrow(d)) d$doc_id[nrow(d)] else character(0)
      shiny::updateSelectInput(session, "preview_doc",
                               choices = stats::setNames(d$doc_id, d$label), selected = sel)
    })

    output$preview <- shiny::renderText({
      shiny::req(input$preview_doc)
      d <- r$docs[r$docs$doc_id == input$preview_doc, , drop = FALSE]
      shiny::req(nrow(d) == 1)
      txt <- d$text
      if (nchar(txt) > 25000) {
        txt <- paste0(substr(txt, 1, 25000), "\n\n[... preview truncated - the full text is analysed ...]")
      }
      txt
    })

    output$checksum <- shiny::renderText({
      shiny::req(input$preview_doc)
      d <- r$docs[r$docs$doc_id == input$preview_doc, , drop = FALSE]
      shiny::req(nrow(d) == 1)
      paste0("Original file SHA-256: ", d$sha256)
    })

    output$dl_text <- shiny::downloadHandler(
      filename = function() paste0(input$preview_doc %||% "document", "_cleaned.txt"),
      content = function(file) {
        d <- r$docs[r$docs$doc_id == input$preview_doc, , drop = FALSE]
        writeLines(if (nrow(d)) d$text else "", file, useBytes = TRUE)
      }
    )
  })
}
