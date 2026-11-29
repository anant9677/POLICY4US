# mod_themes.R -- researcher-defined dictionary (dictionary-based content analysis)

mod_themes_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_sidebar(
    sidebar = category_editor_ui(
      ns, "Your dictionary", DEFAULT_THEMES,
      shiny::tagList(
        "POLICY4US ships no default categories: the dictionary is your measurement instrument. ",
        "Build it from theory/literature, refine with Keywords and Concordance, then freeze it (Save .txt) ",
        "and check its precision in the Validation tab."),
      reset_label = "Clear"),
    bslib::navset_card_tab(
      bslib::nav_panel("Frequency across policies",
        shiny::plotOutput(ns("trend"), height = 440, fill = FALSE),
        dl_button(ns("dl_trend"), "Download PNG")),
      bslib::nav_panel("Category mix",
        shiny::plotOutput(ns("share"), height = 440, fill = FALSE),
        dl_button(ns("dl_share"), "Download PNG")),
      bslib::nav_panel("Terms per category",
        shiny::p(class = "text-muted small", "Raw counts per term. Terms can overlap (e.g. 'green' inside a longer phrase), so they need not add up to the category total."),
        DT::DTOutput(ns("terms"), fill = FALSE)),
      bslib::nav_panel("Data", DT::DTOutput(ns("tbl"), fill = FALSE))
    )
  )
}

mod_themes_server <- function(id, r, a) {
  shiny::moduleServer(id, function(input, output, session) {
    category_editor_server(input, output, session, r, "dict_text", DEFAULT_THEMES, "Dictionary",
                           allow_empty = TRUE, file_name = "POLICY4US_dictionary.txt")

    need_dict <- function() shiny::validate(shiny::need(length(a$themes()) > 0,
      "No dictionary yet - write your categories in the panel on the left and click Apply."))

    tr <- shiny::reactive({ need_dict(); theme_trends(a$sentences(), a$docs(), a$toks()) })
    p_trend <- shiny::reactive(plot_theme_trends(tr()))
    p_share <- shiny::reactive(plot_theme_share(tr()))

    output$trend <- shiny::renderPlot(p_trend(), res = 110)
    output$share <- shiny::renderPlot(p_share(), res = 110)
    output$dl_trend <- download_plot_handler(p_trend, "dictionary_frequency")
    output$dl_share <- download_plot_handler(p_share, "dictionary_mix")

    output$terms <- DT::renderDT({ need_dict(); dt_table(term_table(a$sentences(), a$docs(), a$themes())) })
    output$tbl <- DT::renderDT({
      d <- tr()[, c("display", "category", "count", "words", "rate", "share")]
      names(d) <- c("Document", "Category", "Matches", "Words", "Per 10k words", "% of matches")
      dt_table(d)
    })
  })
}
