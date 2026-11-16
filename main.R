# Caso: ¿a quién le dejamos usar la línea de crédito?
# Pipeline completo. Correr desde la carpeta del caso:  Rscript main.R
# La salida queda en resultados/salida.txt y los gráficos en resultados/.

options(width = 140, scipen = 6)
invisible(Sys.setlocale("LC_CTYPE", "en_US.UTF-8"))   # acentos en las tablas
dir.create("resultados", showWarnings = FALSE)
source("R/funciones.R", encoding = "UTF-8")

df <- leer_datos("datos/default_credit_card_clients.csv")

sink("resultados/salida.txt", split = TRUE)
for (paso in c("01_auditoria", "02_ventana", "03_modelos", "04_evaluacion", "05_decision", "06_responsabilidad"))
  source(file.path("R", paste0(paso, ".R")), encoding = "UTF-8")
sink()
