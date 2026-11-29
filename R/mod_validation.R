# mod_validation.R -- precision sampling, coding, inter-coder reliability

mod_validation_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_sidebar(
    sidebar = bslib::sidebar(
      width = 340, title = "Draw a validation sample",
      shiny::radioButtons(ns("list"), "List", c("Dictionary", "Modality"), inline = TRUE),
      shiny::selectInput(ns("category"), "Category", choices = NULL),
      shiny::numericInput(ns("n"), "Sample size", 50, min = 5, max = 1000),
      shiny::numericInput(ns("seed"), "Random seed (recorded)", 2026, min = 1, max = 1e8),
      shiny::actionButton(ns("draw"), "Draw sample", class = "btn-primary"),
      shiny::actionButton(ns("clear"), "Delete this category's sample", class = "btn-outline-danger btn-sm mt-2"),
      shiny::helpText("Code each sampled match: does the matched word really express this category here? ",
                      "Precision = relevant / coded, with a Wilson 95% CI. Freeze your dictionary before validating - ",
                      "changing it afterwards invalidates the sample.")
    ),
    bslib::navset_card_tab(
      bslib::nav_panel("Code (coder 1)",
        shiny::uiOutput(ns("staleness")),
        shiny::uiOutput(ns("progress")),
        shiny::uiOutput(ns("current")),
        shiny::div(class = "d-flex gap-2 mt-3",
          shiny::actionButton(ns("prev"), "Previous", class = "btn-outline-secondary"),
          shiny::actionButton(ns("rel"), "Relevant", class = "btn-success"),
          shiny::actionButton(ns("notrel"), "Not relevant", class = "btn-danger"),
          shiny::actionButton(ns("next_btn"), "Skip", class = "btn-outline-secondary")),
        shiny::textInput(ns("note"), "Note (optional, saved with the current hit)", width = "100%")),
      bslib::nav_panel("Precision",
        DT::DTOutput(ns("prec"), fill = FALSE)),
      bslib::nav_panel("Second coder",
        shiny::p("1. Download the blind sheet (coder-1 codes are not included) and give it to a second coder. ",
                 "2. They fill the 'code' column with Relevant / Not relevant (or R / N) and save as CSV. ",
                 "3. Import it here to compute agreement."),
        shiny::div(class = "d-flex gap-3 align-items-start",
          dl_button(ns("dl_blind"), "Download blind sheet (.csv)"),
          shiny::fileInput(ns("coder2"), NULL, accept = ".csv", buttonLabel = "Import coder-2 CSV")),
        DT::DTOutput(ns("agree"), fill = FALSE),
        shiny::helpText("Cohen's kappa (Cohen 1960) and Krippendorff's alpha, nominal (Krippendorff 2004). ",
                        "A common benchmark is alpha >= 0.80 for firm conclusions and >= 0.667 for tentative ones (Krippendorff 2004).")),
      bslib::nav_panel("All coded hits", DT::DTOutput(ns("all"), fill = FALSE))
    )
  )
}

