# 2. Definición del problema: población, punto de observación, marca de mora y variables.
#    Lee datos/base_limpia.csv, generada por R/00_limpieza.R con la propuesta A–D (CONTEXTO.md,
#    sección 7). El código de un mes describe cómo se pagó el resumen de ese mes durante el mes
#    siguiente: saber si alguien estaba al día en junio requiere el pago de julio, así que la
#    decisión se toma a FIN DE JULIO. Variables: solo estados, resúmenes y pagos de abril a junio.
#    Madurez: estados de julio a septiembre (se conocen con los pagos de agosto a octubre).

seccion("2. DEFINICIÓN DEL PROBLEMA",
        "¿A quién evaluamos, con qué información y qué cuenta como 'malo'?")

bl <- read.csv("datos/base_limpia.csv", check.names = FALSE)

# Marca de mora principal (7C): atraso (código >= 1) CON DEUDA en algún mes de julio a septiembre.
# Las variantes se calculan solo para la sensibilidad de la sección 4.
fut <- as.matrix(bl[, c("PAY_3", "PAY_2", "PAY_0")])                 # estados jul, ago, sep
bl$malo_dep <- bl$malo
bl$malo_1   <- as.integer(rowSums(fut >= 1) > 0)                     # literal de la consigna
bl$malo_2   <- as.integer(rowSums(fut >= 2) > 0)                     # solo códigos 2 o más
stopifnot(identical(bl$malo_dep,
                    as.integer(rowSums(fut >= 1 & bl[, c("BILL_AMT3", "BILL_AMT2", "BILL_AMT1")] > 0) > 0)))
DEFINICIONES <- c(malo_dep = ">= 1 con deuda en jul-sep (principal)",
                  malo_1 = ">= 1 en jul-sep (literal de la consigna)", malo_2 = ">= 2 en jul-sep")

# Población (7A y 7B): sin datos contradictorios y al día en junio (código <= 0 y pagó algo de su resumen).
cat(sprintf("Población: %d de %d clientes (fuera: %d por datos contradictorios o atraso en junio; ver R/00_limpieza.R).\n",
            nrow(bl), nrow(df), nrow(df) - nrow(bl)))
cat("Estado de junio en la población:", paste(names(table(bl$PAY_4)), table(bl$PAY_4), sep = ": ", collapse = " | "), "\n")

# Variables construidas en R/00_limpieza.R. meses_atraso (7D) usa la misma vara para abril y mayo:
# código >= 1 con deuda, o resumen > 0 sin ningún pago.
DESCRIPCION <- c(
  limite = "Límite de la línea", uso_jun = "Uso del límite en junio",
  uso_prom = "Uso promedio abr-jun", uso_max = "Uso máximo abr-jun",
  tend_uso = "Cambio del uso abr->jun", vol_uso = "Volatilidad del uso",
  pago_jun = "Proporción pagada en junio", pago_prom = "Proporción pagada promedio may-jun",
  estado_jun = "Estado de pago en junio", meses_atraso = "Meses con atraso abr-may",
  meses_revolvente = "Meses en revolvente", meses_sin_consumo = "Meses sin consumo")
VARS <- names(DESCRIPCION)

ORIGINALES <- c("LIMIT_BAL", "PAY_4", "PAY_5", "PAY_6", "BILL_AMT4", "BILL_AMT5", "BILL_AMT6",
                "PAY_AMT4", "PAY_AMT5", "PAY_AMT6")
pob <- bl[, c("ID", "SEX", "MARRIAGE", "AGE", ORIGINALES, names(DEFINICIONES), VARS, "saldo", "muestra")]
pob$malo <- pob$malo_dep          # saldo (EAD) ya viene de la limpieza: resumen de junio, mínimo 0

# Separación entrenamiento/validación hecha en R/00_limpieza.R ANTES de mirar resultados
# (70/30, semilla 2026).
train <- pob[pob$muestra == "entrenamiento", ]
test  <- pob[pob$muestra == "validacion", ]
cat(sprintf("Población: %d clientes -> entrenamiento %d | validación %d (70/30, semilla 2026).\n",
            nrow(pob), nrow(train), nrow(test)))

sub_seccion("Tasa de mora según la definición (entrenamiento)")
print(data.frame(definicion = DEFINICIONES,
                 tasa = pct(colMeans(train[, names(DEFINICIONES)])), row.names = NULL))

sub_seccion("Tasa de mora por estado de junio, según la definición (entrenamiento)")
print(sapply(names(DEFINICIONES), function(m) pct(tapply(train[[m]], train$estado_jun, mean))))
cat("(-2 = sin consumo, -1 = pagó el total, 0 = revolvente)\n")
