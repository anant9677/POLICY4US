# POLICY4US -- policy texts as data (corpus layer of Critical Policy Discourse Analysis)
# Files in R/ are loaded automatically by Shiny before this file runs.

options(shiny.maxRequestSize = 300 * 1024^2)
shiny::shinyApp(ui = app_ui, server = app_server)