mod_validation_server <- function(id, r, a) {
  shiny::moduleServer(id, function(input, output, session) {
    cats_for <- function(list) if (identical(list, "Dictionary")) a$themes() else a$lexicon()
    current_hash_for <- function(list) category_hash(cats_for(list))
    current_hashes <- shiny::reactive(list(Dictionary = category_hash(a$themes()),
                                           Modality = category_hash(a$lexicon())))

    shiny::observe({
      cats <- names(cats_for(input$list))
      shiny::updateSelectInput(session, "category", choices = cats,
                               selected = if (shiny::isolate(input$category) %in% cats) shiny::isolate(input$category) else cats[1])
    })

    totals <- shiny::reactive({
      out <- list()
      for (lt in c("Dictionary", "Modality")) {
        cats <- cats_for(lt)
        if (!length(cats)) next
        m <- count_categories(a$sentences()$sentence, cats)
        for (cn in names(cats)) out[[paste(lt, cn, sep = "::")]] <- sum(m[, cn])
      }
      out
    })

    shiny::observeEvent(input$draw, {
      shiny::req(input$category)
      v <- r$validation
      if (any(v$list_type == input$list & v$category == input$category)) {
        shiny::showNotification("This category already has a sample. Delete it first to draw a new one.",
                                type = "warning", duration = 6)
        return()
      }
      res <- tryCatch({
        hits <- extract_hits(a$sentences(), cats_for(input$list), input$category)
        sample_hits(hits, input$n %||% 50, input$seed %||% 2026, input$list,
                   dict_version = current_hash_for(input$list))
      }, error = function(e) {
        shiny::showNotification(conditionMessage(e), type = "error", duration = 6)
        NULL
      })
      if (is.null(res)) return()
      r$validation <- rbind(v, res)
      pos(1L)
      shiny::showNotification(sprintf("Sampled %d hits (seed %d).", nrow(res), as.integer(input$seed)), type = "message")
    })

    shiny::observeEvent(input$clear, {
      v <- r$validation
      r$validation <- v[!(v$list_type == input$list & v$category == input$category), , drop = FALSE]
      pos(1L)
    })

    # ---- coding queue for the selected category ---------------------------
    queue <- shiny::reactive({
      v <- r$validation
      which(v$list_type == input$list & v$category == (input$category %||% ""))
    })
    pos <- shiny::reactiveVal(1L)
    shiny::observeEvent(list(input$list, input$category), pos(1L), ignoreInit = TRUE)

    current_row <- shiny::reactive({
      q <- queue()
      if (!length(q)) return(NULL)
      q[min(max(1L, pos()), length(q))]
    })

    output$progress <- shiny::renderUI({
      q <- queue()
      if (!length(q)) return(shiny::div(class = "empty-hint", "No sample for this category yet - draw one in the sidebar."))
      v <- r$validation[q, ]
      shiny::p(class = "text-muted",
               sprintf("Hit %d of %d  |  coded %d  |  relevant %d", min(pos(), length(q)), length(q),
                       sum(v$coder1 %in% CODES), sum(v$coder1 == "Relevant")))
    })

    # Has the dictionary/lexicon changed since this category's sample was
    # drawn? (the UI tells the user to "freeze" it first, but nothing used
    # to enforce or even detect a later edit - see dict_version on each row.)
    stale <- shiny::reactive({
      q <- queue()
      if (!length(q)) return(FALSE)
      recorded <- unique(r$validation$dict_version[q])
      length(recorded) != 1 || is.na(recorded) || !identical(recorded, current_hash_for(input$list))
    })

    output$staleness <- shiny::renderUI({
      if (!isTRUE(stale())) return(NULL)
      shiny::div(class = "alert alert-warning",
        sprintf(paste0("The %s definitions have changed since this category's sample was drawn ",
                       "(current version id: %s). Precision below may no longer reflect what the ",
                       "current dictionary finds. Delete this sample and draw a new one, or revert your edit."),
               if (identical(input$list, "Dictionary")) "dictionary" else "modal-class",
               current_hash_for(input$list)))
    })

    output$current <- shiny::renderUI({
      i <- current_row()
      if (is.null(i)) return(NULL)
      h <- r$validation[i, ]
      st <- h$start; en <- st + nchar(h$match) - 1L
      before <- stringi::stri_sub(h$sentence, 1, st - 1L)
      after  <- stringi::stri_sub(h$sentence, en + 1L)
      bslib::card(
        bslib::card_header(shiny::span(shiny::strong(h$category), "  -  ", h$display)),
        shiny::p(style = "font-size: 1.15rem; line-height: 1.6;",
                 before, shiny::tags$mark(shiny::strong(h$match)), after),
        shiny::p(class = "small text-muted",
                 "Current code: ", if (nzchar(h$coder1)) shiny::strong(h$coder1) else "not coded")
      )
    })

    shiny::observeEvent(current_row(), {
      i <- current_row()
      shiny::updateTextInput(session, "note", value = if (is.null(i)) "" else r$validation$note[i])
    })

    set_code <- function(code) {
      i <- current_row()
      if (is.null(i)) return()
      v <- r$validation
      v$coder1[i] <- code
      v$note[i] <- input$note %||% ""
      r$validation <- v
      if (pos() < length(queue())) pos(pos() + 1L)
    }
    shiny::observeEvent(input$rel, set_code("Relevant"))
    shiny::observeEvent(input$notrel, set_code("Not relevant"))
    shiny::observeEvent(input$next_btn, if (pos() < length(queue())) pos(pos() + 1L))
    shiny::observeEvent(input$prev, if (pos() > 1L) pos(pos() - 1L))

    # ---- results -------------------------------------------------------------
    prec <- shiny::reactive(precision_table(r$validation, totals(), current_hashes = current_hashes()))
    output$prec <- DT::renderDT({
      p <- prec()
      shiny::validate(shiny::need(!is.null(p), "Draw and code a sample first."))
      dt_table(p, filter = "none")
    })

    output$dl_blind <- shiny::downloadHandler(
      filename = function() paste0("POLICY4US_coder2_blind_", format(Sys.Date()), ".csv"),
      content = function(file) utils::write.csv(coder2_sheet(r$validation), file, row.names = FALSE,
                                                fileEncoding = "UTF-8")
    )

    shiny::observeEvent(input$coder2, {
      v <- tryCatch(import_coder2(r$validation, input$coder2$datapath),
                    error = function(e) {
                      shiny::showNotification(conditionMessage(e), type = "error", duration = 8)
                      NULL
                    })
      if (is.null(v)) return()
      shiny::showNotification(sprintf("Imported %d coder-2 codes.", attr(v, "matched")), type = "message")
      attr(v, "matched") <- NULL
      r$validation <- v
    })

    output$agree <- DT::renderDT({
      ag <- agreement_table(r$validation)
      shiny::validate(shiny::need(!is.null(ag), "No hits coded by both coders yet."))
      dt_table(ag, filter = "none")
    })

    output$all <- DT::renderDT({
      v <- r$validation
      shiny::validate(shiny::need(nrow(v) > 0, "No samples yet."))
      dt_table(v[, c("list_type", "category", "display", "match", "sentence", "coder1", "coder2", "note", "seed")])
    })

    list(precision = prec)
  })
}
