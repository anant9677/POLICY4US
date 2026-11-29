# mod_keyness.R -- keywords: log-likelihood G2 (Rayson & Garside 2000) + Log Ratio

mod_keyness_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_sidebar(
    sidebar = bslib::sidebar(
      width = 340, title = "Keyword settings",
      shiny::selectizeInput(ns("target"), "Target document(s)", choices = NULL, multiple = TRUE),
      shiny::selectizeInput(ns("reference"), "Reference document(s)", choices = NULL, multiple = TRUE,
                            options = list(placeholder = "All other documents")),
      shiny::selectInput(ns("threshold"), "Significance (G2 critical value, 1 d.f.)",
                         choices = stats::setNames(LL_CRITICAL, sprintf("%s  (G2 >= %.2f)", names(LL_CRITICAL), LL_CRITICAL)),
                         selected = LL_CRITICAL[["p < 0.01"]]),
      shiny::numericInput(ns("min_count"), "Minimum combined frequency", 5, min = 1, max = 100),
      shiny::numericInput(ns("n"), "Words to plot (each side)", 20, min = 5, max = 60),
      shiny::checkboxInput(ns("stop"), "Exclude English stop-words", TRUE),
      shiny::actionButton(ns("run"), "Run keywords", class = "btn-primary"),
      shiny::helpText("Log-likelihood G2 (Dunning 1993; Rayson & Garside 2000) with Log Ratio effect size (Hardie 2014). ",
                      "Example: target = NTP 2022, reference = 1982 + 2002 policies.")
    ),
    bslib::card(
      shiny::uiOutput(ns("hint")),
      shiny::plotOutput(ns("plot"), height = "auto", fill = FALSE),
      dl_button(ns("dl"), "Download PNG"),
      shiny::hr(),
      shiny::checkboxInput(ns("sig_only"), "Show only significant keywords in the table", TRUE),
      DT::DTOutput(ns("tbl"), fill = FALSE)
    )
  )
}

mod_keyness_server <- function(id, r, a) {
  shiny::moduleServer(id, function(input, output, session) {
    shiny::observe({
      d <- a$docs()
      ch <- stats::setNames(d$doc_id, d$display)
      t_sel <- intersect(shiny::isolate(input$target), d$doc_id)
      if (!length(t_sel) && nrow(d)) t_sel <- d$doc_id[nrow(d)]
      shiny::updateSelectizeInput(session, "target", choices = ch, selected = t_sel)
      shiny::updateSelectizeInput(session, "reference", choices = ch,
                                  selected = intersect(shiny::isolate(input$reference), d$doc_id))
    })

    shiny::observeEvent(input$run, {
      d <- a$docs()
      ks <- tryCatch(
        compute_keyness(a$toks(), input$target, input$reference,
                        min_count = max(1, input$min_count %||% 5), remove_stopwords = isTRUE(input$stop)),
        error = function(e) {
          shiny::showNotification(conditionMessage(e), type = "error", duration = 8)
          NULL
        })
      if (is.null(ks)) return()
      ref <- if (length(input$reference)) input$reference else setdiff(d$doc_id, input$target)
      r$keyness <- ks
      r$keyness_settings <- list(
        min_count = max(1, input$min_count %||% 5), remove_stopwords = isTRUE(input$stop),
        threshold = as.numeric(input$threshold),
        target = d$display[d$doc_id %in% input$target],
        reference = d$display[d$doc_id %in% ref])
    })

    # threshold changes after a run are recorded too
    shiny::observeEvent(input$threshold, {
      if (!is.null(r$keyness_settings)) r$keyness_settings$threshold <- as.numeric(input$threshold)
    }, ignoreInit = TRUE)

    output$hint <- shiny::renderUI({
      if (is.null(r$keyness)) {
        shiny::div(class = "empty-hint", "Choose target and reference documents, then click 'Run keywords'.")
      } else {
        s <- r$keyness_settings
        sz <- attr(r$keyness, "sizes")
        shiny::p(class = "text-muted small",
                 shiny::strong("Target: "), paste(s$target, collapse = ", "),
                 sprintf(" (%s words)  |  ", format(sz[["target"]], big.mark = ",")),
                 shiny::strong("Reference: "), paste(s$reference, collapse = ", "),
                 sprintf(" (%s words)", format(sz[["reference"]], big.mark = ",")))
      }
    })

    p <- shiny::reactive({
      shiny::req(r$keyness)
      plot_keyness(r$keyness, n = input$n %||% 20, threshold = as.numeric(input$threshold))
    })
    output$plot <- shiny::renderPlot({
      shiny::req(r$keyness)
      shiny::validate(shiny::need(!is.null(p()), "No keywords found with these settings."))
      p()
    }, res = 110, height = function() {
      n <- if (is.null(r$keyness) || is.null(p())) 0 else nrow(p()$data)
      max(300, 150 + 17 * n)
    })
    output$dl <- download_plot_handler(p, "keywords", width = 9,
                                       height = function() max(4, 1.8 + 0.2 * nrow(p()$data)))
    output$tbl <- DT::renderDT({
      shiny::req(r$keyness)
      k <- r$keyness
      if (isTRUE(input$sig_only)) k <- k[abs(k$G2) >= as.numeric(input$threshold), , drop = FALSE]
      dt_table(k)
    })
  })
}
