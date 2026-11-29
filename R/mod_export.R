# mod_export.R -- Excel workbook, replication package, methods note, project save/load

mod_export_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_columns(
    col_widths = c(7, 5),
    bslib::card(
      bslib::card_header("Export results"),
      shiny::p("Excel workbook with every table: documents (with SHA-256), overview, frequency list, keywords, collocates, ",
               "concordance, dictionary and modal frequencies, validation codes, precision and agreement, the lists used, ",
               "the methods note and references."),
      shiny::div(shiny::downloadButton(ns("xlsx"), "Download Excel workbook", class = "btn-primary")),
      shiny::p(class = "mt-3", "Replication package (.zip): cleaned texts, checksums, dictionary and lexicon files, results, ",
               "methods note, references, R session info and the project file - everything a reviewer needs to reproduce the analysis."),
      shiny::div(shiny::downloadButton(ns("rep"), "Download replication package (.zip)", class = "btn-outline-primary")),
      shiny::hr(),
      bslib::card_title("Methods note"),
      shiny::p(class = "text-muted small", "Written from the exact settings you ran, with citations. Adapt it for your methodology section."),
      shiny::verbatimTextOutput(ns("methods"))
    ),
    bslib::card(
      bslib::card_header("Project"),
      shiny::p("Save the whole session (documents, dictionary, modal classes, validation codes) and reopen it later."),
      shiny::div(shiny::downloadButton(ns("save"), "Save project (.rds)", class = "btn-outline-primary")),
      shiny::hr(),
      shiny::fileInput(ns("load"), "Open a saved project", accept = ".rds",
                       buttonLabel = "Choose project", placeholder = "POLICY4US .rds file"),
      shiny::p(class = "text-muted small", "Opening a project replaces the documents currently loaded."),
      shiny::hr(),
      bslib::card_title("References"),
      shiny::p(class = "small text-muted",
               "Every statistic POLICY4US reports traces to one of these. Full details, with DOI/ISBN links and the ",
               "underlying formulas, are in the ", shiny::strong("Methods & References"), " tab."),
      shiny::tags$ul(class = "small", lapply(REFERENCES, function(ref)
        shiny::tags$li(ref$citation, " ", reference_link(ref))))
    )
  )
}

mod_export_server <- function(id, r, a, validation) {
  shiny::moduleServer(id, function(input, output, session) {

    agreement <- shiny::reactive(agreement_table(r$validation))

    methods_txt <- shiny::reactive({
      methods_note(a$docs(), a$themes(), a$lexicon(), r$keyness_settings,
                   if (!is.null(r$collocates)) attr(r$collocates, "settings") else NULL,
                   validation$precision(), agreement())
    })
    output$methods <- shiny::renderText(methods_txt())

    sheets <- function() {
      docs <- a$docs(); s <- a$sentences(); toks <- a$toks()
      th <- a$themes(); lx <- a$lexicon()
      cats_df <- function(cats) if (length(cats)) data.frame(category = names(cats),
                                                             terms = vapply(cats, paste, "", collapse = ", ")) else NULL
      list(
        Documents        = docs[, c("display", "label", "year", "file", "ext", "n_pages", "n_chars", "sha256", "warning")],
        Overview         = corpus_overview(docs, toks, s),
        Frequency        = frequency_list(toks, docs, n = 500),
        Keywords         = r$keyness,
        Collocates       = r$collocates,
        Concordance      = r$kwic,
        Dictionary_freq  = theme_trends(s, docs, toks),
        Dictionary_terms = term_table(s, docs, th),
        Modal_freq       = modality_profile(s, docs, toks),
        Modal_terms      = term_table(s, docs, lx),
        Validation_hits  = if (nrow(r$validation)) r$validation else NULL,
        Precision        = validation$precision(),
        Agreement        = agreement(),
        Dictionary       = cats_df(th),
        Modal_classes    = cats_df(lx),
        Methods_note     = data.frame(methods_note = methods_txt()),
        References       = data.frame(reference = REFERENCES_TEXT)
      )
    }

    output$xlsx <- shiny::downloadHandler(
      filename = function() paste0("POLICY4US_analysis_", format(Sys.Date()), ".xlsx"),
      content = function(file) write_analysis_xlsx(file, sheets())
    )

    output$rep <- shiny::downloadHandler(
      filename = function() paste0("POLICY4US_replication_", format(Sys.Date()), ".zip"),
      content = function(file) {
        shiny::withProgress(message = "Building replication package", value = 0.5, {
          write_replication_zip(file, a$docs(), r$dict_text, r$lex_text, sheets(), methods_txt(),
                                list(docs = r$docs, dict_text = r$dict_text, lex_text = r$lex_text,
                                     validation = r$validation))
        })
      }
    )

    output$save <- shiny::downloadHandler(
      filename = function() paste0("POLICY4US_project_", format(Sys.Date()), ".rds"),
      content = function(file) save_project(file, r$docs, r$dict_text, r$lex_text, r$validation)
    )

    shiny::observeEvent(input$load, {
      p <- tryCatch(load_project(input$load$datapath), error = function(e) {
        shiny::showNotification(conditionMessage(e), type = "error", duration = 8)
        NULL
      })
      if (is.null(p)) return()
      docs <- p$docs
      for (col in setdiff(names(empty_docs()), names(docs))) docs[[col]] <- NA
      r$docs <- docs[, names(empty_docs())]
      r$dict_text <- p$dict_text
      r$lex_text  <- p$lex_text
      r$validation <- p$validation
      r$keyness <- NULL; r$keyness_settings <- NULL; r$collocates <- NULL; r$kwic <- NULL
      shiny::showNotification(sprintf("Project loaded: %d documents, %d validation hits.",
                                      nrow(docs), nrow(p$validation)), type = "message")
    })

    list(methods = methods_txt)
  })
}
