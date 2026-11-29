# app_ui.R ---------------------------------------------------------------------
# Tab order follows the corpus-assisted discourse analysis workflow:
# corpus -> frequency -> keywords -> collocates -> concordance -> dictionary
# -> modality -> validation -> export
# "Guide" (step-by-step walkthrough of that order) and "Methods & References"
# (formula + citation + DOI/ISBN for every statistic) are documentation, not
# workflow steps, so they sit outside the 1-9 numbering -- first and last.

app_ui <- function(request) {
  bslib::page_navbar(
    title = "POLICY4US",
    id = "nav",
    theme = bslib::bs_theme(
      version = 5, primary = "#0B5C7A",
      base_font = bslib::font_collection("-apple-system", "BlinkMacSystemFont", "Helvetica Neue",
                                         "Segoe UI", "Arial", "sans-serif")
    ),
    header = shiny::tags$head(shiny::tags$style(shiny::HTML(APP_CSS))),
    bslib::nav_panel("Guide", mod_guide_ui("guide")),
    bslib::nav_panel("1 Documents", mod_documents_ui("documents")),
    bslib::nav_panel("2 Overview", mod_overview_ui("overview")),
    bslib::nav_panel("3 Keywords", mod_keyness_ui("keyness")),
    bslib::nav_panel("4 Collocates", mod_collocates_ui("collocates")),
    bslib::nav_panel("5 Concordance", mod_concordance_ui("concordance")),
    bslib::nav_panel("6 Dictionary", mod_themes_ui("themes")),
    bslib::nav_panel("7 Modality", mod_modality_ui("modality")),
    bslib::nav_panel("8 Validation", mod_validation_ui("validation")),
    bslib::nav_panel("9 Export", mod_export_ui("export")),
    bslib::nav_panel("Methods & References", mod_methods_ui("methods")),
    bslib::nav_spacer(),
    bslib::nav_item(shiny::span(class = "text-muted small", paste0("v", APP_VERSION)))
  )
}
