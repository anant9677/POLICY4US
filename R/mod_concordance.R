# mod_concordance.R -- key word in context (KWIC) + dispersion

mod_concordance_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_sidebar(
    sidebar = bslib::sidebar(
      width = 320, title = "Concordance",
      shiny::textInput(ns("pattern"), "Word or phrase", value = "sustainab*",
                       placeholder = "e.g. carrying capacity, communit*"),
      shiny::selectizeInput(ns("docs"), "Documents", choices = NULL, multiple = TRUE,
                            options = list(placeholder = "All documents")),
      shiny::sliderInput(ns("window"), "Words of context", min = 3, max = 25, value = 10),
      shiny::actionButton(ns("go"), "Search", class = "btn-primary"),
      shiny::helpText("Separate several terms with commas. * = any ending. Read every count in context before interpreting it.")
    ),
    bslib::card(
      shiny::uiOutput(ns("summary")),
      bslib::navset_underline(
        bslib::nav_panel("Concordance lines",
          DT::DTOutput(ns("tbl"), fill = FALSE),
          dl_button(ns("dl"), "Download CSV")),
        bslib::nav_panel("Dispersion",
          shiny::plotOutput(ns("disp"), height = "auto", fill = FALSE),
          dl_button(ns("dl_disp"), "Download PNG"))
      )
    )
  )
}

mod_concordance_server <- function(id, r, a) {
  shiny::moduleServer(id, function(input, output, session) {
    shiny::observe({
      d <- a$docs()
      shiny::updateSelectizeInput(session, "docs", choices = stats::setNames(d$doc_id, d$display),
                                  selected = intersect(shiny::isolate(input$docs), d$doc_id))
    })

    shiny::observeEvent(input$go, {
      k <- tryCatch(run_kwic(a$corp(), input$pattern, input$window, input$docs),
                    error = function(e) {
                      shiny::showNotification(conditionMessage(e), type = "error")
                      NULL
                    })
      if (is.null(k)) return()
      attr(k, "pattern") <- input$pattern
      r$kwic <- k
    })

    output$summary <- shiny::renderUI({
      k <- r$kwic
      if (is.null(k)) return(shiny::div(class = "empty-hint", "Enter a term and click Search."))
      by_doc <- table(factor(k$document, levels = attr(k, "documents")))
      shiny::p(shiny::strong(nrow(k)), sprintf(" hits for '%s'  -  ", attr(k, "pattern")),
               paste(sprintf("%s: %d", names(by_doc), as.integer(by_doc)), collapse = "  |  "))
    })

    output$tbl <- DT::renderDT({
      k <- r$kwic
      shiny::req(k)
      DT::datatable(k[, c("document", "position", "pre", "keyword", "post")], rownames = FALSE, filter = "top",
                    options = list(pageLength = 25, scrollX = TRUE, dom = "ftip",
                                   columnDefs = list(list(className = "kwic-pre", targets = 2),
                                                     list(className = "kwic-key", targets = 3))))
    })

    p_disp <- shiny::reactive({
      k <- r$kwic
      shiny::req(k)
      shiny::validate(shiny::need(nrow(k) > 0, "No hits to plot."))
      plot_dispersion(k)
    })
    disp_h <- function() 140 + 38 * length(attr(r$kwic, "documents") %||% 1)
    output$disp <- shiny::renderPlot(p_disp(), res = 110, height = function() disp_h())
    output$dl_disp <- download_plot_handler(p_disp, "dispersion", width = 10, height = function() disp_h() / 100)

    output$dl <- shiny::downloadHandler(
      filename = function() paste0("concordance_", format(Sys.Date()), ".csv"),
      content = function(file) {
        k <- r$kwic
        if (is.null(k)) k <- data.frame()
        utils::write.csv(k, file, row.names = FALSE, fileEncoding = "UTF-8")
      }
    )
  })
}
