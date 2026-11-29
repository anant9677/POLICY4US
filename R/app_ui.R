# app_ui.R ---------------------------------------------------------------------
# Tab order follows the corpus-assisted discourse analysis workflow:
# corpus -> frequency -> keywords -> collocates -> concordance -> dictionary
# -> modality -> validation -> export
# "Guide" (step-by-step walkthrough of that order) and "Methods & References"
# (formula + citation + DOI/ISBN for every statistic) are documentation, not
# workflow steps, so they sit outside the 1-9 numbering -- first and last.

# Brand mark + wordmark used in the navbar title -- same "pulled quotation"
# icon and the same custom text-line-stroke "4" used across the POLICY4US /
# GIS4US family brand kit. Colors here are the dark-background (navbar)
# variant: Paper-tinted lines, Forest Light crossbar, so it reads against the
# Ink navbar background set below.
p4us_four_glyph <- function(width = 20, height = 26.4, margin_right = "0.12em") {
  shiny::HTML(sprintf(
    '<svg width="%s" height="%s" viewBox="0 0 44 58" style="margin-right:%s; vertical-align:-0.08em;">
      <rect x="22" y="0"    width="18" height="6.3" rx="3.15" fill="#F7F6F2" opacity="0.30"/>
      <rect x="16" y="8.3"  width="24" height="6.3" rx="3.15" fill="#F7F6F2" opacity="0.38"/>
      <rect x="10" y="16.6" width="30" height="6.3" rx="3.15" fill="#F7F6F2" opacity="0.46"/>
      <rect x="4"  y="24.9" width="36" height="6.3" rx="3.15" fill="#F7F6F2" opacity="0.55"/>
      <rect x="0"  y="33.2" width="44" height="7.2" rx="3.6"  fill="#5FB489"/>
      <rect x="30" y="41.9" width="10" height="6.3" rx="3.15" fill="#F7F6F2" opacity="0.55"/>
      <rect x="30" y="50.2" width="10" height="6.3" rx="3.15" fill="#F7F6F2" opacity="0.45"/>
    </svg>', width, height, margin_right
  ))
}

p4us_brand_title <- shiny::tags$span(
  class = "p4us-brand",
  shiny::tags$img(src = "img/logo-mark.svg", class = "p4us-brand-mark", alt = "POLICY4US"),
  shiny::tags$span(class = "p4us-brand-word",
    "P", "O", "L", "I", "C", "Y", p4us_four_glyph(), "U", "S"
  )
)

app_ui <- function(request) {
  bslib::page_navbar(
    title = p4us_brand_title,
    id = "nav",
    bg = "#26333E",
    inverse = TRUE,
    theme = bslib::bs_theme(
      version = 5, primary = "#45936F",
      base_font = bslib::font_collection("IBM Plex Sans", "-apple-system", "BlinkMacSystemFont",
                                         "Helvetica Neue", "Segoe UI", "Arial", "sans-serif"),
      code_font = bslib::font_collection("IBM Plex Mono", "Menlo", "Monaco", "Consolas", "monospace")
    ),
    header = shiny::tags$head(
      shiny::tags$link(rel = "icon", type = "image/x-icon", href = "favicon.ico"),
      shiny::tags$link(rel = "stylesheet", href = "fonts/fonts.css"),
      shiny::tags$style(shiny::HTML(APP_CSS))
    ),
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
