# mod_collocates.R -- window collocates: MI, t-score, log-likelihood

mod_collocates_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_sidebar(
    sidebar = bslib::sidebar(
      width = 330, title = "Collocation settings",
      shiny::textInput(ns("node"), "Node word", value = "sustainable",
                       placeholder = "one word, * allowed (e.g. sustainab*)"),
      shiny::selectizeInput(ns("docs"), "Documents", choices = NULL, multiple = TRUE,
                            options = list(placeholder = "All documents")),
      shiny::sliderInput(ns("left"), "Window: words to the left", min = 0, max = 10, value = 5),
      shiny::sliderInput(ns("right"), "Window: words to the right", min = 0, max = 10, value = 5),
      shiny::numericInput(ns("min_freq"), "Minimum co-occurrence (O)", 3, min = 1, max = 50),
      shiny::checkboxInput(ns("stop"), "Hide stop-word collocates", TRUE),
      shiny::radioButtons(ns("measure"), "Rank / plot by",
                          c("Log-likelihood" = "LL", "MI" = "MI", "t-score" = "t_score"), inline = TRUE),
      shiny::actionButton(ns("go"), "Find collocates", class = "btn-primary"),
      shiny::helpText("MI (Church & Hanks 1990) favours rare, exclusive pairs; t-score (Church et al. 1991) favours frequent ones; ",
                      "LL (Dunning 1993) balances both. Report the measure you rank by, with the window and minimum O.")
    ),
    bslib::card(
      shiny::uiOutput(ns("hint")),
      shiny::plotOutput(ns("plot"), height = 520, fill = FALSE),
      dl_button(ns("dl"), "Download PNG"),
      shiny::hr(),
      DT::DTOutput(ns("tbl"), fill = FALSE)
    )
  )
}

mod_collocates_server <- function(id, r, a) {
  shiny::moduleServer(id, function(input, output, session) {
    shiny::observe({
      d <- a$docs()
      shiny::updateSelectizeInput(session, "docs", choices = stats::setNames(d$doc_id, d$display),
                                  selected = intersect(shiny::isolate(input$docs), d$doc_id))
    })

    shiny::observeEvent(input$go, {
      co <- tryCatch(
        compute_collocates(a$toks(), input$node, input$left, input$right,
                           min_freq = max(1, input$min_freq %||% 3),
                           remove_stopwords = isTRUE(input$stop), doc_ids = input$docs),
        error = function(e) {
          shiny::showNotification(conditionMessage(e), type = "error", duration = 8)
          NULL
        })
      if (is.null(co)) return()
      d <- a$docs()
      s <- attr(co, "settings")
      s$documents <- if (length(input$docs)) d$display[d$doc_id %in% input$docs] else "all"
      s$ranked_by <- input$measure
      attr(co, "settings") <- s
      r$collocates <- co
    })

    output$hint <- shiny::renderUI({
      if (is.null(r$collocates)) return(shiny::div(class = "empty-hint", "Enter a node word and click 'Find collocates'."))
      s <- attr(r$collocates, "settings")
      shiny::p(class = "text-muted small",
               sprintf("Node '%s' occurs %d times in %s words; %d collocates with O >= %d.",
                       s$node, s$f_node, format(s$N, big.mark = ","), nrow(r$collocates), s$min_freq))
    })

    p <- shiny::reactive({
      shiny::req(r$collocates)
      shiny::validate(shiny::need(nrow(r$collocates) > 0, "No collocates reach the minimum frequency."))
      plot_collocates(r$collocates, 20, input$measure)
    })
    output$plot <- shiny::renderPlot(p(), res = 110)
    output$dl <- download_plot_handler(p, "collocates", width = 9, height = 7)
    output$tbl <- DT::renderDT({
      shiny::req(r$collocates)
      co <- r$collocates
      dt_table(co[order(-co[[input$measure]]), , drop = FALSE])
    })
  })
}
