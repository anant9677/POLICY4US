# mod_modality.R -- modal verbs by Biber et al. (1999) semantic classes

mod_modality_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_sidebar(
    sidebar = category_editor_ui(
      ns, "Modal classes", DEFAULT_LEXICON,
      shiny::tagList(
        "Default: the three semantic classes of central modals and semi-modals in Biber et al. (1999). ",
        "Note: Biber classes 'shall' as volition/prediction; in legal drafting it usually expresses obligation - ",
        "if you move it, report the change (the version id changes)."),
      reset_label = "Reset to Biber et al."),
    bslib::navset_card_tab(
      bslib::nav_panel("Frequency",
        shiny::plotOutput(ns("rate"), height = 400, fill = FALSE),
        dl_button(ns("dl_rate"), "Download PNG"),
        shiny::hr(),
        shiny::plotOutput(ns("share"), height = 400, fill = FALSE),
        dl_button(ns("dl_share"), "Download PNG")),
      bslib::nav_panel("Individual modals",
        shiny::p(class = "text-muted small", "Raw counts of each modal form per document. Check uses in context with the Concordance tab."),
        DT::DTOutput(ns("terms"), fill = FALSE)),
      bslib::nav_panel("Data", DT::DTOutput(ns("tbl"), fill = FALSE))
    )
  )
}

mod_modality_server <- function(id, r, a) {
  shiny::moduleServer(id, function(input, output, session) {
    category_editor_server(input, output, session, r, "lex_text", DEFAULT_LEXICON, "Modal classes",
                           file_name = "POLICY4US_modal_classes.txt")

    mp <- shiny::reactive(modality_profile(a$sentences(), a$docs(), a$toks()))
    p_rate  <- shiny::reactive(plot_modality_rate(mp()))
    p_share <- shiny::reactive(plot_modality_share(mp()))

    output$rate  <- shiny::renderPlot(p_rate(), res = 110)
    output$share <- shiny::renderPlot(p_share(), res = 110)
    output$dl_rate  <- download_plot_handler(p_rate, "modal_frequency")
    output$dl_share <- download_plot_handler(p_share, "modal_share")

    output$terms <- DT::renderDT(dt_table(term_table(a$sentences(), a$docs(), a$lexicon())))
    output$tbl <- DT::renderDT({
      d <- mp()[, c("display", "category", "count", "words", "rate", "share")]
      names(d) <- c("Document", "Modal class", "Count", "Words", "Per 1,000 words", "% of modals")
      dt_table(d)
    })
  })
}
