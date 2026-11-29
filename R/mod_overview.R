# mod_overview.R -- corpus size, basic statistics and frequency list

mod_overview_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    bslib::layout_columns(
      fill = FALSE,
      bslib::value_box("Policies", shiny::textOutput(ns("n_docs"))),
      bslib::value_box("Words", shiny::textOutput(ns("n_words"))),
      bslib::value_box("Sentences", shiny::textOutput(ns("n_sent")))
    ),
    bslib::layout_columns(
      col_widths = c(5, 7), fill = FALSE,
      bslib::card(bslib::card_header("Corpus size"), shiny::plotOutput(ns("plot"), height = 340, fill = FALSE)),
      bslib::card(bslib::card_header("Per-document statistics"), DT::DTOutput(ns("table"), fill = FALSE))
    ),
    bslib::card(
      bslib::card_header("Frequency list (per 10,000 words; range = number of documents containing the word)"),
      bslib::layout_columns(
        col_widths = c(3, 3), fill = FALSE,
        shiny::numericInput(ns("n"), "Top words", 100, min = 10, max = 2000),
        shiny::checkboxInput(ns("stop"), "Exclude English stop-words", TRUE)),
      DT::DTOutput(ns("freq"), fill = FALSE)
    )
  )
}

mod_overview_server <- function(id, a) {
  shiny::moduleServer(id, function(input, output, session) {
    ov <- shiny::reactive(corpus_overview(a$docs(), a$toks(), a$sentences()))
    fmt <- function(x) format(x, big.mark = ",")
    output$n_docs  <- shiny::renderText(fmt(nrow(ov())))
    output$n_words <- shiny::renderText(fmt(sum(ov()$words)))
    output$n_sent  <- shiny::renderText(fmt(sum(ov()$sentences)))
    output$plot  <- shiny::renderPlot(plot_overview(ov()), res = 110)
    output$table <- DT::renderDT(dt_table(ov(), filter = "none"))
    output$freq <- DT::renderDT({
      dt_table(frequency_list(a$toks(), a$docs(), remove_stopwords = isTRUE(input$stop),
                              n = max(10, input$n %||% 100)))
    })
  })
}
